# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 weimings
#
# Assemble the connsys kernel module sources (extract-sources.sh) before the
# kernel build, which builds them as TARGET_KERNEL_EXT_MODULES. Order-only:
# the script runs on every build but only touches files whose content
# changed, so the kernel rule is not made out of date by it.

ifeq ($(TARGET_DEVICE),atom)

ATOM_CONNSYS_DIR := $(call my-dir)

.PHONY: atom-connsys-sources
atom-connsys-sources:
	$(hide) $(ATOM_CONNSYS_DIR)/extract-sources.sh

$(TARGET_OUT_INTERMEDIATES)/KERNEL_OBJ/arch/$(TARGET_ARCH)/boot/$(BOARD_KERNEL_IMAGE_NAME): | atom-connsys-sources

endif
