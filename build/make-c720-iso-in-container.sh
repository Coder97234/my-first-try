#!/bin/sh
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
ISO_FILE="$REPO_ROOT/output/$IMAGE_NAME.iso"
IMG_FILE="$REPO_ROOT/output/$IMAGE_NAME.img"
KERNEL_VERSION=
for module_dir in "$ROOTFS"/lib/modules/*; do
    [ -d "$module_dir" ] && KERNEL_VERSION=${module_dir##*/}
done

if [ ! -s "$ROOTFS/boot/vmlinuz-lts" ]; then
    echo "ERROR: the rootfs kernel is missing" >&2
    exit 1
fi
if [ -z "$KERNEL_VERSION" ]; then
    echo "ERROR: no kernel modules found in the rootfs" >&2
    exit 1
fi

"$SRC_DIR/configure-live-rootfs.sh" "$ROOTFS" "$ARCH"
"$SRC_DIR/validate-c720-rootfs.sh" "$ROOTFS" "$ARCH"

rm -rf "$ISO_ROOT"
mkdir -p "$ISO_ROOT/boot/grub" "$ISO_ROOT/live"
cp "$ROOTFS/boot/vmlinuz-lts" "$ISO_ROOT/boot/vmlinuz-lts"

mkinitfs -b "$ROOTFS" \
    -F "base ata cdrom scsi usb squashfs virtio nvme mmc" \
    -i "$SRC_DIR/live-init" \
    -o "$ISO_ROOT/boot/initramfs-c720" \
    "$KERNEL_VERSION"

if [ ! -s "$ISO_ROOT/boot/initramfs-c720" ]; then
    echo "ERROR: mkinitfs did not create a non-empty live initramfs" >&2
    exit 1
fi

mksquashfs "$ROOTFS" "$ISO_ROOT/live/rootfs.squashfs" \
    -comp xz -b 1M -noappend -no-xattrs
if [ ! -s "$ISO_ROOT/live/rootfs.squashfs" ]; then
    echo "ERROR: mksquashfs did not create the live root filesystem" >&2
    exit 1
fi

cat > "$ISO_ROOT/boot/grub/grub.cfg" <<'EOF'
set default=0
set timeout=4
terminal_output console
set gfxpayload=text

menuentry "Xyvora (live desktop)" {
    search --no-floppy --label XYVORA --set=root
    linux /boot/vmlinuz-lts console=tty0 mem_sleep_default=deep i915.modeset=1
    initrd /boot/initramfs-c720
}

menuentry "Xyvora (safe graphics)" {
    search --no-floppy --label XYVORA --set=root
    linux /boot/vmlinuz-lts nomodeset console=tty0 mem_sleep_default=deep
    initrd /boot/initramfs-c720
}

menuentry "Xyvora (startup debug)" {
    search --no-floppy --label XYVORA --set=root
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
    echo "ERROR: GRUB is not configured for the Xyvora display console" >&2
    exit 1
fi

rm -f "$ISO_FILE"
grub-mkrescue -o "$ISO_FILE" -V XYVORA "$ISO_ROOT"

ISO_BYTES=$(wc -c < "$ISO_FILE")
ISO_MIB=$((ISO_BYTES / 1048576))
printf 'Created %s (%s bytes, %s MiB)\n' "$ISO_FILE" "$ISO_BYTES" "$ISO_MIB"

cp "$ISO_FILE" "$IMG_FILE"
printf 'Created raw hybrid disk image %s (%s bytes)\n' "$IMG_FILE" "$ISO_BYTES"

if [ "$ISO_BYTES" -ge 1000000000 ]; then
    echo "ERROR: ISO exceeds the strict 1,000 MB limit" >&2
    exit 2
fi
