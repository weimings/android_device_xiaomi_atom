# Mesa (Panfrost GLES + PanVK Vulkan) for atom

The GPU stack is built outside the Android build with the NDK and installed as
prebuilts into `vendor/xiaomi/atom-mesa`. `device.mk` inherits
`vendor/xiaomi/atom-mesa/atom-mesa.mk`, so this step has to run before the
LineageOS build.

GPU 驱动在 Android 编译之外用 NDK 交叉编译，生成预编译库放到
`vendor/xiaomi/atom-mesa`。`device.mk` 引用 `vendor/xiaomi/atom-mesa/atom-mesa.mk`，
所以要先做这一步，再编译 LineageOS。

## 源码

https://github.com/weimings/mesa-panvk-g57 分支 `atom-kernel-7.3.8-dev`：

- Mesa 26.3.0-rc3
- [ut-slayer/mesa-panvk-g57](https://github.com/ut-slayer/mesa-panvk-g57) 分支 `panvk-v9-26.3`：
  Juan Manuel López Carrillo 把 PanVK 移植到 v9 (Mali-G57) 的提交
- atom 的 4 个提交：EGL/gralloc 缓存、Android 上启用 v9、u_gralloc 线性缓冲和更多 HAL 格式、
  PanVK 没有批次的提交保留等待

## 依赖

- Android NDK r27c
- 本机：meson、ninja、python3 (mako、pyyaml)、bison、flex、glslang、
  LLVM/Clang 和 libclc、SPIRV-LLVM-Translator（本机工具 mesa_clc 需要）
- 网络：第一次配置时 meson 自动下载 libdrm 子项目

## 用法

```
cd <LineageOS 源码树>
MESA_SRC=<mesa-panvk-g57 源码> NDK=<NDK r27c> \
    device/xiaomi/atom/mesa/build-mesa-android.sh all
```

`MESA_SRC` 和 `NDK` 必填（`NDK` 也可以用 `ANDROID_NDK_HOME`）。`LINEAGE` 默认是脚本所在目录往上 4 级（即源码树根目录）。

| 参数 | 作用 |
|---|---|
| `host` | 本机编译 mesa_clc、vtn_bindgen2、panfrost_compile，放到 `$TOOLS` |
| `android` | 测试版（`build-android`，库名不带后缀，用于推到 `/data/local/tmp` 单独测试），去符号后放到 `$OUT` |
| `sys` | 系统版（`build-android-sys`，`libEGL_mesa.so` 等 Android 加载器要求的名字） |
| `install` | 编译系统版，去符号后生成 `$LINEAGE/vendor/xiaomi/atom-mesa`（`lib64/`、`Android.bp`、`atom-mesa.mk`、`SHA256SUMS`） |
| `all`（默认） | 以上全部 |

环境变量和默认值见脚本开头。已经配置过的 build 目录只做增量编译。`install` 要求 Mesa 源码没有
未提交的改动，生成的 `Android.bp` 里记录了 Mesa 的提交号。

## 文件

- `build-mesa-android.sh`：编译和安装脚本
- `android-aarch64.ini.in`：meson 交叉编译文件模板，写法取自 Mesa `docs/android.rst`（MIT），
  `@NDK@` 由脚本替换
- `Android.bp.in`：5 个 `cc_prebuilt_library_shared`（libgallium_dri、libEGL_mesa、
  libGLESv1_CM_mesa、libGLESv2_mesa、vulkan.panfrost），`@MESA_REV@` 由脚本替换
- `atom-mesa.mk`：Soong 命名空间和 PRODUCT_PACKAGES

## 许可

脚本和模板：MIT。Mesa 本身主要为 MIT 许可，见 Mesa 源码 `docs/license.rst`。
