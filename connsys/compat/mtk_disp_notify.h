/* SPDX-License-Identifier: GPL-2.0-only */
/*
 * Copyright (C) 2026 weimings
 *
 * The MediaTek display notifier (mtk_disp_notifier_register) belongs to the
 * vendor DRM driver and does not exist in mainline. Registration succeeds but
 * no events are delivered, so gen4m keeps its default (screen-on) perf
 * monitor state and WMT its default blank state. The constant values are arbitrary; nothing sends them.
 */
#ifndef __ATOM_COMPAT_MTK_DISP_NOTIFY_H__
#define __ATOM_COMPAT_MTK_DISP_NOTIFY_H__
#include <linux/notifier.h>

#define MTK_DISP_EARLY_EVENT_BLANK	0x10
#define MTK_DISP_EVENT_BLANK		0x11
#define MTK_DISP_BLANK_UNBLANK		0
#define MTK_DISP_BLANK_POWERDOWN	4

static inline int mtk_disp_notifier_register(const char *source,
					     struct notifier_block *nb)
{
	return 0;
}

static inline int mtk_disp_notifier_unregister(struct notifier_block *nb)
{
	return 0;
}
#endif
