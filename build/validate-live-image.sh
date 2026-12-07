#!/bin/sh
# Validate the staged live-boot artifacts before the ISO is mastered.
#
# Usage: validate-live-image.sh <rootfs.squashfs> <initramfs> <rootfs-dir> [build-start-epoch]
#
# Every check here covers a failure this project has actually shipped:
#
#   * a SquashFS image that mounts with EINVAL because it was truncated,
#     corrupt, or compressed with something the kernel cannot decompress;
#   * an xattr index inside the image while the kernel has
#     CONFIG_SQUASHFS_XATTR unset (mount fails with EINVAL);
#   * a live initramfs without loop/overlay/squashfs or the USB/storage
#     modules the live boot needs;
#   * an initramfs whose /init is still the stock mkinitfs script, so
#     build/live-init never runs and the boot stops at "root not found".
#
# The kernel is not assumed: the compression, the xattr table and every
# required module are checked against the config of the kernel that ships in
# the rootfs. Set XYVORA_SKIP_KERNEL_CONFIG=1 only for a kernel package that
# does not install /boot/config-*.

set -eu

SQUASHFS=${1:-}
INITRAMFS=${2:-}
ROOTFS=${3:-}
BUILD_START=${4:-0}

if [ -z "$SQUASHFS" ] || [ -z "$INITRAMFS" ] || [ -z "$ROOTFS" ]; then
    echo "Usage: $0 <rootfs.squashfs> <initramfs> <rootfs-dir> [build-start-epoch]" >&2
    exit 2
fi

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

pass() {
    echo "PASS: $*"
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# --- 1. the image file itself ------------------------------------------------

[ -f "$SQUASHFS" ] || fail "the live image is missing: $SQUASHFS"
[ -s "$SQUASHFS" ] || fail "the live image is empty: $SQUASHFS"

SQ_BYTES=$(wc -c <"$SQUASHFS")
SQ_MTIME=$(stat -c %Y "$SQUASHFS" 2>/dev/null || echo 0)
SQ_MAGIC=$(dd if="$SQUASHFS" bs=4 count=1 2>/dev/null | od -An -tx1 | tr -d ' \n')

if [ "$SQ_MAGIC" != 68737173 ]; then
    fail "the live image does not start with the SquashFS magic 68737173 ('hsqs'): $SQ_MAGIC"
fi
pass "live image magic is SquashFS (hsqs)"

if [ "$SQ_MTIME" -lt "$BUILD_START" ]; then
    fail "the live image is stale: mtime $SQ_MTIME is older than this build ($BUILD_START); mksquashfs must write a fresh file with -noappend"
fi
pass "live image was written by this build (mtime $SQ_MTIME >= $BUILD_START)"

# --- 2. superblock and contents ---------------------------------------------

SQ_INFO=$(unsquashfs -s "$SQUASHFS" 2>&1) ||
    fail "unsquashfs cannot read the superblock of $SQUASHFS: $SQ_INFO"
case "$SQ_INFO" in
    *"Found a valid SQUASHFS"*) ;;
    *) fail "unsquashfs did not report a valid SquashFS superblock: $SQ_INFO" ;;
esac

SQ_COMP=$(printf '%s\n' "$SQ_INFO" | sed -n 's/^Compression //p' | head -n 1)
SQ_BLOCK=$(printf '%s\n' "$SQ_INFO" | sed -n 's/^Block size //p' | head -n 1)
SQ_SIZE=$(printf '%s\n' "$SQ_INFO" | sed -n 's/^Filesystem size \([0-9]*\) bytes.*/\1/p' | head -n 1)
SQ_INODES=$(printf '%s\n' "$SQ_INFO" | sed -n 's/^Number of inodes //p' | head -n 1)
SQ_XATTRS=$(printf '%s\n' "$SQ_INFO" | sed -n 's/^Xattrs //p' | head -n 1)

[ -n "$SQ_COMP" ] || fail "could not read the compression from the SquashFS superblock"
[ -n "$SQ_SIZE" ] || fail "could not read the filesystem size from the SquashFS superblock"

if [ "$SQ_SIZE" -lt 16777216 ]; then
    fail "the live image holds only $SQ_SIZE bytes of filesystem; the rootfs was not squashed"
fi
if [ "${SQ_INODES:-0}" -lt 100 ]; then
    fail "the live image holds only ${SQ_INODES:-0} inodes; the rootfs was not squashed"
fi
pass "live image: $SQ_SIZE bytes uncompressed, ${SQ_INODES:-?} inodes, compression $SQ_COMP, block size ${SQ_BLOCK:-?}"

# A full metadata walk reads every inode and directory table, so a truncated
# image (the classic "Invalid argument" mount failure) fails here instead of on
# the target machine.
if ! unsquashfs -ll "$SQUASHFS" >/dev/null 2>"$TMP/unsquashfs.err"; then
    fail "unsquashfs cannot list the image, it is truncated or corrupt: $(cat "$TMP/unsquashfs.err")"
fi
pass "SquashFS metadata is readable end to end"

# --- 3. the shipped kernel must understand the image ------------------------

KERNEL_VERSION=''
for module_dir in "$ROOTFS"/lib/modules/*; do
    [ -d "$module_dir" ] && KERNEL_VERSION=${module_dir##*/}
done
[ -n "$KERNEL_VERSION" ] || fail "no kernel modules found in $ROOTFS/lib/modules"

CONFIG_FILE=''
for candidate in "$ROOTFS/boot/config-$KERNEL_VERSION" "$ROOTFS"/boot/config-*; do
    if [ -f "$candidate" ]; then
        CONFIG_FILE=$candidate
        break
    fi
done

config_value() {
    [ -n "$CONFIG_FILE" ] || return 0
    sed -n "s/^$1=//p" "$CONFIG_FILE" | head -n 1
}

require_symbol() {
    symbol=$1
    why=$2
    value=$(config_value "$symbol")
    case "$value" in
        y|m) return 0 ;;
        '') fail "$symbol is not set in $(basename "${CONFIG_FILE:-kernel config}"): $why" ;;
        *) fail "$symbol=$value in $(basename "${CONFIG_FILE:-kernel config}"): $why" ;;
    esac
}

if [ "${XYVORA_SKIP_KERNEL_CONFIG:-0}" = 1 ]; then
    echo "WARN: kernel config checks skipped (XYVORA_SKIP_KERNEL_CONFIG=1)"
elif [ -z "$CONFIG_FILE" ]; then
    fail "the rootfs kernel config is missing ($ROOTFS/boot/config-$KERNEL_VERSION); install the kernel package that ships it or set XYVORA_SKIP_KERNEL_CONFIG=1"
else
    pass "kernel config: $(basename "$CONFIG_FILE") for $KERNEL_VERSION"

    require_symbol CONFIG_SQUASHFS "the live root is a SquashFS image"
    case "$SQ_COMP" in
        xz) require_symbol CONFIG_SQUASHFS_XZ "the live image is compressed with xz" ;;
        gzip) require_symbol CONFIG_SQUASHFS_ZLIB "the live image is compressed with gzip" ;;
        zstd) require_symbol CONFIG_SQUASHFS_ZSTD "the live image is compressed with zstd" ;;
        lzo) require_symbol CONFIG_SQUASHFS_LZO "the live image is compressed with lzo" ;;
        lz4) require_symbol CONFIG_SQUASHFS_LZ4 "the live image is compressed with lz4" ;;
        *) fail "unknown SquashFS compression '$SQ_COMP'" ;;
    esac
    if [ "$SQ_XATTRS" = "are stored" ]; then
        require_symbol CONFIG_SQUASHFS_XATTR "the live image stores an xattr index; rebuild with -no-xattrs or enable xattr support"
    fi

    for entry in \
        CONFIG_BLK_DEV_LOOP:loop \
        CONFIG_OVERLAY_FS:overlayfs \
        CONFIG_ISO9660_FS:iso9660 \
        CONFIG_BLK_DEV_SR:cdrom \
        CONFIG_BLK_DEV_SD:scsi-disk \
        CONFIG_SCSI:scsi \
        CONFIG_USB_STORAGE:usb-storage \
        CONFIG_USB_XHCI_HCD:usb3 \
        CONFIG_USB_XHCI_PCI:usb3-pci \
        CONFIG_USB_EHCI_HCD:usb2 \
        CONFIG_USB_EHCI_PCI:usb2-pci \
        CONFIG_SATA_AHCI:sata \
        CONFIG_MMC_BLOCK:emmc \
        CONFIG_MMC_SDHCI:sdhci \
        CONFIG_MMC_SDHCI_PCI:sdhci-pci \
        CONFIG_BLK_DEV_NVME:nvme \
        CONFIG_DEVTMPFS:devtmpfs \
        CONFIG_TMPFS:overlay-upper; do
        require_symbol "${entry%%:*}" "live boot needs ${entry#*:}"
    done
    pass "kernel config supports SquashFS ($SQ_COMP), loop, overlayfs, ISO9660 and USB/SATA/eMMC/NVMe storage"
fi

# --- 4. the initramfs must carry the modules and the live init -------------

[ -f "$INITRAMFS" ] || fail "the live initramfs is missing: $INITRAMFS"
[ -s "$INITRAMFS" ] || fail "the live initramfs is empty: $INITRAMFS"

if ! gzip -dc "$INITRAMFS" >"$TMP/initramfs.cpio" 2>"$TMP/gzip.err"; then
    fail "the live initramfs is not a readable gzip cpio archive: $(cat "$TMP/gzip.err")"
fi
if ! cpio -t <"$TMP/initramfs.cpio" >"$TMP/initramfs.list" 2>"$TMP/cpio.err"; then
    fail "the live initramfs is not a readable cpio archive: $(cat "$TMP/cpio.err")"
fi

mkdir -p "$TMP/init"
if ! (cd "$TMP/init" && cpio -idm init <"$TMP/initramfs.cpio" >/dev/null 2>&1); then
    fail "the live initramfs has no /init"
fi
[ -f "$TMP/init/init" ] || fail "the live initramfs has no /init"
if ! head -n 40 "$TMP/init/init" | grep -q 'Xyvora live-boot init'; then
    fail "the initramfs /init is not build/live-init: mkinitfs must be run with -i build/live-init"
fi
pass "initramfs /init is build/live-init"

grep -qE '(^|/)busybox$' "$TMP/initramfs.list" ||
    fail "the live initramfs has no busybox"
grep -qE '(^|/)modprobe$' "$TMP/initramfs.list" ||
    fail "the live initramfs has no modprobe"

MODULES=$(sed -e 's|.*/||' "$TMP/initramfs.list" |
    sed -e 's|\.gz$||' -e 's|\.xz$||' -e 's|\.zst$||' |
    grep -x '[^ ]*\.ko' | sort -u)

modules_present=0
modules_builtin=0
require_module() {
    name=$1
    symbol=$2
    if printf '%s\n' "$MODULES" | grep -qx "$name.ko"; then
        modules_present=$((modules_present + 1))
        return 0
    fi
    if [ "$(config_value "$symbol")" = y ]; then
        modules_builtin=$((modules_builtin + 1))
        return 0
    fi
    fail "the live initramfs has no $name.ko and $symbol is not built in: add the mkinitfs feature that ships it to -F"
}

for entry in \
    squashfs:CONFIG_SQUASHFS \
    loop:CONFIG_BLK_DEV_LOOP \
    overlay:CONFIG_OVERLAY_FS \
    isofs:CONFIG_ISO9660_FS \
    cdrom:CONFIG_CDROM \
    sr_mod:CONFIG_BLK_DEV_SR \
    sd_mod:CONFIG_BLK_DEV_SD \
    usb-storage:CONFIG_USB_STORAGE \
    xhci-hcd:CONFIG_USB_XHCI_HCD \
    xhci-pci:CONFIG_USB_XHCI_PCI \
    ehci-hcd:CONFIG_USB_EHCI_HCD \
    ehci-pci:CONFIG_USB_EHCI_PCI \
    ahci:CONFIG_SATA_AHCI \
    mmc_block:CONFIG_MMC_BLOCK \
    sdhci:CONFIG_MMC_SDHCI \
    sdhci-pci:CONFIG_MMC_SDHCI_PCI \
    nvme:CONFIG_BLK_DEV_NVME; do
    require_module "${entry%%:*}" "${entry#*:}"
done

pass "initramfs ships the live-boot modules ($modules_present as modules, $modules_builtin built into the kernel)"

echo "PASS: live boot artifacts are consistent ($SQ_BYTES byte image, compression $SQ_COMP)"
