#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 weimings
#
# 交叉编译 Valkyrie (PanVK 的另一个 v9 移植, 只有 Vulkan 驱动) 给 atom (Android arm64),
# 并用它替换 vendor/xiaomi/atom-mesa 里的 PanVK。GLES 仍用 Mesa Panfrost。
#
# 源码: https://github.com/weimings/valkyrie 分支 atom-kernel-7.3.8-dev
#       基于 skiretic/valkyrie (Mesa main + v9 提交) + atom 的 Android 修改
#
# 用法: build-valkyrie-android.sh [host|android|install|all]   (默认 all; 已配置过的目录只做增量编译)
#   host:    本机 mesa_clc / vtn_bindgen2 / panfrost_compile (必须用 Valkyrie 自己的源码编), 装到 $TOOLS
#   android: 交叉编译 Vulkan 驱动, 去符号后放到 $OUT/vulkan.valkyrie.so
#   install: 用它替换 $LINEAGE/vendor/xiaomi/atom-mesa/lib64/libvulkan_panfrost.so
#            (要先运行 build-mesa-android.sh install; 以后再运行那个脚本的 install 会换回 PanVK)
#
# 环境变量 (括号里是默认值):
#   VALKYRIE_SRC  Valkyrie 源码 (必填)
#   NDK           Android NDK r27c (必填, 或用 $ANDROID_NDK_HOME)
#   LINEAGE       LineageOS 源码树 (本脚本在 device/xiaomi/atom/mesa/ 时自动取上 4 级目录)
#   WORK          本脚本的输出目录 ($VALKYRIE_SRC/build-atom)
#   TOOLS         本机工具目录 ($WORK/host-tools)
#   OUT           产物目录 ($WORK/out)
#   JOBS          并行数 (12)
set -eu
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SRC=${VALKYRIE_SRC:?用 VALKYRIE_SRC=... 指定 Valkyrie 源码 (weimings/valkyrie 分支 atom-kernel-7.3.8-dev)}
NDK=${NDK:-${ANDROID_NDK_HOME:?用 NDK=... 指定 Android NDK r27c}}
LINEAGE=${LINEAGE:-$(cd "$HERE/../../../.." && pwd)}
WORK=${WORK:-$SRC/build-atom}
TOOLS=${TOOLS:-$WORK/host-tools}
OUT=${OUT:-$WORK/out}
JOBS=${JOBS:-12}
NDKBIN=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
[ -x "$NDKBIN/clang" ] || { echo "找不到 NDK: $NDK (用 NDK=... 指定)"; exit 1; }
[ -f "$SRC/src/panfrost/vulkan/panvk_physical_device.c" ] || { echo "找不到 Valkyrie 源码: $SRC"; exit 1; }
mkdir -p "$WORK" "$TOOLS" "$OUT"
CROSS=$WORK/android-aarch64.ini
sed "s|@NDK@|$NDK|" "$HERE/android-aarch64.ini.in" > "$CROSS.tmp"
cmp -s "$CROSS.tmp" "$CROSS" 2>/dev/null && rm "$CROSS.tmp" || mv "$CROSS.tmp" "$CROSS"
what=${1:-all}
cd "$SRC"

if [ "$what" = host ] || [ "$what" = all ]; then
    if [ ! -f build-host/build.ninja ]; then
        meson setup build-host --buildtype=release -Dplatforms= -Dglx=disabled -Degl=disabled -Dgbm=disabled \
            -Dopengl=false -Dgles1=disabled -Dgles2=disabled -Dgallium-drivers= -Dvulkan-drivers=panfrost \
            -Dtools= -Dllvm=enabled -Dshared-llvm=enabled -Dmesa-clc=enabled -Dinstall-mesa-clc=true \
            -Dprecomp-compiler=enabled -Dinstall-precomp-compiler=true -Dpanfrost-rust=false -Dxmlconfig=disabled \
            -Dzstd=disabled -Dvalgrind=disabled -Dlibunwind=disabled -Dlmsensors=disabled -Dbuild-tests=false
    fi
    nice -n 10 ninja -C build-host -j "$JOBS" src/compiler/clc/mesa_clc src/compiler/spirv/vtn_bindgen2 \
        src/panfrost/clc/panfrost_compile
    cp build-host/src/compiler/clc/mesa_clc build-host/src/compiler/spirv/vtn_bindgen2 \
       build-host/src/panfrost/clc/panfrost_compile "$TOOLS/"
fi

if [ "$what" = android ] || [ "$what" = install ] || [ "$what" = all ]; then
    export PATH=$TOOLS:$PATH
    if [ ! -f build-android/build.ninja ]; then
        meson setup build-android --cross-file "$CROSS" --buildtype=debugoptimized -Db_ndebug=false \
            -Dplatforms=android -Dplatform-sdk-version=37 -Dandroid-stub=true -Dandroid-libbacktrace=disabled \
            -Dgallium-drivers= -Dvulkan-drivers=panfrost -Degl=disabled -Dgles1=disabled -Dgles2=disabled \
            -Dopengl=false -Dglx=disabled -Dgbm=disabled -Dllvm=disabled -Dmesa-clc=system -Dprecomp-compiler=system \
            -Dallow-fallback-for=libdrm -Dxmlconfig=disabled -Dzstd=disabled -Dexpat=disabled -Dvalgrind=disabled \
            -Dlibunwind=disabled -Dpanfrost-rust=false -Dbuild-tests=false -Dtools=
    fi
    nice -n 10 ninja -C build-android -j "$JOBS" src/panfrost/vulkan/libvulkan_valkyrie.so
    "$NDKBIN/llvm-strip" -o "$OUT/vulkan.valkyrie.so" build-android/src/panfrost/vulkan/libvulkan_valkyrie.so
    sha256sum "$OUT/vulkan.valkyrie.so"
fi

if [ "$what" = install ] || [ "$what" = all ]; then
    V=$LINEAGE/vendor/xiaomi/atom-mesa
    [ -f "$V/Android.bp" ] || { echo "没有 $V: 先运行 build-mesa-android.sh install"; exit 1; }
    [ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "Valkyrie 源码有未提交的改动, 不安装"; exit 1; }
    rev=$(git log -1 --format='%h %s' | cut -c1-80)
    cp "$OUT/vulkan.valkyrie.so" "$V/lib64/libvulkan_panfrost.so"
    ( cd "$V" && sha256sum lib64/*.so ) > "$V/SHA256SUMS"
    echo "Valkyrie $rev" > "$V/VULKAN_DRIVER"
    echo "已用 Valkyrie ($rev) 替换 $V/lib64/libvulkan_panfrost.so"; cat "$V/SHA256SUMS"
fi
