# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 weimings
#
# Build entry for the MT6873 connsys kernel modules (Wi-Fi now, Bluetooth
# later), called by LineageOS (TARGET_KERNEL_EXT_MODULES) as
#   make -C <ext module root>/atom KERNEL_SRC=<kernel> O=<kernel out> \
#        ARCH=... CC=... [INSTALL_MOD_PATH=... modules_install]
# extract-sources.sh copies this file and compat/ to <ext module root>/atom
# and the MediaTek sources next to it (see README.md). Build output goes to
# $(O)/atom-connsys (MO=), the source directories stay clean.
#
# Modules, in load order:
#   btif_drv.ko        btif/          BTIF (kernel_device_modules-6.1)
#   connadp.ko         connadp/       WMT build-in adapter (same repository)
#   wmt_drv.ko         wmt/           WMT (connectivity-common)
#   wmt_chrdev_wifi.ko wlan-adaptor/  Wi-Fi adaptor, /dev/wmtWifi
#   wlan_drv_gen4m.ko  wlan-gen4m/    Wi-Fi driver

KERNEL_SRC ?= /lib/modules/$(shell uname -r)/build
SRC_ROOT := $(abspath $(CURDIR)/..)
OUT_ROOT := $(abspath $(if $(O),$(O),$(SRC_ROOT)/out))/atom-connsys

COMPAT  := $(SRC_ROOT)/atom/compat
BTIF    := $(SRC_ROOT)/btif
CONNADP := $(SRC_ROOT)/connadp
MTPLAT  := $(SRC_ROOT)/include/mt-plat
WMT     := $(SRC_ROOT)/wmt
ADAPTOR := $(SRC_ROOT)/wlan-adaptor
GEN4M   := $(SRC_ROOT)/wlan-gen4m

# Vendor headers and the Linux 7.3 shims for all MediaTek trees.
COMPAT_CFLAGS := -I$(COMPAT) -I$(SRC_ROOT)/include -I$(MTPLAT) -I$(BTIF)/inc -I$(CONNADP)/common \
	-I$(WMT)/common_main/include -I$(WMT)/common_main/linux/include \
	-I$(WMT)/debug_utility \
	-include $(COMPAT)/atom_conn_config.h \
	-include $(COMPAT)/atom_compat.h \
	-Wno-missing-prototypes -Wno-missing-declarations

# Vendor Makefiles. btif/common's own include paths ($(srctree)/$(src)/...)
# do not work for an out-of-tree build, so they are given here.
BTIF_ARGS := CONFIG_MTK_BTIF=m
BTIF_CFLAGS := -I$(BTIF)/inc -I$(BTIF)/plat_inc -DBTIF_DBG_SUPPORT=0
CONNADP_ARGS := CONFIG_MTK_COMBO=m ATOM_CONNADP=y

# WMT with its own Kbuild: MT6873 SoC connsys (CONSYS_6873), BTIF host
# interface, user build (no WMT debug commands).
WMT_ARGS := KO_CODE_PATH=$(WMT) CONFIG_MTK_COMBO=y MTK_PLATFORM=mt6873 \
	CONFIG_MTK_COMBO_CHIP_CONSYS_6873=y CONFIG_MTK_BTIF=y \
	CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH=y TARGET_BUILD_VARIANT=user \
	KBUILD_EXTRA_SYMBOLS="$(OUT_ROOT)/btif/Module.symvers $(OUT_ROOT)/connadp/Module.symvers"

ADAPTOR_ARGS := MODULE_NAME=wmt_chrdev_wifi CONNAC_VER=1_0 \
	CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH=n \
	KBUILD_EXTRA_SYMBOLS="$(OUT_ROOT)/btif/Module.symvers $(OUT_ROOT)/connadp/Module.symvers $(OUT_ROOT)/wmt/Module.symvers"

# Newer clang warnings that gen4m builds with -Werror; no CFI in this kernel.
GEN4M_WARN := -Wno-error=null-pointer-subtraction -Wno-error=cast-function-type-strict \
	-Wno-error=array-bounds -Wno-error=unused-variable \
	-Wno-error=unused-but-set-variable -Wno-error=implicit-fallthrough \
	-Wno-error=tautological-overlap-compare -Wno-error=undef \
	-Wno-error=unused-function

# SOC2_2X2 = soc2_0 firmware, WMT path; same values as the stock atom build.
GEN4M_ARGS := KO_CODE_PATH=$(GEN4M) KO_PATH=$(GEN4M) \
	MTK_COMBO_CHIP=SOC2_2X2 WLAN_CHIP_ID=6873 CONFIG_MTK_COMBO_WIFI_HIF=axi \
	CONFIG_MTK_PLATFORM=mt6873 CONFIG_WLAN_PLATFORM=mt6873 \
	MTK_ANDROID_WMT=y MTK_ANDROID_EMI=y WIFI_IP_SET=3 MODULE_NAME=wlan_drv_gen4m \
	CONFIG_MTK_COMBO_WIFI=m CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH=y \
	CONFIG_MTK_AEE_FEATURE=n CONFIG_MODIFY_TX_POWER_BY_BAT_VOLT=n \
	KBUILD_EXTRA_SYMBOLS="$(OUT_ROOT)/btif/Module.symvers $(OUT_ROOT)/connadp/Module.symvers $(OUT_ROOT)/wmt/Module.symvers $(OUT_ROOT)/wlan-adaptor/Module.symvers"

KMAKE := $(MAKE) -C $(KERNEL_SRC)
# $(call kmod,<dir>,<output name>,<args>,<extra KCFLAGS>,<target>)
kmod = $(KMAKE) M=$(1) MO=$(OUT_ROOT)/$(2) $(3) KCFLAGS="$(COMPAT_CFLAGS) $(4)" $(5)

all modules:
	@test -f $(SRC_ROOT)/SOURCES || { echo "$(SRC_ROOT): run extract-sources.sh first"; exit 1; }
	mkdir -p $(OUT_ROOT)/btif $(OUT_ROOT)/connadp $(OUT_ROOT)/wmt $(OUT_ROOT)/wlan-adaptor $(OUT_ROOT)/wlan-gen4m
	$(call kmod,$(BTIF),btif,$(BTIF_ARGS),$(BTIF_CFLAGS),modules)
	$(call kmod,$(CONNADP),connadp,$(CONNADP_ARGS),,modules)
	$(call kmod,$(WMT),wmt,$(WMT_ARGS),,modules)
	$(call kmod,$(ADAPTOR),wlan-adaptor,$(ADAPTOR_ARGS),,modules)
	$(call kmod,$(GEN4M),wlan-gen4m,$(GEN4M_ARGS),$(GEN4M_WARN),modules)

modules_install:
	$(call kmod,$(BTIF),btif,$(BTIF_ARGS),$(BTIF_CFLAGS),modules_install)
	$(call kmod,$(CONNADP),connadp,$(CONNADP_ARGS),,modules_install)
	$(call kmod,$(WMT),wmt,$(WMT_ARGS),,modules_install)
	$(call kmod,$(ADAPTOR),wlan-adaptor,$(ADAPTOR_ARGS),,modules_install)
	$(call kmod,$(GEN4M),wlan-gen4m,$(GEN4M_ARGS),$(GEN4M_WARN),modules_install)

clean:
	rm -rf $(OUT_ROOT)

.PHONY: all modules modules_install clean
