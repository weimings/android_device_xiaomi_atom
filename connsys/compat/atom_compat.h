/* SPDX-License-Identifier: GPL-2.0-only */
/*
 * Copyright (C) 2026 weimings
 *
 * Linux 4.14 -> 7.3 compatibility for the MediaTek connectivity modules.
 * Force-included into every file (-include), so keep it to API shims only.
 */
#ifndef __ATOM_CONN_COMPAT_H__
#define __ATOM_CONN_COMPAT_H__

#include <linux/version.h>	/* the vendor code uses LINUX_VERSION_CODE without including it */
#include <linux/device.h>
#include <linux/dma-mapping.h>
#include <linux/string.h>
#include <linux/time64.h>
#include <linux/timekeeping.h>
#include <linux/ktime.h>
#include <linux/timer.h>
#include <linux/pm_wakeup.h>
#include <linux/sched/clock.h>

/* struct timeval / timespec and do_gettimeofday() were removed (y2038). */
struct timeval {
	long tv_sec;
	long tv_usec;
};
#define timespec timespec64
static inline void do_gettimeofday(struct timeval *tv)
{
	struct timespec64 ts;

	ktime_get_real_ts64(&ts);
	tv->tv_sec = ts.tv_sec;
	tv->tv_usec = ts.tv_nsec / NSEC_PER_USEC;
}
#define ktime_to_timespec(kt)	ktime_to_timespec64(kt)
#define getnstimeofday(ts)	ktime_get_real_ts64(ts)
#define get_monotonic_boottime(ts) ktime_get_boottime_ts64(ts)

/* dma_zalloc_coherent() was folded into dma_alloc_coherent() (always zeroes). */
#define dma_zalloc_coherent(d, s, h, f)	dma_alloc_coherent(d, s, h, f)

/*
 * arm64 __dma_flush_area/__dma_unmap_area are no longer exported. Every user
 * in these drivers touches dma_alloc_coherent() memory, which needs no
 * maintenance, so they are no-ops here.
 */
#define __dma_flush_area(p, s)		do { (void)(p); (void)(s); } while (0)
#define __dma_unmap_area(p, s, d)	do { (void)(p); (void)(s); } while (0)

/*
 * class_create() lost its owner argument in 6.4. Older vendor code passes
 * (THIS_MODULE, name), newer code checks LINUX_VERSION_CODE and passes (name):
 * accept both.
 */
#define __atom_class_create_sel(_1, _2, f, ...)	f
#define __atom_class_create2(owner, name)	(class_create)(name)
#define __atom_class_create1(name)		(class_create)(name)
#define class_create(...) \
	__atom_class_create_sel(__VA_ARGS__, __atom_class_create2, \
				__atom_class_create1)(__VA_ARGS__)


/* strncpy() was removed in 7.x; keep its exact semantics for vendor code. */
static inline char *atom_strncpy(char *dst, const char *src, size_t n)
{
	size_t i;

	for (i = 0; i < n && src[i]; i++)
		dst[i] = src[i];
	for (; i < n; i++)
		dst[i] = '\0';
	return dst;
}
#define strncpy(d, s, n)	atom_strncpy(d, s, n)

#include <linux/io.h>
#include <linux/rtc.h>

/* ioremap_nocache() was removed in 5.6; ioremap() is uncached on arm64. */
#define ioremap_nocache(a, s)		ioremap(a, s)

/* timer renames: from_timer (6.16), del_timer[_sync] (6.15). */
#define from_timer(var, cb, field)	timer_container_of(var, cb, field)
#define del_timer(t)			timer_delete(t)
#define del_timer_sync(t)		timer_delete_sync(t)

/* rtc_time_to_tm() (32-bit seconds) was removed in 5.6. */
#define rtc_time_to_tm(t, tm)		rtc_time64_to_tm((time64_t)(t), tm)

#include <linux/alarmtimer.h>
/* alarm_start_relative() became alarm_start_timer(..., true) in 6.x. */
#define alarm_start_relative(a, kt)	alarm_start_timer(a, kt, true)

/* MODULE_SUPPORTED_DEVICE() was removed in 5.12. */
#define MODULE_SUPPORTED_DEVICE(name)

/* netif_rx_ni() was folded into netif_rx() in 5.18. */
#define netif_rx_ni(skb)		netif_rx(skb)

/* strlcpy() was removed in 6.8; strscpy() always NUL-terminates. */
#define strlcpy(d, s, n)		strscpy(d, s, n)

#endif
