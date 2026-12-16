# MT6873 connsys kernel modules (Wi-Fi; Bluetooth later)

Build entry and Linux 7.3 compatibility headers for the MediaTek connsys
drivers of the Redmi 10X 5G (atom, MT6873): BTIF, WMT and the gen4m Wi-Fi
driver. The drivers themselves are in four repositories forked from
Motorola's MediaTek releases; this directory only holds what is specific to
building them for atom on mainline Linux.

atom（MT6873）connsys 驱动（BTIF、WMT、gen4m Wi-Fi）的编译入口和 Linux 7.3 兼容头文件。驱动源码在 4 个
fork 自 Motorola 的仓库里，这里只放 atom 在主线内核上编译它们所需的文件。

## Files / 文件

| File | Purpose |
|---|---|
| `extract-sources.sh` | Assembles the sources into `kernel/xiaomi/atom-modules/connsys/` |
| `Makefile` | Build entry (`TARGET_KERNEL_EXT_MODULES := atom`), copied to `connsys/atom/` |
| `compat/` | Linux 7.3 shims and vendor config, force-included or on the include path |
| `Android.mk` | Runs `extract-sources.sh` before the kernel build |
| `../vendorsetup.sh` | Creates `connsys/` and puts `.find-ignore` into it and the driver repositories (`source build/envsetup.sh`) |

## Driver repositories / 驱动仓库

All on branch `atom-kernel-7.3.8-dev` (the default branch), synced by repo
to `kernel/xiaomi/atom-modules/`:

| Path | Repository | Fork of | Modules |
|---|---|---|---|
| `kernel_device_modules-6.1` | [weimings/kernel-kernel_device_modules-6.1](https://github.com/weimings/kernel-kernel_device_modules-6.1) | MotorolaMobilityLLC, `android-17-release-a171vnh.50-16` | `btif_drv.ko`, `connadp.ko` |
| `connectivity-common` | [weimings/vendor-mediatek-kernel_modules-connectivity-common](https://github.com/weimings/vendor-mediatek-kernel_modules-connectivity-common) | MotorolaMobilityLLC, `android-17-release-a171wmh.44-25` | `wmt_drv.ko` |
| `wlan-adaptor` | [weimings/vendor-mediatek-kernel_modules-connectivity-wlan-adaptor](https://github.com/weimings/vendor-mediatek-kernel_modules-connectivity-wlan-adaptor) | MotorolaMobilityLLC, `android-16-release-w1ve36h.10-12r3` | `wmt_chrdev_wifi.ko` |
| `wlan-gen4m` | [weimings/vendor-mediatek-kernel_modules-connectivity-wlan-core-gen4m](https://github.com/weimings/vendor-mediatek-kernel_modules-connectivity-wlan-core-gen4m) | MotorolaMobilityLLC, `android-17-release-a171vnh.50-16` | `wlan_drv_gen4m.ko` |

The repositories carry vendor `Android.mk`, `Android.bp` and `BUILD.bazel`
files that are not for this build. `vendorsetup.sh` (top of the device
tree, run by `source build/envsetup.sh`, so before the build's finder)
creates the assembly directory `connsys/` and puts an empty `.find-ignore`
into it and into each repository; in the repositories it is not committed
and is listed in the local `.git/info/exclude`. `extract-sources.sh` stops
if `connsys/.find-ignore` is missing.

Our changes are commits on top of the Motorola branch; see the commit
messages.

`kernel_device_modules-6.1` is large (about 1.9 GB); only
`drivers/misc/mediatek/btif/common`, `drivers/misc/mediatek/connectivity`
and `drivers/misc/mediatek/include/mt-plat/mtk_wcn_cmb_stub.h` are used.
`clone-depth="1"` in the manifest keeps the download smaller.

## How the build works / 编译流程

1. `source build/envsetup.sh` runs `vendorsetup.sh`: it creates
   `kernel/xiaomi/atom-modules/connsys/` with an empty `.find-ignore` and
   puts one into each driver repository, before the build's finder scans
   for `Android.bp`/`Android.mk`.
2. Before the kernel build, `connsys/Android.mk` runs `extract-sources.sh`
   (also for `m bootimage` and other targets that need the kernel). It stops
   if `connsys/.find-ignore` is missing.
3. The script takes the committed HEAD of each repository: the local branch
   `atom-kernel-7.3.8-dev` if it exists (`repo start`), otherwise the commit
   `repo sync` checked out. Uncommitted changes are not used (a warning is
   printed). It copies the built parts (`git archive`), plus `Makefile` and
   `compat/` from this directory, into `kernel/xiaomi/atom-modules/connsys/`:

   ```
   connsys/atom/          Makefile, compat/      (this directory)
   connsys/btif/          btif/common            (kernel_device_modules-6.1)
   connsys/connadp/       connectivity/          (kernel_device_modules-6.1)
   connsys/include/mt-plat/mtk_wcn_cmb_stub.h    (kernel_device_modules-6.1)
   connsys/wmt/           connectivity-common
   connsys/wlan-adaptor/  wlan-adaptor
   connsys/wlan-gen4m/    wlan-gen4m
   connsys/SOURCES        repository, branch (or HEAD) and commit of each part
   ```

   `connsys/` is a temporary copy, not a repository: it is refreshed on
   every build, so edit the driver repositories, not the copy. Files whose
   content did not change keep their modification time (`rsync -c`), so an
   unchanged tree does not rebuild the modules. Host tools: `git`, `tar`,
   `rsync`.
4. After the kernel, LineageOS runs `make -C connsys/atom` (BoardConfig.mk:
   `TARGET_KERNEL_EXT_MODULE_ROOT`, `TARGET_KERNEL_EXT_MODULES`). `Makefile`
   builds the five modules in dependency order with `MO=`, so the objects go
   to `$(KERNEL_OUT)/atom-connsys` and `connsys/` stays source only.
   LineageOS installs them to `vendor/lib/modules` and generates
   `modules.dep`; `rootdir/etc/init.atom.wifi.rc` loads them.

   The script is an order-only prerequisite of the kernel image, so it
   does not make the kernel rule out of date by itself. The modules are
   built because LineageOS's inline kernel build runs the kernel make (and
   the external module build) on every build.

To change a driver: in its repository, `repo start atom-kernel-7.3.8-dev .`
(or check out the branch), commit, then build; push the branch to the fork
so others get it with `repo sync`. The script can also be run by hand from
the top of the tree after `source build/envsetup.sh`:
`device/xiaomi/atom/connsys/extract-sources.sh`.

## compat/

Written for this port (`Copyright (C) 2026 weimings`). Mainline Linux 7.3
lacks APIs and vendor drivers that the MediaTek code expects:

| File | Content |
|---|---|
| `atom_compat.h` | API shims for Linux 6.x to 7.3 (`class_create`, `strlcpy`, `strncpy`, timer renames, ...), force-included |
| `atom_conn_config.h` | MediaTek Kconfig values (`CONFIG_MTK_COMBO`, `CONFIG_MTK_PLATFORM`, ...) from the stock 4.14 `atom_user_defconfig`, force-included |
| `linux/of_gpio.h` | `<linux/of_gpio.h>` was removed; MT6873 connsys has none of these GPIOs |
| `mtk_disp_notify.h` | MediaTek display notifier: no such driver in mainline, registration succeeds, no events |
| `mtk_ccci_common.h` | CCCI (modem) is not used; empty |
| `mtk_wcn_cmb_stub.h` | Forwards to `<mt-plat/mtk_wcn_cmb_stub.h>` from kernel_device_modules-6.1 |
| `soc/mediatek/emi.h` | Forwards to the atom kernel's `<memory/mediatek/emi.h>` |

## License / 许可

GPL-2.0 (the kernel module code and everything built with it), see
[COPYING](COPYING) and [LICENSES/GPL-2.0](LICENSES/GPL-2.0). `Android.mk`
is Apache-2.0 like the rest of the device tree.
