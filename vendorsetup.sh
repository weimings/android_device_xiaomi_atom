# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 weimings
#
# Sourced by build/envsetup.sh (source_vendorsetup), so it runs in the
# user's shell before any build: no exit, no set -e, no global variables.
#
# The connsys driver repositories in kernel/xiaomi/atom-modules (see
# connsys/README.md) carry vendor Android.mk, Android.bp and BUILD.bazel
# files that are not for this build, and connsys/extract-sources.sh copies
# them into the assembly directory kernel/xiaomi/atom-modules/connsys. The
# build's finder, which runs at the start of every m, skips a directory
# that has a .find-ignore file. Create the assembly directory and put an
# empty .find-ignore into it and into each repository (not committed;
# listed in the repository's local .git/info/exclude so git status does not
# show it).

__atom_find_ignore() {
	local top mods repo exclude
	top=$(gettop 2>/dev/null) || return 0
	[ -n "$top" ] || return 0
	mods=$top/kernel/xiaomi/atom-modules
	[ -d "$mods" ] || return 0
	mkdir -p "$mods/connsys"
	[ -f "$mods/connsys/.find-ignore" ] || echo -n > "$mods/connsys/.find-ignore"
	for repo in kernel_device_modules-6.1 connectivity-common wlan-adaptor wlan-gen4m; do
		repo=$mods/$repo
		[ -d "$repo" ] || continue
		[ -f "$repo/.find-ignore" ] || echo -n > "$repo/.find-ignore"
		exclude=$(git -C "$repo" rev-parse --git-path info/exclude 2>/dev/null) || continue
		case $exclude in /*) ;; *) exclude=$repo/$exclude ;; esac
		mkdir -p "$(dirname "$exclude")"
		grep -qx '/.find-ignore' "$exclude" 2>/dev/null || echo '/.find-ignore' >> "$exclude"
	done
}
__atom_find_ignore
unset -f __atom_find_ignore
