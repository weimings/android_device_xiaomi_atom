# build/make 补丁

修复增量整编每次都重跑 Kati 的问题。要和 `patches/vendor/lineage/` 的补丁一起打：这边让 `lunch` 把
编译类型传给 `check_product`，那边让 `check_product` 用它。

## 原因

`check_product` 用空的 `TARGET_BUILD_VARIANT`（按 eng 处理）跑一次 dumpvars。从 Android 15 开始，
这次 dumpvars 会重写 `out/soong/release-config/release_config-<product>-<release>.vars` 和指纹文件，
接着 lunch 用真正的编译类型再写一遍。内容一样但修改时间变了，所以每次整编都重跑 Kati（这里约 1 分 40 秒），
build.prop、NOTICE 文件和依赖它们的镜像也跟着重做。

效果（Redmi 10X 5G，不改任何文件再整编一次）：723 秒降到 272 秒。

## 父提交

| 项 | 值 |
|---|---|
| 仓库 | https://github.com/LineageOS/android_build（分支 lineage-24.0） |
| 提交 | 90d006387398ae6899145e6531a304500cfa0f70 |
| 作者 | Alexander Koskovich <akoskovich@pm.me> |
| 日期 | 2026-09-29 14:53:10 -0400 |
| 标题 | Revert "releasetools: build_super_image: Do not set readonly attr" |

## 补丁

`0001-envsetup-Pass-the-lunch-variant-to-check_product.patch`（作者 weimings），只改 `envsetup.sh` 两行：
`lunch` 调用 `check_product` 时多传一个参数 `$variant`。所改文件保留原来的 Apache-2.0 许可。

## 应用

```
cd build/make
git am ../../device/xiaomi/atom/patches/build/make/*.patch
```

`repo sync` 会把 build/make 恢复到 manifest 的版本，同步后要重新应用。
