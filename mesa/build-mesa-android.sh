#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 weimings
#
# 交叉编译 Mesa (Panfrost GLES + PanVK Vulkan) 给 atom (Android arm64), 并生成 vendor/xiaomi/atom-mesa
#
# 源码: https://github.com/weimings/mesa-panvk-g57 分支 atom-kernel-7.3.8-dev
#       基于 ut-slayer/mesa-panvk-g57 panvk-v9-26.3 (Mesa 26.3.0-rc3 + Juan Manuel López Carrillo 的 v9 提交)
# 步骤参照 Mesa docs/android.rst:
#   1. 本机编出 mesa_clc / vtn_bindgen2 / panfrost_compile (build-host)
#   2. 用 NDK r27c 交叉编译 (build-android*), libdrm 由 meson 子项目自动获取
#
# 用法: build-mesa-android.sh [host|android|sys|install|all]   (默认 all; 已配置过的目录只做增量编译)
#   host:    本机工具, 装到 $TOOLS
#   android: 测试版 (build-android, 库名不带后缀, 用于 /data/local/tmp 单独测试), 去符号后放到 $OUT
#   sys:     系统版 (build-android-sys, libEGL_mesa.so 等, Android 加载器要求的名字)
#   install: 把系统版去符号后生成到 $LINEAGE/vendor/xiaomi/atom-mesa (Android.bp + atom-mesa.mk)
#
# 环境变量 (括号里是默认值):
#   MESA_SRC  Mesa 源码 (必填)
#   NDK       Android NDK r27c (必填, 或用 $ANDROID_NDK_HOME)
#   LINEAGE   LineageOS 源码树 (本脚本在 device/xiaomi/atom/mesa/ 时自动取上 4 级目录)
#   WORK      本脚本的输出目录 ($MESA_SRC/build-atom), 里面放生成的交叉编译文件
#   TOOLS     本机工具目录 ($WORK/host-tools)
#   OUT       测试版产物目录 ($WORK/out)
#   JOBS      并行数 (12)
set -eu
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SRC=${MESA_SRC:?用 MESA_SRC=... 指定 Mesa 源码 (weimings/mesa-panvk-g57 分支 atom-kernel-7.3.8-dev)}
NDK=${NDK:-${ANDROID_NDK_HOME:?用 NDK=... 指定 Android NDK r27c}}
LINEAGE=${LINEAGE:-$(cd "$HERE/../../../.." && pwd)}
WORK=${WORK:-$SRC/build-atom}
TOOLS=${TOOLS:-$WORK/host-tools}
OUT=${OUT:-$WORK/out}
JOBS=${JOBS:-12}
NDKBIN=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
[ -x "$NDKBIN/clang" ] || { echo "找不到 NDK: $NDK (用 NDK=... 指定)"; exit 1; }
[ -d "$SRC/src/panfrost" ] || { echo "找不到 Mesa 源码: $SRC (用 MESA_SRC=... 指定)"; exit 1; }
# 交叉编译文件由模板生成 (未跟踪文件, 不影响 install 的干净检查)
mkdir -p "$WORK"
CROSS=$WORK/android-aarch64.ini
sed "s|@NDK@|$NDK|" "$HERE/android-aarch64.ini.in" > "$CROSS.tmp"
cmp -s "$CROSS.tmp" "$CROSS" 2>/dev/null && rm "$CROSS.tmp" || mv "$CROSS.tmp" "$CROSS"
what=${1:-all}
cd "$SRC"

if [ "$what" = host ] || [ "$what" = all ]; then
    if [ ! -f build-host/build.ninja ]; then
        meson setup build-host --buildtype=release -Dplatforms= -Dglx=disabled -Degl=disabled -Dgbm=disabled \
            -Dopengl=false -Dgles1=disabled -Dgles2=disabled -Dgallium-drivers=panfrost -Dvulkan-drivers=panfrost \
            -Dtools= -Dllvm=enabled -Dshared-llvm=enabled -Dmesa-clc=enabled -Dinstall-mesa-clc=true \
            -Dprecomp-compiler=enabled -Dinstall-precomp-compiler=true -Dpanfrost-rust=false -Dxmlconfig=disabled \
            -Dzstd=disabled -Dvalgrind=disabled -Dlibunwind=disabled -Dlmsensors=disabled -Dbuild-tests=false
    fi
    nice -n 10 ninja -C build-host -j "$JOBS" src/compiler/clc/mesa_clc src/compiler/spirv/vtn_bindgen2 \
        src/panfrost/clc/panfrost_compile
    mkdir -p "$TOOLS"
    cp build-host/src/compiler/clc/mesa_clc build-host/src/compiler/spirv/vtn_bindgen2 \
       build-host/src/panfrost/clc/panfrost_compile "$TOOLS/"
fi

if [ "$what" = android ] || [ "$what" = all ]; then
    export PATH=$TOOLS:$PATH
    if [ ! -f build-android/build.ninja ]; then
        meson setup build-android --cross-file "$CROSS" --buildtype=debugoptimized -Db_ndebug=false \
            -Dplatforms=android -Dplatform-sdk-version=37 -Dandroid-stub=true -Dandroid-libbacktrace=disabled \
            -Dgallium-drivers=panfrost -Dvulkan-drivers=panfrost -Degl=enabled -Dgles1=enabled -Dgles2=enabled \
            -Dopengl=false -Dglx=disabled -Dgbm=disabled -Dllvm=disabled -Dmesa-clc=system -Dprecomp-compiler=system \
            -Dallow-fallback-for=libdrm -Dxmlconfig=disabled -Dzstd=disabled -Dexpat=disabled -Dvalgrind=disabled \
            -Dlibunwind=disabled -Dpanfrost-rust=false -Dbuild-tests=false -Dtools=
    fi
    nice -n 10 ninja -C build-android -j "$JOBS"
    mkdir -p "$OUT"
    B=build-android
    for f in src/panfrost/vulkan/libvulkan_panfrost.so src/egl/libEGL.so src/gallium/targets/dri/libgallium_dri.so \
             src/mesa/glapi/es2api/libGLESv2.so src/mesa/glapi/es1api/libGLESv1_CM.so \
             subprojects/libdrm-2.4.133/libdrm.so; do
        "$NDKBIN/llvm-strip" -o "$OUT/$(basename "$f")" "$B/$f"
    done
    ls -l "$OUT"
fi

if [ "$what" = sys ] || [ "$what" = install ] || [ "$what" = all ]; then
    export PATH=$TOOLS:$PATH
    if [ ! -f build-android-sys/build.ninja ]; then
        meson setup build-android-sys --cross-file "$CROSS" --buildtype=debugoptimized -Db_ndebug=false \
            -Dplatforms=android -Dplatform-sdk-version=37 -Dandroid-stub=true -Dandroid-libbacktrace=disabled \
            -Dgallium-drivers=panfrost -Dvulkan-drivers=panfrost -Degl=enabled -Dgles1=enabled -Dgles2=enabled \
            -Dopengl=false -Dglx=disabled -Dgbm=disabled -Dllvm=disabled -Dmesa-clc=system -Dprecomp-compiler=system \
            -Dallow-fallback-for=libdrm -Dxmlconfig=disabled -Dzstd=disabled -Dexpat=disabled -Dvalgrind=disabled \
            -Dlibunwind=disabled -Dpanfrost-rust=false -Dbuild-tests=false -Dtools= \
            -Degl-lib-suffix=_mesa -Dgles-lib-suffix=_mesa
    fi
    nice -n 10 ninja -C build-android-sys -j "$JOBS"
fi

if [ "$what" = install ] || [ "$what" = all ]; then
    [ -d "$LINEAGE/build/make" ] || { echo "$LINEAGE 不是 LineageOS 源码树 (用 LINEAGE=... 指定)"; exit 1; }
    [ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "Mesa 源码有未提交的改动, 不生成 vendor 目录"; exit 1; }
    V=$LINEAGE/vendor/xiaomi/atom-mesa
    rev=$(git log -1 --format='%h %s' | cut -c1-80)
    mkdir -p "$V/lib64"
    for f in src/egl/libEGL_mesa.so src/mesa/glapi/es1api/libGLESv1_CM_mesa.so src/mesa/glapi/es2api/libGLESv2_mesa.so \
             src/gallium/targets/dri/libgallium_dri.so src/panfrost/vulkan/libvulkan_panfrost.so; do
        "$NDKBIN/llvm-strip" -o "$V/lib64/$(basename "$f")" "build-android-sys/$f"
    done
    sed "s|@MESA_REV@|$rev|" "$HERE/Android.bp.in" > "$V/Android.bp"
    cp "$HERE/atom-mesa.mk" "$V/atom-mesa.mk"
    ( cd "$V" && sha256sum lib64/*.so ) > "$V/SHA256SUMS"
    echo "PanVK $rev" > "$V/VULKAN_DRIVER"    # build-valkyrie-android.sh install 会改成 Valkyrie
    echo "已生成 $V (Mesa $rev)"; cat "$V/SHA256SUMS"
fi

