#!/bin/sh
# Build the Xyvora live SquashFS, initramfs and hybrid BIOS/UEFI ISO.
#
# Runs inside the build container started by make-c720-iso.sh. Every stage is
# verified before the next one starts, and the finished ISO is read back to
# prove the SquashFS inside it is byte-identical to the one that was validated:
#
#   mksquashfs -> validate-live-image.sh -> sha256 -> copy into ISO staging
#              -> sha256 again -> grub-mkrescue -> verify-iso.sh (reads the
#              image back out of the ISO and compares the checksums)
#
# Environment overrides:
#   XYVORA_SQUASHFS_COMP=zstd     compressor (default xz)
#   XYVORA_SQUASHFS_NOXATTRS=1    force -no-xattrs (drops file capabilities)
#   XYVORA_SKIP_KERNEL_CONFIG=1   skip the kernel config checks

set -eu

SRC_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SRC_DIR/.." && pwd)

ARCH=${1:-x86_64}
case "$ARCH" in
    x86_64)
        ROOTFS=$REPO_ROOT/output/rootfs
        ISO_ROOT=$REPO_ROOT/output/iso-root
        IMAGE_NAME=c720-os
        ;;
    x86)
        ROOTFS=$REPO_ROOT/output/rootfs-x86
        ISO_ROOT=$REPO_ROOT/output/iso-root-x86
        IMAGE_NAME=xyvora-x86
        ;;
    *)
        echo "ERROR: unsupported architecture: $ARCH (expected x86 or x86_64)" >&2
        exit 2
        ;;
esac

OUTPUT_DIR=$REPO_ROOT/output
ISO_FILE=$OUTPUT_DIR/$IMAGE_NAME.iso
IMG_FILE=$OUTPUT_DIR/$IMAGE_NAME.img
SQUASHFS_FILE=$OUTPUT_DIR/$IMAGE_NAME.squashfs
INITRAMFS_FILE=$OUTPUT_DIR/$IMAGE_NAME.initramfs
MAX_ISO_BYTES=1000000000

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

for tool in mkinitfs mksquashfs unsquashfs xorriso grub-mkrescue sha256sum; do
    command -v "$tool" >/dev/null 2>&1 ||
        fail "$tool is missing; build with ./build/make-c720-iso.sh or install build/packages-build.txt"
done

mkdir -p "$OUTPUT_DIR"
BUILD_START=$(date +%s)

# --- preflight: the rootfs must be a complete, single-kernel tree ----------

[ -s "$ROOTFS/boot/vmlinuz-lts" ] || fail "the rootfs kernel is missing: $ROOTFS/boot/vmlinuz-lts"

KERNEL_VERSION=''
for module_dir in "$ROOTFS"/lib/modules/*; do
    [ -d "$module_dir" ] || continue
    [ -z "$KERNEL_VERSION" ] ||
        fail "more than one kernel module tree in $ROOTFS/lib/modules; rebuild the rootfs"
    KERNEL_VERSION=${module_dir##*/}
done
[ -n "$KERNEL_VERSION" ] || fail "no kernel modules found in the rootfs"

KERNEL_CONFIG=''
for candidate in "$ROOTFS/boot/config-$KERNEL_VERSION" "$ROOTFS"/boot/config-*; do
    if [ -f "$candidate" ]; then
        KERNEL_CONFIG=$candidate
        break
    fi
done

kernel_symbol() {
    [ -n "$KERNEL_CONFIG" ] || return 0
    sed -n "s/^$1=//p" "$KERNEL_CONFIG" | head -n 1
}

SQUASHFS_COMP=${XYVORA_SQUASHFS_COMP:-xz}
NO_XATTRS=''
if [ "${XYVORA_SQUASHFS_NOXATTRS:-0}" = 1 ]; then
    NO_XATTRS=-no-xattrs
    echo "NOTE: xattrs disabled on request (file capabilities in the live root will be dropped)"
elif [ -n "$KERNEL_CONFIG" ] && [ "$(kernel_symbol CONFIG_SQUASHFS_XATTR)" != y ]; then
    # An xattr index in the image makes mount(2) fail with EINVAL on a kernel
    # built without CONFIG_SQUASHFS_XATTR, so only store xattrs when the kernel
    # that ships in this image can read them back.
    NO_XATTRS=-no-xattrs
    echo "NOTE: $(basename "$KERNEL_CONFIG") has no CONFIG_SQUASHFS_XATTR; omitting xattrs from the live root"
fi

"$SRC_DIR/configure-live-rootfs.sh" "$ROOTFS" "$ARCH"
"$SRC_DIR/validate-c720-rootfs.sh" "$ROOTFS" "$ARCH"

# --- ISO staging tree ------------------------------------------------------

rm -rf "$ISO_ROOT"
mkdir -p "$ISO_ROOT/boot/grub" "$ISO_ROOT/live"
cp "$ROOTFS/boot/vmlinuz-lts" "$ISO_ROOT/boot/vmlinuz-lts"

# The live initramfs must carry the live boot script as /init (mkinitfs -i) and
# the modules build/mkinitfs-features/live.modules pins on top of the standard
# features. validate-live-image.sh proves both landed in the archive.
rm -f "$INITRAMFS_FILE"
mkinitfs -b "$ROOTFS" \
    -P "$SRC_DIR/mkinitfs-features" \
    -F "base ata cdrom scsi usb squashfs virtio nvme mmc live" \
    -i "$SRC_DIR/live-init" \
    -o "$INITRAMFS_FILE" \
    "$KERNEL_VERSION"
[ -s "$INITRAMFS_FILE" ] || fail "mkinitfs did not create a non-empty live initramfs"
cp "$INITRAMFS_FILE" "$ISO_ROOT/boot/initramfs-c720"

# --- live SquashFS ---------------------------------------------------------

# Build into output/ first, validate it there, then copy it into the ISO
# staging tree and compare checksums. -noappend plus removing the old file
# guarantees the image cannot be a stale append of a previous build.
rm -f "$SQUASHFS_FILE"
echo "Building SquashFS ($SQUASHFS_COMP compression, block size 1M${NO_XATTRS:+, no xattrs})"
if ! mksquashfs "$ROOTFS" "$SQUASHFS_FILE" \
    -comp "$SQUASHFS_COMP" -b 1M -noappend $NO_XATTRS \
    >"$OUTPUT_DIR/mksquashfs.log" 2>&1; then
    tail -n 30 "$OUTPUT_DIR/mksquashfs.log" >&2
    fail "mksquashfs failed; see $OUTPUT_DIR/mksquashfs.log"
fi
grep -E '^(Filesystem size|Compression|Number of inodes)' "$OUTPUT_DIR/mksquashfs.log" || true

"$SRC_DIR/validate-live-image.sh" "$SQUASHFS_FILE" "$INITRAMFS_FILE" "$ROOTFS" "$BUILD_START"

SQUASHFS_SHA=$(sha256sum "$SQUASHFS_FILE" | cut -d' ' -f1)
INITRAMFS_SHA=$(sha256sum "$INITRAMFS_FILE" | cut -d' ' -f1)
printf 'SquashFS sha256: %s\n' "$SQUASHFS_SHA"
printf 'Initramfs sha256: %s\n' "$INITRAMFS_SHA"

cp "$SQUASHFS_FILE" "$ISO_ROOT/live/rootfs.squashfs"
STAGED_SHA=$(sha256sum "$ISO_ROOT/live/rootfs.squashfs" | cut -d' ' -f1)
[ "$STAGED_SHA" = "$SQUASHFS_SHA" ] ||
    fail "the SquashFS changed while copying into the ISO staging tree ($STAGED_SHA != $SQUASHFS_SHA)"

# --- GRUB ---------------------------------------------------------------

cat > "$ISO_ROOT/boot/grub/grub.cfg" <<'EOF'
set default=0
set timeout=4
terminal_output console
set gfxpayload=text

menuentry "Xyvora (live desktop)" {
    search --no-floppy --label XYVORA --set=xyvora_root
    if [ -z "$xyvora_root" ]; then
        search --no-floppy --file --set=xyvora_root /boot/vmlinuz-lts
    fi
    if [ -n "$xyvora_root" ]; then
        set root=$xyvora_root
    fi
    linux /boot/vmlinuz-lts console=tty0 mem_sleep_default=deep i915.modeset=1
    initrd /boot/initramfs-c720
}

menuentry "Xyvora (safe graphics)" {
    search --no-floppy --label XYVORA --set=xyvora_root
    if [ -z "$xyvora_root" ]; then
        search --no-floppy --file --set=xyvora_root /boot/vmlinuz-lts
    fi
    if [ -n "$xyvora_root" ]; then
        set root=$xyvora_root
    fi
    linux /boot/vmlinuz-lts nomodeset console=tty0 mem_sleep_default=deep
    initrd /boot/initramfs-c720
}

menuentry "Xyvora (startup debug)" {
    search --no-floppy --label XYVORA --set=xyvora_root
    if [ -z "$xyvora_root" ]; then
        search --no-floppy --file --set=xyvora_root /boot/vmlinuz-lts
    fi
    if [ -n "$xyvora_root" ]; then
        set root=$xyvora_root
    fi
    linux /boot/vmlinuz-lts xyvora.debug=1 console=tty0 mem_sleep_default=deep i915.modeset=1
    initrd /boot/initramfs-c720
}
EOF

if ! grep -q 'label XYVORA' "$ISO_ROOT/boot/grub/grub.cfg" ||
    ! grep -q '^terminal_output console$' "$ISO_ROOT/boot/grub/grub.cfg" ||
    ! grep -q '^set gfxpayload=text$' "$ISO_ROOT/boot/grub/grub.cfg" ||
    ! grep -q 'console=tty0' "$ISO_ROOT/boot/grub/grub.cfg" ||
    ! grep -q 'xyvora.debug=1' "$ISO_ROOT/boot/grub/grub.cfg" ||
    ! grep -q 'mem_sleep_default=deep' "$ISO_ROOT/boot/grub/grub.cfg" ||
    grep -q 'console=ttyS0' "$ISO_ROOT/boot/grub/grub.cfg"; then
    fail "GRUB is not configured for the Xyvora display console"
fi

# --- ISO and hybrid image -------------------------------------------------

rm -f "$ISO_FILE"
if ! grub-mkrescue -o "$ISO_FILE" -V XYVORA "$ISO_ROOT" \
    >"$OUTPUT_DIR/grub-mkrescue.log" 2>&1; then
    tail -n 30 "$OUTPUT_DIR/grub-mkrescue.log" >&2
    fail "grub-mkrescue failed; see $OUTPUT_DIR/grub-mkrescue.log"
fi

"$SRC_DIR/verify-iso.sh" "$ISO_FILE" "$SQUASHFS_SHA" "$INITRAMFS_SHA" "$MAX_ISO_BYTES"

ISO_SHA=$(sha256sum "$ISO_FILE" | cut -d' ' -f1)
cp "$ISO_FILE" "$IMG_FILE"
IMG_SHA=$(sha256sum "$IMG_FILE" | cut -d' ' -f1)
[ "$IMG_SHA" = "$ISO_SHA" ] ||
    fail "the raw image copy differs from the ISO ($IMG_SHA != $ISO_SHA)"

printf '%s  %s\n' "$ISO_SHA" "$IMAGE_NAME.iso" >"$ISO_FILE.sha256"
printf '%s  %s\n' "$SQUASHFS_SHA" "$IMAGE_NAME.squashfs" >"$SQUASHFS_FILE.sha256"

ISO_BYTES=$(wc -c <"$ISO_FILE")
printf 'Created %s (%s bytes, %s MiB)\n' "$ISO_FILE" "$ISO_BYTES" "$((ISO_BYTES / 1048576))"
printf 'Created raw hybrid disk image %s\n' "$IMG_FILE"
printf 'SHA-256: %s (see %s)\n' "$ISO_SHA" "$ISO_FILE.sha256"
printf 'Verify before flashing: %s %s\n' "$SRC_DIR/verify-iso.sh" "$ISO_FILE"
