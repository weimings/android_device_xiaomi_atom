#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 weimings
#
# Assemble the MT6873 connsys kernel module sources for the LineageOS build.
#
# Takes the committed HEAD of each driver repository under
# kernel/xiaomi/atom-modules/ (synced by repo, see README.md): branch
# atom-kernel-7.3.8-dev if it exists locally (repo start), otherwise the
# commit repo checked out. It copies the parts that are built, plus the
# build entry from
# this directory, into kernel/xiaomi/atom-modules/connsys/. That directory
# is a temporary copy, not a repository: it is refreshed on every build and
# must not be edited. Files whose content did not change keep their mtime,
# so an unchanged tree does not rebuild the modules.
#
# Run from the top of the LineageOS tree. The build runs it before the
# kernel (connsys/Android.mk); it can also be run by hand.
set -euo pipefail

TOP=${ANDROID_BUILD_TOP:-$PWD}
cd "$TOP"
[ -f build/envsetup.sh ] || { echo "extract-sources.sh: run from the top of the LineageOS tree" >&2; exit 1; }

HERE=device/xiaomi/atom/connsys
REPOS=kernel/xiaomi/atom-modules
DEST=$REPOS/connsys
BRANCH=atom-kernel-7.3.8-dev
KDM=$REPOS/kernel_device_modules-6.1

# <destination>|<repository>|<path in the repository>[ <path>...]
# A single directory path is copied with its contents to <destination>;
# several paths keep their names below the common parent.
SOURCES=(
	"btif|$KDM|drivers/misc/mediatek/btif/common"
	"connadp|$KDM|drivers/misc/mediatek/connectivity/Makefile drivers/misc/mediatek/connectivity/common"
	"include/mt-plat|$KDM|drivers/misc/mediatek/include/mt-plat/mtk_wcn_cmb_stub.h"
	"wmt|$REPOS/connectivity-common|."
	"wlan-adaptor|$REPOS/wlan-adaptor|."
	"wlan-gen4m|$REPOS/wlan-gen4m|."
)

log() { echo "extract-sources.sh: $*"; }
die() { echo "extract-sources.sh: $*" >&2; exit 1; }

# rsync: -c compares content, so unchanged files are left alone; without -t
# a changed file gets the current time and make rebuilds it.
sync_dir() { mkdir -p "$2"; rsync -rlpc --delete "$1"/ "$2"/; }

# vendorsetup.sh (source build/envsetup.sh) creates $DEST with a .find-ignore
# so that the finder skips the vendor Android.mk/Android.bp files copied
# into it. Without the marker the next build would read them.
[ -f "$DEST/.find-ignore" ] ||
	die "$DEST/.find-ignore is missing; run 'source build/envsetup.sh' first"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/atom-connsys.XXXXXX")
trap 'rm -rf "$TMP"' EXIT
LIST=$TMP/SOURCES
: > "$LIST"

for entry in "${SOURCES[@]}"; do
	IFS='|' read -r dst repo paths <<< "$entry"
	git -C "$repo" rev-parse --git-dir > /dev/null 2>&1 ||
		die "$repo is missing; sync it with repo (README.md)"
	# repo sync leaves a detached HEAD at the manifest revision; a local
	# branch exists only after "repo start" (when working on the driver).
	if rev=$(git -C "$repo" rev-parse -q --verify "refs/heads/$BRANCH^{commit}"); then
		ref=$BRANCH
	elif rev=$(git -C "$repo" rev-parse -q --verify "HEAD^{commit}"); then
		ref=HEAD
	else
		die "$repo has no commit checked out"
	fi
	# shellcheck disable=SC2086
	if [ -n "$(git -C "$repo" status --porcelain --untracked-files=no -- $paths)" ]; then
		log "warning: $repo has uncommitted changes, they are not used"
	fi
	stage=$TMP/$dst
	mkdir -p "$stage"
	# shellcheck disable=SC2086
	git -C "$repo" archive --format=tar "$rev" -- $paths | tar -x -C "$stage"
	set -- $paths
	if [ $# -eq 1 ] && [ "$1" != . ] && [ -d "$stage/$1" ]; then
		src=$stage/$1
	elif [ $# -eq 1 ] && [ "$1" != . ]; then
		src=$stage/$(dirname "$1")
	elif [ $# -gt 1 ]; then
		src=$stage/$(dirname "$1")
	else
		src=$stage
	fi
	sync_dir "$src" "$DEST/$dst"
	echo "$dst: $repo $ref $rev" >> "$LIST"
done

# Build entry and compat headers from the device tree (working tree, like
# every other device tree file in the build).
mkdir -p "$TMP/atom"
cp "$HERE/Makefile" "$TMP/atom/"
cp -r "$HERE/compat" "$TMP/atom/"
sync_dir "$TMP/atom" "$DEST/atom"
echo "atom: $HERE (device tree)" >> "$LIST"

cmp -s "$LIST" "$DEST/SOURCES" || cp "$LIST" "$DEST/SOURCES"
log "$DEST ready"
sed 's/^/  /' "$DEST/SOURCES"
