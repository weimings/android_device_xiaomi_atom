# LineageOS 24 for Redmi 10X 5G (atom)

Device tree for running LineageOS 24 (Android 17) on the Redmi 10X 5G (atom, MediaTek
Dimensity 820 / MT6873) with a mainline Linux 7.3 kernel and an open-source graphics
stack: MediaTek DRM display, Mesa Panfrost (GLES) and PanVK (Vulkan) on the Mali-G57,
drm_hwcomposer and minigbm. There is no TEE, modem or camera support. This is a
hobby port, not a daily-driver ROM.

Redmi 10X 5G（atom，天玑 820 / MT6873）的 LineageOS 24（Android 17）设备树。内核是主线
Linux 7.3，显示和 GPU 全部用开源驱动：MediaTek DRM、Mesa Panfrost（GLES）和 PanVK（Vulkan）、
drm_hwcomposer、minigbm。没有 TEE、基带和相机，不适合日常使用。

## 硬件状态

| 功能 | 状态 | 说明 |
|---|---|---|
| 显示 | 可用 | MediaTek DRM（OVL0 → RDMA0 → DSI0 → S6E8FC01），DSI 1188 Mb/s，59.86 Hz，OVL 多平面叠加 |
| GPU | 可用 | GLES：Mesa Panfrost；Vulkan 1.3：PanVK v9（可换成 Valkyrie，见 [mesa/README.md](mesa/README.md)）。HWUI 和 SurfaceFlinger 用 Vulkan 渲染 |
| 触摸 | 可用 | |
| 按键 | 可用 | 电源键、音量键 |
| 导航 | 可用 | 导航栏、手势和边缘返回 |
| 刘海、圆角、状态栏高度 | 可用 | 资源 overlay，数值取自原厂 |
| 音频（扬声器） | 可用 | AOSP 默认 AIDL HAL；CS35L41 保护 DSP 加载原厂固件和本机校准 |
| 电池 | 可用 | 电量显示（AOSP 示例 health HAL） |
| USB、adb | 可用 | |
| 息屏、亮屏 | 可用 | 含自动息屏 |
| 亮度调节 | 可用 | 面板 DCS 背光（0x51，0 到 1023）。亮度条位置与面板级别一致，最低 1%（级别 10），见 `configs/displayconfig/display_port_0.xml` |
| 深度休眠、省电 | 不可用 | init.atom.rc 持有 `atom_bringup` wake_lock，系统不进入深度休眠；CPU 空闲状态（cpuidle）未开启 |
| 蓝牙 | 不可用 | 没有 HAL，相关进程反复崩溃 |
| Wi-Fi | 可用 | 扫描 2.4G/5G，连接网络（已测 2.4G）；热点 2.4G/5G，可与 Wi-Fi 同时开。驱动来自 Motorola 的 MediaTek 开源仓库（BTIF、WMT、gen4m），见 [connsys/README.md](connsys/README.md) |
| 基带（通话、短信、移动数据） | 不可用 | |
| 相机、指纹 | 不可用 | |
| 传感器 | 未接入 | 内核里 BMI220 可用，Android 没有传感器 HAL |
| 振动 | 未接入 | 用的是 AOSP 示例 HAL |
| 加密、TEE | 无 | userdata 不加密，keymint 和 gatekeeper 为软件实现 |

其他已知问题：

- SELinux 为 permissive。
- adb 不需要授权并以 root 运行（`ro.adb.secure=0`），只适合开发。
- 内核日志有 DSI HFP/HBP 警告。1188 Mb/s 高于原厂的 1098 Mb/s，原厂速率下只有约 55.98 Hz。
- 启动兜底：内核参数 `rtc_mt6397.lk_fallback_timeout=600`，开机完成（`sys.boot_completed=1`）
  后才清除"下次进 recovery"标志。600 秒内没有开机完成，手机会自动进 recovery。

## 启动链

LK 只接受带原厂 DTB 的 header v2 boot.img，并且会改写 DTB。所以 boot.img 的 kernel 字段放的是
一个小 shim（`shim/`），由 LK 启动，再把主线内核和主线 DTB 放到正确的位置并跳转。内核命令行
写进主线 DTB。给 LK 用的原厂 DTB 版权归原厂，不在本仓库里，编译前用 `extract-lk-dtb.sh` 从手机提取。

## 仓库

| 路径 | 仓库 | 分支 |
|---|---|---|
| device/xiaomi/atom | https://github.com/weimings/android_device_xiaomi_atom | atom-lineage-24.0-dev |
| kernel/xiaomi/atom | https://github.com/weimings/android_kernel_xiaomi_atom | atom-7.3.8-dev |
| kernel/xiaomi/atom-modules/kernel_device_modules-6.1 | https://github.com/weimings/kernel-kernel_device_modules-6.1（BTIF） | atom-kernel-7.3.8-dev |
| kernel/xiaomi/atom-modules/connectivity-common | https://github.com/weimings/vendor-mediatek-kernel_modules-connectivity-common（WMT） | atom-kernel-7.3.8-dev |
| kernel/xiaomi/atom-modules/wlan-adaptor | https://github.com/weimings/vendor-mediatek-kernel_modules-connectivity-wlan-adaptor | atom-kernel-7.3.8-dev |
| kernel/xiaomi/atom-modules/wlan-gen4m | https://github.com/weimings/vendor-mediatek-kernel_modules-connectivity-wlan-core-gen4m | atom-kernel-7.3.8-dev |
| external/minigbm | AOSP 原仓库，打上 `patches/external/minigbm/` 的补丁 | android-17.0.0_r1 |
| build/make、vendor/lineage | LineageOS 原仓库，打上 `patches/build/make/`、`patches/vendor/lineage/` 的补丁（可选，加快增量整编） | lineage-24.0 |
| Mesa（不在源码树里） | https://github.com/weimings/mesa-panvk-g57 | atom-kernel-7.3.8-dev |
| Valkyrie（可选，不在源码树里） | https://github.com/weimings/valkyrie | atom-kernel-7.3.8-dev |
| vendor/xiaomi/atom | 不提供，用 `extract-files.py` 从原厂系统提取 | |
| vendor/xiaomi/atom-mesa | 不提供，用 `mesa/build-mesa-android.sh install` 生成 | |
| vendor/xiaomi/atom-lk | 不提供，用 `extract-lk-dtb.sh` 从手机提取 | |

内核基于主线 v7.3.8 和 Radiqal 的 atom 主线移植。minigbm 的补丁加了 simpledrm 后端，并让
gralloc 放弃 DRM master，父提交和应用方法见 [patches/external/minigbm/README.md](patches/external/minigbm/README.md)。

`.repo/local_manifests/atom.xml`：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<manifest>
  <remote name="weimings" fetch="https://github.com/weimings" />

  <project path="device/xiaomi/atom" name="android_device_xiaomi_atom"
           remote="weimings" revision="atom-lineage-24.0-dev" />
  <project path="kernel/xiaomi/atom" name="android_kernel_xiaomi_atom"
           remote="weimings" revision="atom-7.3.8-dev" />

  <!-- connsys (Wi-Fi) 驱动, 见 connsys/README.md -->
  <project path="kernel/xiaomi/atom-modules/kernel_device_modules-6.1"
           name="kernel-kernel_device_modules-6.1"
           remote="weimings" revision="atom-kernel-7.3.8-dev" clone-depth="1" />
  <project path="kernel/xiaomi/atom-modules/connectivity-common"
           name="vendor-mediatek-kernel_modules-connectivity-common"
           remote="weimings" revision="atom-kernel-7.3.8-dev" />
  <project path="kernel/xiaomi/atom-modules/wlan-adaptor"
           name="vendor-mediatek-kernel_modules-connectivity-wlan-adaptor"
           remote="weimings" revision="atom-kernel-7.3.8-dev" />
  <project path="kernel/xiaomi/atom-modules/wlan-gen4m"
           name="vendor-mediatek-kernel_modules-connectivity-wlan-core-gen4m"
           remote="weimings" revision="atom-kernel-7.3.8-dev" />
</manifest>
```

connsys 驱动：编译时 `connsys/extract-sources.sh` 自动从这 4 个仓库取出需要的源码，组装到
`kernel/xiaomi/atom-modules/connsys/`（临时目录，每次编译刷新，不要在里面改代码）。`source build/envsetup.sh` 时
设备树的 `vendorsetup.sh` 会创建组装目录，并在它和这 4 个仓库里放空的 `.find-ignore`（不提交），
让编译系统不读其中厂商的 Android.mk/Android.bp（见 [connsys/README.md](connsys/README.md)）。

## 编译

1. 同步 LineageOS 24（分支 lineage-24.0）和上面的 local manifest。主机除了 LineageOS 要求的工具，还需要 `rsync`（connsys 源码提取用）。
2. 给 external/minigbm 打补丁：

   ```
   cd external/minigbm
   git am ../../device/xiaomi/atom/patches/external/minigbm/*.patch
   ```

   父提交是 ce79bbee67b3（android-17.0.0_r1）。每次 `repo sync` 后要重新打。

   可选：给 build/make 和 vendor/lineage 打补丁，避免每次整编都重跑 Kati（不改文件的增量整编 723 秒降到 272 秒），
   两个要一起打，见 [patches/build/make/README.md](patches/build/make/README.md)：

   ```
   cd build/make && git am ../../device/xiaomi/atom/patches/build/make/*.patch && cd ../..
   cd vendor/lineage && git am ../../device/xiaomi/atom/patches/vendor/lineage/*.patch && cd ../..
   ```
3. 提取闭源文件：CS35L41 功放固件，connsys 的 WMT 程序（wmt_loader、wmt_launcher）和 Wi-Fi 固件（见 `proprietary-files.txt`）：

   ```
   cd device/xiaomi/atom
   ./extract-files.py <原厂系统的解包目录>
   ```

   生成 `vendor/xiaomi/atom`。
4. 从手机提取 LK 用的原厂 DTB：

   ```
   cd device/xiaomi/atom
   ./extract-lk-dtb.sh
   ```

   生成 `vendor/xiaomi/atom-lk/lk-stock.dtb`。没有它，编译时会报错停止。脚本读取手机 boot 分区里的
   boot.img，取出其中的 DTB。条件不满足时报错，不提取：
   - 只连接一台手机（或用 `ANDROID_SERIAL` 指定），处于 adb device 或 recovery 状态；
   - 手机是 atom，adb 有 root 权限。原厂 MIUI 没有 root，可以先刷入 OrangeFox 等第三方 recovery，
     在 recovery 里运行；已经刷了本设备树编出的 userdebug 系统也可以；
   - boot 分区是 header v2 的 boot.img，里面是 MT6873 的 DTB。

   只在原厂 MIUI V13.0.8.0.SJHCNXM 的 DTB 上验证过，其他版本的 DTB 脚本会给出提示。
5. 编译 Mesa 并生成 `vendor/xiaomi/atom-mesa`，见 [mesa/README.md](mesa/README.md)：

   ```
   MESA_SRC=<mesa-panvk-g57 源码> NDK=<NDK r27c> \
       device/xiaomi/atom/mesa/build-mesa-android.sh all
   ```

   可选：用 Valkyrie 替换 PanVK，见 mesa/README.md 的“可选：用 Valkyrie 替换 PanVK”。

6. 编译：

   ```
   source build/envsetup.sh
   lunch lineage_atom-cp2a-userdebug
   m bootimage superimage
   ```

## 刷机

需要已解锁的 bootloader。在 LK 的 fastboot 下刷 boot 和 super：

```
fastboot flash boot out/target/product/atom/boot.img
fastboot flash super out/target/product/atom/super.img
fastboot reboot
```

第一次从 MIUI 刷入时还要格式化 userdata，手机上的数据会全部丢失。preloader、lk、tee、md1img 等
底层分区沿用官方固件，不要动。**绝对不要写 efuse 分区。** 刷机前建议用 mtkclient 备份全部分区。

## 许可

我们自己写的文件：

- `AndroidProducts.mk`、`BoardConfig.mk`、`device.mk`、`lineage_atom.mk`：Apache-2.0（与 LineageOS 一致）。
- `overlay/`、`mesa/` 的脚本和模板、`extract-lk-dtb.sh`：MIT，见文件头。
  `mesa/android-aarch64.ini.in` 的写法取自 Mesa `docs/android.rst`（MIT）。
- `connsys/`（connsys 内核模块的编译入口、兼容头文件、源码提取脚本）：GPL-2.0，见 `connsys/COPYING`；
  其中 `connsys/Android.mk` 为 Apache-2.0。`vendorsetup.sh`：Apache-2.0。
- 没有许可头的文件（`rootdir/`、`shim/`、`sepolicy/`、`configs/manifest.xml`、
  `configs/media/media_codecs.xml`、`configs/wifi/`、`mesa/atom-mesa.mk`、各 README 等）：MIT。

来自别人的文件，保留原版权：

- `setup-makefiles.py`：LineageOS `tools/extract-utils` 的模板，原样使用，Apache-2.0。
- `extract-files.py`：由同一处的模板删减而来，Apache-2.0。
- `configs/audio/audio_policy_configuration.xml`：AOSP
  `frameworks/av/services/audiopolicy/config/audio_policy_configuration_generic.xml`，
  加了 bluetooth 模块，Apache-2.0。
- `patches/external/minigbm/`：对 AOSP minigbm 的补丁，所改文件保留 Chromium OS 的版权和 BSD 风格许可。
- `patches/build/make/`、`patches/vendor/lineage/`：对 LineageOS 编译系统的补丁，所改文件保留原来的 Apache-2.0 许可。

不在本仓库里：

- 原厂固件（`extract-files.py` 提取）和 LK 用的原厂 DTB（`extract-lk-dtb.sh` 提取），版权归原厂。
- `overlay/` 中的圆角、刘海、状态栏高度等数值取自原厂 MIUI 的 overlay。

## 致谢

- Radiqal：MT6873/atom 的主线内核移植
- Juan Manuel López Carrillo、ut-slayer：PanVK 的 v9（Mali-G57）移植
- skiretic：Valkyrie（PanVK 的 v9 移植，Mesa main）
- Mesa、LineageOS、AOSP、drm_hwcomposer、minigbm 的开发者
