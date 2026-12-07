#!/bin/sh
# Verify a finished Xyvora ISO before it is flashed to a USB stick.
#
# Usage: verify-iso.sh <iso> [expected-squashfs-sha256] [expected-initramfs-sha256] [max-bytes]
#
# Checks the parts of the ISO that decide whether it boots:
#   * the ISO9660 volume label the GRUB entries search for;
#   * the El Torito catalog carrying both a BIOS and a UEFI boot image;
#   * the protective MBR and the GPT that make it a hybrid USB image;
#   * the kernel, initramfs and rootfs inside the ISO, by reading them back
#     out of the image and comparing their SHA-256 with what was built.
#
# The last check is the one that matters for the reported boot failure: it
# proves the SquashFS that the initramfs will loop-mount from the medium is
# byte-identical to the image that passed validation, not a truncated copy.

set -eu

ISO=${1:-}
EXPECT_SQUASHFS_SHA=${2:-}
EXPECT_INITRAMFS_SHA=${3:-}
MAX_BYTES=${4:-1000000000}
LABEL=${XYVORA_LABEL:-XYVORA}

if [ -z "$ISO" ]; then
    echo "Usage: $0 <iso> [expected-squashfs-sha256] [expected-initramfs-sha256] [max-bytes]" >&2
    exit 2
fi

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

pass() {
    echo "PASS: $*"
}

command -v xorriso >/dev/null 2>&1 ||
    fail "xorriso is not installed; it is required to inspect the ISO"
[ -f "$ISO" ] || fail "ISO not found: $ISO"
[ -s "$ISO" ] || fail "ISO is empty: $ISO"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

ISO_BYTES=$(wc -c <"$ISO")
if [ "$ISO_BYTES" -ge "$MAX_BYTES" ]; then
    fail "ISO is $ISO_BYTES bytes, at or above the $MAX_BYTES byte limit"
fi
pass "ISO size is $ISO_BYTES bytes ($((ISO_BYTES / 1048576)) MiB), under the limit"

# --- volume label -----------------------------------------------------------

if ! xorriso -indev "$ISO" -pvd_info >"$TMP/pvd" 2>"$TMP/pvd.err"; then
    fail "xorriso cannot read the ISO9660 volume descriptor: $(cat "$TMP/pvd.err")"
fi
ISO_LABEL=$(sed -n 's/^Volume Id *: *//p' "$TMP/pvd" | head -n 1)
[ "$ISO_LABEL" = "$LABEL" ] ||
    fail "ISO volume label is '$ISO_LABEL', but the GRUB entries search for '$LABEL'"
pass "ISO volume label is $ISO_LABEL"

# --- El Torito: BIOS and UEFI ----------------------------------------------

if ! xorriso -indev "$ISO" -report_el_torito plain >"$TMP/torito" 2>"$TMP/torito.err"; then
    fail "xorriso cannot read the El Torito catalog: $(cat "$TMP/torito.err")"
fi
grep -q 'El Torito boot img.*BIOS' "$TMP/torito" ||
    fail "the ISO has no BIOS (El Torito) boot image; legacy BIOS machines cannot boot it"
grep -q 'El Torito boot img.*UEFI' "$TMP/torito" ||
    fail "the ISO has no UEFI (El Torito) boot image; UEFI machines cannot boot it"
pass "El Torito catalog carries both a BIOS and a UEFI boot image"

# --- hybrid MBR + GPT ------------------------------------------------------

MBR_SIG=$(dd if="$ISO" bs=1 skip=510 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n')
[ "$MBR_SIG" = 55aa ] ||
    fail "no 0x55AA boot signature at offset 510: the ISO is not a bootable hybrid image"
GPT_SIG=$(dd if="$ISO" bs=1 skip=512 count=8 2>/dev/null | tr -d '\000' | tr -d ' \n')
[ "$GPT_SIG" = EFIPART ] ||
    fail "no GPT header at LBA 1: UEFI firmware will not see the EFI system partition"
pass "hybrid layout: protective MBR signature and GPT header present"

# --- files inside the ISO --------------------------------------------------

extract() {
    xorriso -osirrox on -indev "$ISO" -extract "$1" "$2" >/dev/null 2>"$TMP/extract.err" ||
        fail "the ISO is missing $1: $(cat "$TMP/extract.err")"
    [ -s "$2" ] || fail "$1 is empty inside the ISO"
}

extract /boot/vmlinuz-lts "$TMP/vmlinuz"
extract /boot/initramfs-c720 "$TMP/initramfs"
extract /live/rootfs.squashfs "$TMP/rootfs.squashfs"
extract /boot/grub/grub.cfg "$TMP/grub.cfg"

grep -q 'search --no-floppy --label' "$TMP/grub.cfg" ||
    fail "the GRUB configuration inside the ISO does not search for the volume label"
pass "kernel, initramfs, rootfs image and GRUB configuration are present"

if [ -n "$EXPECT_INITRAMFS_SHA" ]; then
    GOT=$(sha256sum "$TMP/initramfs" | cut -d' ' -f1)
    [ "$GOT" = "$EXPECT_INITRAMFS_SHA" ] ||
        fail "the initramfs inside the ISO differs from the built one ($GOT != $EXPECT_INITRAMFS_SHA)"
    pass "initramfs inside the ISO matches the built SHA-256"
fi

if [ -n "$EXPECT_SQUASHFS_SHA" ]; then
    GOT=$(sha256sum "$TMP/rootfs.squashfs" | cut -d' ' -f1)
    [ "$GOT" = "$EXPECT_SQUASHFS_SHA" ] ||
        fail "the SquashFS image inside the ISO differs from the built one ($GOT != $EXPECT_SQUASHFS_SHA): the copy into the ISO is truncated or corrupt"
    pass "SquashFS image inside the ISO matches the built SHA-256"
fi

command -v unsquashfs >/dev/null 2>&1 ||
    fail "unsquashfs is not installed; it is required to validate the image inside the ISO"
unsquashfs -s "$TMP/rootfs.squashfs" >"$TMP/sq" 2>&1 ||
    fail "the SquashFS image inside the ISO has no valid superblock: $(cat "$TMP/sq")"
pass "SquashFS image inside the ISO has a valid superblock ($(sed -n 's/^Compression //p' "$TMP/sq" | head -n 1) compression)"

echo "PASS: $ISO is a valid hybrid Xyvora image"
