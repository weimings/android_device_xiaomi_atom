/* SPDX-License-Identifier: GPL-2.0-only */
/*
 * Copyright (C) 2026 weimings
 *
 * <linux/of_gpio.h> was removed. The users here are combo-chip and antenna
 * swap GPIOs, which the MT6873 SoC connsys does not have, so report none.
 */
#ifndef __ATOM_COMPAT_OF_GPIO_H__
#define __ATOM_COMPAT_OF_GPIO_H__
#include <linux/errno.h>
#include <linux/gpio.h>
#include <linux/of.h>
static inline int of_get_named_gpio(const struct device_node *np,
				    const char *name, int index)
{
	return -ENOENT;
}
static inline int of_get_gpio(const struct device_node *np, int index)
{
	return -ENOENT;
}
#endif
