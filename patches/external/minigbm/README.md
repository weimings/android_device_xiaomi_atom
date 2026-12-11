# external/minigbm 补丁

LineageOS 24 直接使用 AOSP 的 minigbm，GitHub 上没有可以 fork 的仓库，所以改动以补丁形式放在这里。

## 父提交

| 项 | 值 |
|---|---|
| 仓库 | https://android.googlesource.com/platform/external/minigbm |
| 标签 | android-17.0.0_r1（LineageOS 24 manifest 中 aosp remote 的默认 revision） |
| 提交 | ce79bbee67b3e2ea7abb110e1415e9ceceaa6471 |
| 作者 | Android Build Coastguard Worker <android-build-coastguard-worker@google.com> |
| 日期 | 2026-03-28 16:15:58 -0700 |
| 标题 | Snap for 15110852 from 4a29ca04b18e41be10e13403b48446f65cd715ba to 26Q2-release |

## 补丁

`0001-minigbm-simpledrm-and-drmhwc-for-Redmi-10X-5G-atom.patch`（作者 weimings），改了 3 个文件：

- `dumb_driver.c`、`drv.c`：加 simpledrm 的 dumb 后端，并加入后端列表
- `cros_gralloc/cros_gralloc_driver.cc`：gralloc 打开 card 节点后放弃 DRM master。第一个打开
  primary 节点的进程会成为 DRM master，gralloc 抢先拿到后 drm_hwcomposer 就无法设置显示模式

这 3 个文件保留原来的 Chromium OS 版权行，在后面加了 weimings 的版权行。

## 应用

```
cd external/minigbm
git checkout ce79bbee67b3e2ea7abb110e1415e9ceceaa6471   # 或确认 HEAD 就是这个提交
git am ../../device/xiaomi/atom/patches/external/minigbm/*.patch
```

`repo sync` 会把 external/minigbm 恢复到 manifest 的版本，同步后要重新应用。
