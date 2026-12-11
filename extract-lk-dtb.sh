#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 weimings
#
# 从手机的 boot 分区提取 LK 需要的原厂 DTB, 放到 vendor/xiaomi/atom-lk/lk-stock.dtb。
#
# LK 只接受带原厂 DTB 的 boot.img (见 shim/)。这个 DTB 版权归原厂, 不放在本仓库里, 由本脚本
# 从手机上提取。手机上可以是原厂 boot.img, 也可以是本设备树编出的 boot.img (里面就是原厂 DTB)。
#
# 提取条件 (不满足时报错退出, 不提取):
#   - 主机有 adb 和 python3, 本脚本位于 LineageOS 源码树的 device/xiaomi/atom/
#   - 只连接了一台手机 (或用 ANDROID_SERIAL 指定), 处于 adb device 或 recovery 状态
#   - 手机是 atom (ro.product.device), adb 有 root 权限 (userdebug/eng 系统, 或 OrangeFox/TWRP 等 recovery;
#     原厂 MIUI 没有 root, 不能用)
#   - boot 分区是 Android boot.img header v2, 带 DTB, DTB 是 MT6873 的 DT 表
#
# 用法: ./extract-lk-dtb.sh
# 环境变量: ADB (adb 路径, 默认 PATH 里的 adb), ANDROID_SERIAL (多台手机时指定)
set -eu
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TOP=$(cd "$HERE/../../.." && pwd)
OUTDIR=$TOP/vendor/xiaomi/atom-lk
UNPACK=$TOP/system/tools/mkbootimg/unpack_bootimg.py
ADB=${ADB:-adb}
# 已知的原厂 DTB (MIUI V13.0.8.0.SJHCNXM); 其他版本的 DTB 不同, 只给提示
KNOWN_SHA256=57d03c8572861b34b27bd8d835a19bf822895d86d223b7d5eaa1da4eabcfc11d

fail() { echo "失败: $*" >&2; exit 1; }
adbs() { timeout -k 5 "$1" "$ADB" "${@:2}" </dev/null; }

command -v "$ADB" >/dev/null 2>&1 || fail "找不到 adb (用 ADB=... 指定)"
command -v python3 >/dev/null 2>&1 || fail "找不到 python3"
[ -f "$UNPACK" ] || fail "找不到 $UNPACK: 本脚本要放在 LineageOS 源码树的 device/xiaomi/atom/ 下运行"

# 手机连接状态
if [ -z "${ANDROID_SERIAL:-}" ]; then
    n=$(adbs 10 devices | awk 'NR>1 && NF>=2' | wc -l)
    [ "$n" -eq 1 ] || fail "连接了 $n 台 adb 设备, 需要正好一台 (或用 ANDROID_SERIAL 指定)"
fi
state=$(adbs 10 get-state 2>/dev/null || true)
case "$state" in
    device|recovery) ;;
    *) fail "手机不在 adb device/recovery 状态 (当前: ${state:-未连接})" ;;
esac

dev=$(adbs 10 shell getprop ro.product.device | tr -d '\r')
[ "$dev" = atom ] || fail "手机不是 atom (ro.product.device=$dev)"

# root 权限: 不是 root 时试一次 adb root (只有 userdebug/eng 系统可以)
uid=$(adbs 10 shell id -u | tr -d '\r')
if [ "$uid" != 0 ]; then
    adbs 20 root >/dev/null 2>&1 || true
    sleep 3
    adbs 30 wait-for-any-device >/dev/null 2>&1 || true
    uid=$(adbs 10 shell id -u 2>/dev/null | tr -d '\r')
    [ "$uid" = 0 ] || fail "adb 没有 root 权限 (原厂 MIUI 不行; 请用 userdebug 系统或 OrangeFox/TWRP recovery)"
fi

blk=""
for p in /dev/block/by-name/boot /dev/block/platform/bootdevice/by-name/boot; do
    if adbs 10 shell "[ -e $p ] && echo ok" | grep -q ok; then blk=$p; break; fi
done
[ -n "$blk" ] || fail "手机上找不到 boot 分区"

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
adbs 120 exec-out "dd if=$blk bs=1048576 2>/dev/null" > "$TMP/boot.img" || fail "读取 $blk 失败"
[ "$(head -c 8 "$TMP/boot.img")" = "ANDROID!" ] || fail "boot 分区不是 Android boot.img"

python3 "$UNPACK" --boot_img "$TMP/boot.img" --out "$TMP/unpack" > "$TMP/info.txt" 2>&1 \
    || fail "解包 boot.img 失败: $(tail -1 "$TMP/info.txt")"
ver=$(sed -n 's/^boot image header version: *//p' "$TMP/info.txt")
[ "$ver" = 2 ] || fail "boot.img header 版本是 ${ver:-未知}, 不是 2"
[ -s "$TMP/unpack/dtb" ] || fail "boot.img 里没有 DTB"

# DTB 是 Android DT 表 (magic d7b7ab1e), 里面是 MT6873 的 FDT
python3 - "$TMP/unpack/dtb" <<'EOF' || fail "DTB 不是 MT6873 的 DT 表"
import struct, sys
b = open(sys.argv[1], 'rb').read()
if b[:4] != b'\xd7\xb7\xab\x1e':
    sys.exit("not an Android DT table")
i = b.find(b'\xd0\x0d\xfe\xed')
if i < 0 or b'mediatek,MT6873' not in b[i:i + struct.unpack('>I', b[i + 4:i + 8])[0]]:
    sys.exit("no MT6873 FDT")
EOF

mkdir -p "$OUTDIR"
cp "$TMP/unpack/dtb" "$OUTDIR/lk-stock.dtb"
sum=$(sha256sum "$OUTDIR/lk-stock.dtb" | cut -d' ' -f1)
echo "已提取: $OUTDIR/lk-stock.dtb ($(stat -c %s "$OUTDIR/lk-stock.dtb") 字节)"
echo "sha256: $sum"
if [ "$sum" = "$KNOWN_SHA256" ]; then
    echo "与原厂 MIUI V13.0.8.0.SJHCNXM 的 DTB 一致"
else
    echo "提示: 与 V13.0.8.0.SJHCNXM 的 DTB 不同 (手机上可能是其他固件版本), 只在这个版本上验证过"
fi
