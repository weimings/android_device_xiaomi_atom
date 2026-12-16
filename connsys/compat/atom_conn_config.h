/* SPDX-License-Identifier: GPL-2.0-only */
/*
 * Copyright (C) 2026 weimings
 *
 * MediaTek connectivity Kconfig values for atom, taken from the stock
 * 4.14 arch/arm64/configs/vendor/atom_user_defconfig (mt6873-dev e689a5230).
 * These are vendor symbols that do not exist in the mainline Kconfig.
 */
#ifndef __ATOM_CONN_CONFIG_H__
#define __ATOM_CONN_CONFIG_H__
#define CONFIG_MTK_PLATFORM "mt6873"
#define CONFIG_MACH_MT6873 1
#define CONFIG_MTK_COMBO 1
#define CONFIG_MTK_COMBO_CHIP "CONSYS_6873"
#define CONFIG_MTK_COMBO_CHIP_CONSYS_6873 1
#define CONFIG_MTK_COMBO_BT 1
#define CONFIG_MTK_COMBO_GPS 1
#define CONFIG_MTK_COMBO_WIFI 1
#define CONFIG_MTK_FMRADIO 1
#define CONFIG_MTK_BTIF 1
#define CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH 1
#define CONFIG_MTK_PMIC_CHIP_MT6359P 1
#endif
