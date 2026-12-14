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

## 可选：用 Valkyrie 替换 PanVK

[Valkyrie](https://github.com/skiretic/valkyrie) 是 PanVK 的另一个 v9 移植（Mesa main，
作者 skiretic，在 Mali-G77 上测试），只有 Vulkan 驱动。它已经在 atom 上接入成功：
HWUI 和 SurfaceFlinger 用它渲染，dEQP-VK 子集和日常使用与 PanVK 没有区别。GLES 仍用上面编出的
Mesa Panfrost。默认还是 PanVK。

注意：Valkyrie 不是通过一致性认证的 Vulkan 实现，作者说明只用于测试和爱好用途。

### 源码

https://github.com/weimings/valkyrie 分支 `atom-kernel-7.3.8-dev`：skiretic/valkyrie 分支
`valkyrie`（c4d27f8dd55）加上 atom 的 4 个提交：

- u_gralloc：线性缓冲和 RGB_888（同上面 Mesa 的修改）
- PanVK 没有批次的提交保留等待（同上面 Mesa 的修改）
- v9 在 Android 上暴露两个队列（HWUI 要求至少两个）
- 内核不支持 `DRM_IOCTL_SYNCOBJ_TRANSFER` 时改用 sync file：主线 panfrost 没有
  `DRIVER_SYNCOBJ_TIMELINE`，原版 Valkyrie 第一次绘制就 DEVICE_LOST

### 编译进镜像

依赖与上面相同。先按上面生成 `vendor/xiaomi/atom-mesa`，再用 Valkyrie 替换其中的 Vulkan 驱动：

```
cd <LineageOS 源码树>
MESA_SRC=<mesa-panvk-g57 源码> NDK=<NDK r27c> device/xiaomi/atom/mesa/build-mesa-android.sh install
VALKYRIE_SRC=<valkyrie 源码> NDK=<NDK r27c> device/xiaomi/atom/mesa/build-valkyrie-android.sh all
```

| 参数 | 作用 |
|---|---|
| `host` | 本机工具。必须用 Valkyrie 自己的源码编，不能用 Mesa 26.3 的 |
| `android` | 交叉编译，去符号后放到 `$OUT/vulkan.valkyrie.so` |
| `install` | 编译并替换 `vendor/xiaomi/atom-mesa/lib64/libvulkan_panfrost.so`，更新 `SHA256SUMS` |
| `all`（默认） | 以上全部 |

模块名仍是 `vulkan.panfrost`，`ro.hardware.vulkan=panfrost` 和 `device.mk` 都不用改。
`vendor/xiaomi/atom-mesa/VULKAN_DRIVER` 记录当前用的是哪个驱动。之后编译镜像即可。

换回 PanVK：重新运行 `build-mesa-android.sh install`。

### 不重编镜像，在手机上替换

需要 userdebug 镜像和 adb root。用 `build-valkyrie-android.sh android` 编出 `vulkan.valkyrie.so` 后：

- 临时试用（重启后恢复 PanVK）：

  ```
  adb root
  adb push vulkan.valkyrie.so /data/local/tmp/
  adb shell 'stop; mount --bind /data/local/tmp/vulkan.valkyrie.so /vendor/lib64/hw/vulkan.panfrost.so; start'
  ```

  换回：`adb shell 'stop; umount /vendor/lib64/hw/vulkan.panfrost.so; start'`。
  必须先 `stop`：框架运行时驱动被 SurfaceFlinger 映射着，`umount` 会失败。
- 长期替换：`adb remount` 后把它推送为 `/vendor/lib64/hw/vulkan.panfrost.so`，再重启。

确认在用 Valkyrie：`adb shell dumpsys SurfaceFlinger` 的 RE Vulkan 一节里，设备名是 `Mali-G57 MC5 (Valkyrie)`（PanVK 是 `Mali-G57 MC5`）。

## 文件

- `build-mesa-android.sh`：编译和安装脚本
- `build-valkyrie-android.sh`：编译 Valkyrie 并替换 PanVK（可选）
- `android-aarch64.ini.in`：meson 交叉编译文件模板，写法取自 Mesa `docs/android.rst`（MIT），
  `@NDK@` 由脚本替换
- `Android.bp.in`：5 个 `cc_prebuilt_library_shared`（libgallium_dri、libEGL_mesa、
  libGLESv1_CM_mesa、libGLESv2_mesa、vulkan.panfrost），`@MESA_REV@` 由脚本替换
- `atom-mesa.mk`：Soong 命名空间和 PRODUCT_PACKAGES

## 许可

脚本和模板：MIT。Mesa 本身主要为 MIT 许可，见 Mesa 源码 `docs/license.rst`。Valkyrie 沿用 Mesa 的许可。
