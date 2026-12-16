#!/vendor/bin/sh
# Redmi 10X 5G (atom): power on the MT6873 connsys Wi-Fi once at boot.
#
# The Wi-Fi function is switched on here and stays on: the Wi-Fi HAL does
# not load or power the driver (libwifi-hal has no driver control set).
# Sequence verified by hand on the phone (stock wlan_assistant order):
#   1. wmt_launcher has powered on connsys (kernel log "OPID(3) type(9) ok")
#   2. NVRAM to /dev/wmtWifi as "WR-BUF:NVRAM" + nvdata APCFG/APRDEB/WIFI,
#      in a single write
#   3. "1" to /dev/wmtWifi: gen4m starts, wlan0/p2p0 appear

# Kernel log: logd is not running yet at post-fs-data
log() { echo "atom-wifi: $*" > /dev/kmsg; }

NVRAM=/mnt/vendor/nvdata/APCFG/APRDEB/WIFI
CMD=/data/vendor/wifi/nvram-cmd.bin

# Wait up to $1 half-second steps for the command "$2 ..." to succeed.
wait_for() {
    n=$1; shift
    while [ $n -gt 0 ]; do
        "$@" && return 0
        sleep 0.5
        n=$((n - 1))
    done
    return 1
}

launcher_done() { dmesg | grep -q "OPID(3) type(9) ok"; }

if ! wait_for 60 test -c /dev/wmtWifi; then
    log "/dev/wmtWifi missing (wmt_chrdev_wifi/wlan_drv_gen4m not loaded)"
    exit 1
fi
if ! wait_for 60 launcher_done; then
    log "connsys not powered on by wmt_launcher"
    exit 1
fi

if [ -r $NVRAM ]; then
    printf 'WR-BUF:NVRAM' > $CMD
    cat $NVRAM >> $CMD
    # One write(): dd reads the whole file into one 8 KiB block
    if dd if=$CMD of=/dev/wmtWifi bs=8192 count=1 2>/dev/null; then
        log "NVRAM written ($(wc -c < $NVRAM) bytes)"
    else
        log "NVRAM write failed"
    fi
    rm -f $CMD
else
    log "$NVRAM not readable, the driver uses its defaults"
fi

sleep 1
if ! echo 1 > /dev/wmtWifi; then
    log "Wi-Fi power on failed"
    exit 1
fi
if wait_for 20 test -d /sys/class/net/wlan0; then
    log "Wi-Fi on, wlan0 ready"
else
    log "Wi-Fi on, but no wlan0"
    exit 1
fi
