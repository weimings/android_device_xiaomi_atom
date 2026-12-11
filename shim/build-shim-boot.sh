#!/bin/bash
# Build the atom boot.img: LK -> shim -> mainline kernel.
#
# LK requires a header v2 boot.img with the stock DTB and edits that DTB
# heavily before jumping to the kernel; a mainline DTB does not survive that.
# The kernel field therefore holds a small shim. LK decompresses it to
# 0x40080000 and jumps there; the shim copies the mainline DTB to 0x4bc80000
# and the mainline Image to 0x40200000 (2 MiB aligned, text_offset is 0),
# invalidates the D-cache for both and jumps to the kernel with x0 = DTB.
# The kernel command line and initrd location are written into the mainline
# DTB here, because LK does not pass its own command line through.
#
# Used by shim-bootimg.mk during the Android build; all tools are passed in.

set -euo pipefail

usage() {
    echo "usage: $0 --kernel Image --dtb mainline.dtb --ramdisk ramdisk.img --lk-dtb stock.dtb"
    echo "          --cmdline STR --out boot.img --tmp DIR"
    echo "          --mkbootimg PATH --fdtput PATH --clang PATH --objcopy PATH --gzip PATH"
    exit 2
}

while [ $# -gt 0 ]; do
    case "$1" in
        --kernel) KERNEL=$2 ;; --dtb) DTB=$2 ;; --ramdisk) RAMDISK=$2 ;;
        --lk-dtb) LK_DTB=$2 ;; --cmdline) CMDLINE=$2 ;; --out) OUT=$2 ;; --tmp) TMP=$2 ;;
        --mkbootimg) MKBOOTIMG=$2 ;; --fdtput) FDTPUT=$2 ;; --clang) CLANG=$2 ;;
        --objcopy) OBJCOPY=$2 ;; --gzip) GZIP_TOOL=$2 ;;
        *) usage ;;
    esac
    shift 2
done
for v in KERNEL DTB RAMDISK LK_DTB CMDLINE OUT TMP MKBOOTIMG FDTPUT CLANG OBJCOPY GZIP_TOOL; do
    [ -n "${!v:-}" ] || { echo "missing --${v,,}"; usage; }
done

LOAD=0x40080000      # where LK decompresses and enters the kernel field (stock layout)
LK_KERNEL_SIZE=0x7c00000   # LK reserves this much for the kernel at LOAD
KDST=0x40200000      # mainline Image, 2 MiB aligned, inside LK's kernel reservation
DTBDST=0x4bc80000    # LK's dtb_kernel_addr_mb, 0x80000 bytes
RDADDR=0x47c80000    # LK loads the ramdisk here

rm -rf "$TMP"; mkdir -p "$TMP"

# Mainline DTB with command line and initrd location
cp "$DTB" "$TMP/mainline.dtb"
rdsz=$(stat -c %s "$RAMDISK")
"$FDTPUT" -t s "$TMP/mainline.dtb" /chosen bootargs "$CMDLINE"
"$FDTPUT" -t x "$TMP/mainline.dtb" /chosen linux,initrd-start 0x0 "$RDADDR"
"$FDTPUT" -t x "$TMP/mainline.dtb" /chosen linux,initrd-end 0x0 "$(printf '0x%x' $((RDADDR + rdsz)))"
dtbsz=$(stat -c %s "$TMP/mainline.dtb")
[ "$dtbsz" -lt $((0x80000)) ] || { echo "mainline DTB too large: $dtbsz"; exit 1; }

cat > "$TMP/shim.S" <<EOF
	.section .text
	.global _head
_head:
	b	start			/* arm64 Image header, LK does not parse it */
	.long	0
	.quad	0			/* text_offset */
	.quad	_end - _head		/* image_size */
	.quad	0xa			/* flags */
	.quad	0, 0, 0
	.ascii	"ARM\x64"
	.long	0
start:
	/* DTB first: its source lies inside the Image's destination range */
	ldr	x1, =dtb_start
	ldr	x2, =dtb_end
	ldr	x3, =$DTBDST
1:	cmp	x1, x2
	b.hs	2f
	ldr	x6, [x1], #8
	str	x6, [x3], #8
	b	1b
2:	/* Image: destination above source and overlapping, copy backwards */
	ldr	x1, =kimg_end
	ldr	x2, =kimg_start
	ldr	x3, =$KDST
	sub	x4, x1, x2
	add	x5, x3, x4
3:	cmp	x1, x2
	b.ls	4f
	ldr	x6, [x1, #-8]!
	str	x6, [x5, #-8]!
	b	3b
4:	/* invalidate D-cache lines covering both destinations (MMU is off) */
	mrs	x9, ctr_el0
	ubfx	x9, x9, #16, #4
	mov	x10, #4
	lsl	x10, x10, x9
	sub	x11, x10, #1
	ldr	x1, =$KDST
	ldr	x2, =kimg_end
	ldr	x3, =kimg_start
	sub	x2, x2, x3
	add	x2, x1, x2
	bic	x1, x1, x11
5:	dc	ivac, x1
	add	x1, x1, x10
	cmp	x1, x2
	b.lo	5b
	ldr	x1, =$DTBDST
	add	x2, x1, #0x80000
6:	dc	ivac, x1
	add	x1, x1, x10
	cmp	x1, x2
	b.lo	6b
	dsb	sy
	ic	iallu
	dsb	sy
	isb
	ldr	x0, =$DTBDST
	mov	x1, xzr
	mov	x2, xzr
	mov	x3, xzr
	ldr	x4, =$KDST
	br	x4
	.ltorg

	.balign	4096
kimg_start:
	.incbin	"$KERNEL"
	.balign	8
kimg_end:
	.balign	8
dtb_start:
	.incbin	"$TMP/mainline.dtb"
	.balign	8
dtb_end:
_end:
EOF

"$CLANG" --target=aarch64-linux-gnu -nostdlib -nostartfiles -static -fuse-ld=lld \
    -Wl,-Ttext=$LOAD -Wl,--build-id=none -Wl,-e,_head -o "$TMP/shim.elf" "$TMP/shim.S"
"$OBJCOPY" -O binary "$TMP/shim.elf" "$TMP/shim.bin"

ksz=$(stat -c %s "$KERNEL"); shimsz=$(stat -c %s "$TMP/shim.bin")
# The kernel uses image_size (Image header, offset 16, includes BSS), not the file size
kimg=$(od -An -t u8 -j 16 -N 8 "$KERNEL" | tr -d ' ')
[ "$kimg" -ge "$ksz" ] || { echo "bad Image header image_size: $kimg"; exit 1; }
[ $((KDST + kimg)) -le $((LOAD + LK_KERNEL_SIZE)) ] || { echo "kernel does not fit LK's reservation"; exit 1; }
[ $((KDST + kimg)) -le $((RDADDR)) ] || { echo "kernel image_size overlaps the ramdisk"; exit 1; }
[ $((DTBDST)) -ge $((LOAD + shimsz)) ] && [ $((DTBDST)) -ge $((KDST + kimg)) ] || { echo "DTB destination overlaps"; exit 1; }
[ $((LOAD + shimsz)) -le $((RDADDR)) ] || { echo "shim overlaps the ramdisk"; exit 1; }

"$GZIP_TOOL" -c -9 "$TMP/shim.bin" > "$TMP/shim.bin.gz"

"$MKBOOTIMG" --header_version 2 --os_version 12.0.0 --os_patch_level 2023-06 \
    --kernel "$TMP/shim.bin.gz" --ramdisk "$RAMDISK" --dtb "$LK_DTB" \
    --pagesize 0x800 --base 0 --kernel_offset $LOAD --ramdisk_offset $RDADDR \
    --second_offset 0 --tags_offset 0x4bc80000 --dtb_offset 0x4bc80000 --board '' \
    --cmdline 'bootopt=64S3,32N2,64N2 buildvariant=user' --output "$OUT"

echo "atom shim boot.img: $OUT ($(stat -c %s "$OUT") bytes; Image $ksz, DTB $dtbsz, ramdisk $rdsz)"
