# vendor/lineage 补丁

修复增量整编每次都重跑 Kati 的问题，原因和效果见 [patches/build/make/README.md](../../build/make/README.md)。
要和那边的补丁一起打：build/make 的 `lunch` 把编译类型作为第 3 个参数传给 `check_product`，
这里 LineageOS 覆盖的 `check_product` 用 `TARGET_BUILD_VARIANT=$3` 跑 dumpvars。

## 父提交

| 项 | 值 |
|---|---|
| 仓库 | https://github.com/LineageOS/android_vendor_lineage（分支 lineage-24.0） |
| 提交 | a0465dc2d15a12d6aa39242cf5ff33a977cf27cc |
| 作者 | Nolen Johnson <johnsonnolen@gmail.com> |
| 日期 | 2026-11-02 12:23:38 -0500 |
| 标题 | release: Bump Security String to 2026-12-01 |

## 补丁

`0001-build-Use-the-lunch-variant-in-check_product.patch`（作者 weimings），只改 `build/envsetup.sh` 一行。
所改文件保留原来的 Apache-2.0 许可。

## 应用

```
cd vendor/lineage
git am ../../device/xiaomi/atom/patches/vendor/lineage/*.patch
```

`repo sync` 会把 vendor/lineage 恢复到 manifest 的版本，同步后要重新应用。
