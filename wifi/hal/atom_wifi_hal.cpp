/*
 * Copyright (C) 2026 weimings <12570243+weimings@users.noreply.github.com>
 * SPDX-License-Identifier: Apache-2.0
 *
 * Minimal Wi-Fi legacy HAL for the Redmi 10X 5G (atom), MediaTek gen4m on
 * mainline cfg80211. The AOSP AIDL Wi-Fi HAL (android.hardware.wifi-service)
 * loads it through /vendor/etc/wifi/vendor_hals/atom.xml.
 *
 * It provides what the AIDL HAL needs to run STA + AP concurrently:
 *   - the list of Wi-Fi interfaces (every net device with phy80211),
 *   - creating and deleting virtual interfaces (nl80211 NEW/DEL_INTERFACE;
 *     gen4m creates an AP on a free P2P role),
 *   - the country code (nl80211 REQ_SET_REG, cfg80211 regulatory database).
 * Everything else is left to the AIDL HAL's "not supported" stubs.
 */

#define LOG_TAG "atom-wifi-hal"

#include <dirent.h>
#include <errno.h>
#include <net/if.h>
#include <poll.h>
#include <sys/eventfd.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include <memory>
#include <mutex>
#include <string>
#include <vector>

#include <hardware_legacy/wifi_hal.h>
#include <linux/nl80211.h>
#include <log/log.h>
#include <netlink/genl/ctrl.h>
#include <netlink/genl/genl.h>
#include <netlink/msg.h>

namespace {

constexpr char kPrimaryIface[] = "wlan0";
constexpr int kDriverReadyTimeoutMs = 10000;

struct Iface {
    std::string name;
};

struct HalState {
    std::mutex lock;
    nl_sock* sock = nullptr;
    int nl80211_id = -1;
    int stop_fd = -1;
    // Iface objects are kept for the lifetime of the HAL: the AIDL HAL keeps
    // the handles from wifi_get_ifaces() until it asks again.
    std::vector<std::unique_ptr<Iface>> ifaces;
    std::vector<wifi_interface_handle> handles;
};

HalState* asState(wifi_handle h) {
    return reinterpret_cast<HalState*>(h);
}

Iface* asIface(wifi_interface_handle h) {
    return reinterpret_cast<Iface*>(h);
}

bool isWifiIface(const std::string& name) {
    return access(("/sys/class/net/" + name + "/phy80211").c_str(), F_OK) == 0;
}

// wiphy index of the primary interface
int phyIndex() {
    std::string path = std::string("/sys/class/net/") + kPrimaryIface + "/phy80211/index";
    FILE* f = fopen(path.c_str(), "re");
    if (!f) return -1;
    int idx = -1;
    if (fscanf(f, "%d", &idx) != 1) idx = -1;
    fclose(f);
    return idx;
}

// Send one nl80211 command and wait for the kernel's ack.
// fill() adds the attributes. Returns 0 or a negative errno.
template <typename F>
int nl80211Cmd(HalState* st, uint8_t cmd, F fill) {
    nl_msg* msg = nlmsg_alloc();
    if (!msg) return -ENOMEM;
    int ret = -ENOBUFS;
    if (genlmsg_put(msg, NL_AUTO_PORT, NL_AUTO_SEQ, st->nl80211_id, 0, 0, cmd, 0) &&
        fill(msg) == 0) {
        ret = nl_send_auto(st->sock, msg);
        if (ret >= 0) ret = nl_wait_for_ack(st->sock);
    }
    nlmsg_free(msg);
    return ret < 0 ? ret : 0;
}

wifi_error toWifiError(int ret) {
    return ret == 0 ? WIFI_SUCCESS : WIFI_ERROR_UNKNOWN;
}

// One HAL state for the process. The AIDL HAL calls wifi_initialize() on
// every start and wifi_cleanup() on every stop, and keeps using the
// interface handles it got; the state is kept across restarts.
HalState* gState = nullptr;

wifi_error atom_initialize(wifi_handle* handle) {
    if (!handle) return WIFI_ERROR_INVALID_ARGS;
    if (gState) {
        uint64_t v;
        // Clear a stop request left by the previous wifi_cleanup()
        while (read(gState->stop_fd, &v, sizeof(v)) > 0) {
        }
        *handle = reinterpret_cast<wifi_handle>(gState);
        return WIFI_SUCCESS;
    }
    auto st = std::make_unique<HalState>();
    st->sock = nl_socket_alloc();
    if (!st->sock) return WIFI_ERROR_OUT_OF_MEMORY;
    if (genl_connect(st->sock) < 0 ||
        (st->nl80211_id = genl_ctrl_resolve(st->sock, "nl80211")) < 0) {
        ALOGE("cannot connect to nl80211");
        nl_socket_free(st->sock);
        return WIFI_ERROR_UNKNOWN;
    }
    st->stop_fd = eventfd(0, EFD_CLOEXEC | EFD_NONBLOCK);
    if (st->stop_fd < 0) {
        nl_socket_free(st->sock);
        return WIFI_ERROR_UNKNOWN;
    }
    gState = st.release();
    *handle = reinterpret_cast<wifi_handle>(gState);
    return WIFI_SUCCESS;
}

wifi_error atom_wait_for_driver_ready() {
    // atom-wifi-on.sh switches the Wi-Fi function on at boot
    for (int waited = 0; waited < kDriverReadyTimeoutMs; waited += 100) {
        if (if_nametoindex(kPrimaryIface)) return WIFI_SUCCESS;
        usleep(100 * 1000);
    }
    ALOGE("%s did not appear", kPrimaryIface);
    return WIFI_ERROR_TIMED_OUT;
}

// Only events would arrive here, and none are used: wait until cleanup.
void atom_event_loop(wifi_handle handle) {
    HalState* st = asState(handle);
    pollfd pfd = {st->stop_fd, POLLIN, 0};
    while (poll(&pfd, 1, -1) < 0 && errno == EINTR) {
    }
}

void atom_cleanup(wifi_handle handle, wifi_cleaned_up_handler handler) {
    HalState* st = asState(handle);
    uint64_t one = 1;
    if (write(st->stop_fd, &one, sizeof(one)) < 0) ALOGE("stop event: %s", strerror(errno));
    handler(handle);
}

wifi_error atom_get_ifaces(wifi_handle handle, int* num, wifi_interface_handle** ifaces) {
    if (!num || !ifaces) return WIFI_ERROR_INVALID_ARGS;
    HalState* st = asState(handle);
    std::lock_guard<std::mutex> l(st->lock);
    st->handles.clear();
    DIR* d = opendir("/sys/class/net");
    if (!d) return WIFI_ERROR_UNKNOWN;
    while (dirent* e = readdir(d)) {
        std::string name = e->d_name;
        if (name[0] == '.' || !isWifiIface(name)) continue;
        Iface* found = nullptr;
        for (auto& i : st->ifaces) {
            if (i->name == name) found = i.get();
        }
        if (!found) {
            st->ifaces.push_back(std::make_unique<Iface>(Iface{name}));
            found = st->ifaces.back().get();
        }
        st->handles.push_back(reinterpret_cast<wifi_interface_handle>(found));
    }
    closedir(d);
    *num = st->handles.size();
    *ifaces = st->handles.data();
    return WIFI_SUCCESS;
}

wifi_error atom_get_iface_name(wifi_interface_handle iface, char* name, size_t size) {
    if (!iface || !name) return WIFI_ERROR_INVALID_ARGS;
    const std::string& n = asIface(iface)->name;
    if (size < n.size() + 1) return WIFI_ERROR_INVALID_ARGS;
    strlcpy(name, n.c_str(), size);
    return WIFI_SUCCESS;
}

wifi_error atom_get_supported_feature_set(wifi_interface_handle, feature_set* set) {
    if (!set) return WIFI_ERROR_INVALID_ARGS;
    *set = WIFI_FEATURE_INFRA | WIFI_FEATURE_INFRA_5G | WIFI_FEATURE_P2P |
           WIFI_FEATURE_SOFT_AP | WIFI_FEATURE_AP_STA;
    return WIFI_SUCCESS;
}

// gen4m vendor command (Google OUI, WIFI_SUBCMD_SET_COUNTRY_CODE): the
// driver keeps its own channel table. Single SKU is off on this firmware,
// so gen4m ignores cfg80211 regulatory changes, and without it every
// 5 GHz channel stays DFS (60 s CAC, then the AP fails to start).
constexpr uint32_t kGoogleOui = 0x001A11;
constexpr uint32_t kSubcmdSetCountryCode = 0x0006;
constexpr int kAttrCountryCode = 8;  // WIFI_ATTRIBUTE_COUNTRY_CODE

wifi_error atom_set_country_code(wifi_interface_handle iface, const char* code) {
    if (!iface || !code || strlen(code) != 2) return WIFI_ERROR_INVALID_ARGS;
    if (!gState) return WIFI_ERROR_NOT_AVAILABLE;
    std::lock_guard<std::mutex> l(gState->lock);
    char alpha2[3] = {code[0], code[1], 0};
    unsigned idx = if_nametoindex(kPrimaryIface);
    int ret = idx ? nl80211Cmd(gState, NL80211_CMD_VENDOR, [&](nl_msg* m) {
        int r = nla_put_u32(m, NL80211_ATTR_IFINDEX, idx);
        if (!r) r = nla_put_u32(m, NL80211_ATTR_VENDOR_ID, kGoogleOui);
        if (!r) r = nla_put_u32(m, NL80211_ATTR_VENDOR_SUBCMD, kSubcmdSetCountryCode);
        if (r) return r;
        nlattr* data = nla_nest_start(m, NL80211_ATTR_VENDOR_DATA | NLA_F_NESTED);
        if (!data) return -NLE_NOMEM;
        r = nla_put_string(m, kAttrCountryCode, alpha2);
        nla_nest_end(m, data);
        return r;
    }) : -NLE_NODEV;
    if (ret) ALOGE("driver country %s: %d", alpha2, ret);
    // cfg80211 (channel flags seen by hostapd and wificond)
    int ret2 = nl80211Cmd(gState, NL80211_CMD_REQ_SET_REG,
                          [&](nl_msg* m) { return nla_put_string(m, NL80211_ATTR_REG_ALPHA2, alpha2); });
    if (ret2) ALOGE("cfg80211 country %s: %d", alpha2, ret2);
    if (!ret && !ret2) ALOGI("country %s", alpha2);
    return toWifiError(ret ? ret : ret2);
}

wifi_error atom_virtual_interface_create(wifi_handle handle, const char* ifname,
                                         wifi_interface_type type) {
    if (!ifname) return WIFI_ERROR_INVALID_ARGS;
    if (if_nametoindex(ifname)) return WIFI_SUCCESS;  // already there
    uint32_t nltype;
    switch (type) {
        case WIFI_INTERFACE_TYPE_STA: nltype = NL80211_IFTYPE_STATION; break;
        case WIFI_INTERFACE_TYPE_AP: nltype = NL80211_IFTYPE_AP; break;
        case WIFI_INTERFACE_TYPE_P2P: nltype = NL80211_IFTYPE_P2P_CLIENT; break;
        default: return WIFI_ERROR_NOT_SUPPORTED;
    }
    int phy = phyIndex();
    if (phy < 0) return WIFI_ERROR_NOT_AVAILABLE;
    HalState* st = asState(handle);
    std::lock_guard<std::mutex> l(st->lock);
    int ret = nl80211Cmd(st, NL80211_CMD_NEW_INTERFACE, [&](nl_msg* m) {
        int r = nla_put_u32(m, NL80211_ATTR_WIPHY, phy);
        if (!r) r = nla_put_string(m, NL80211_ATTR_IFNAME, ifname);
        if (!r) r = nla_put_u32(m, NL80211_ATTR_IFTYPE, nltype);
        return r;
    });
    if (ret) ALOGE("create %s (type %d): %d", ifname, type, ret);
    else ALOGI("created %s (type %d)", ifname, type);
    return toWifiError(ret);
}

wifi_error atom_virtual_interface_delete(wifi_handle handle, const char* ifname) {
    if (!ifname) return WIFI_ERROR_INVALID_ARGS;
    unsigned idx = if_nametoindex(ifname);
    if (!idx) return WIFI_SUCCESS;  // already gone
    // Never delete the primary interface; gen4m owns it.
    if (!strcmp(ifname, kPrimaryIface)) return WIFI_SUCCESS;
    HalState* st = asState(handle);
    std::lock_guard<std::mutex> l(st->lock);
    int ret = nl80211Cmd(st, NL80211_CMD_DEL_INTERFACE,
                         [&](nl_msg* m) { return nla_put_u32(m, NL80211_ATTR_IFINDEX, idx); });
    if (ret) ALOGE("delete %s: %d", ifname, ret);
    else ALOGI("deleted %s", ifname);
    return toWifiError(ret);
}

}  // namespace

extern "C" wifi_error init_wifi_vendor_hal_func_table(wifi_hal_fn* fn) {
    if (!fn) return WIFI_ERROR_INVALID_ARGS;
    fn->wifi_initialize = atom_initialize;
    fn->wifi_wait_for_driver_ready = atom_wait_for_driver_ready;
    fn->wifi_cleanup = atom_cleanup;
    fn->wifi_event_loop = atom_event_loop;
    fn->wifi_get_supported_feature_set = atom_get_supported_feature_set;
    fn->wifi_get_ifaces = atom_get_ifaces;
    fn->wifi_get_iface_name = atom_get_iface_name;
    fn->wifi_set_country_code = atom_set_country_code;
    fn->wifi_virtual_interface_create = atom_virtual_interface_create;
    fn->wifi_virtual_interface_delete = atom_virtual_interface_delete;
    return WIFI_SUCCESS;
}
