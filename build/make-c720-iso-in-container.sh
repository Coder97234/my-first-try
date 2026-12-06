#!/bin/sh
set -eu

ROOTFS=/workspace/output/rootfs
ISO_ROOT=/workspace/output/iso-root
ISO_FILE=/workspace/output/c720-os.iso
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

/workspace/build/configure-live-rootfs.sh "$ROOTFS"
/workspace/build/validate-c720-rootfs.sh "$ROOTFS"

rm -rf "$ISO_ROOT"
mkdir -p "$ISO_ROOT/boot/grub" "$ISO_ROOT/live"
cp "$ROOTFS/boot/vmlinuz-lts" "$ISO_ROOT/boot/vmlinuz-lts"

mkinitfs -b "$ROOTFS" \
    -F "base ata cdrom scsi usb squashfs" \
    -i /workspace/build/live-init \
    -o "$ISO_ROOT/boot/initramfs-c720" \
    "$KERNEL_VERSION"

mksquashfs "$ROOTFS" "$ISO_ROOT/live/rootfs.squashfs" \
    -comp xz -b 1M -noappend

cat > "$ISO_ROOT/boot/grub/grub.cfg" <<'EOF'
set default=0
set timeout=5

menuentry "C720 OS (live desktop)" {
    search --no-floppy --label C720_OS --set=root
    linux /boot/vmlinuz-lts console=tty0 console=ttyS0,115200n8 quiet loglevel=4
    initrd /boot/initramfs-c720
}

menuentry "C720 OS (safe graphics)" {
    search --no-floppy --label C720_OS --set=root
    linux /boot/vmlinuz-lts nomodeset console=tty0 console=ttyS0,115200n8 quiet loglevel=4
    initrd /boot/initramfs-c720
}
EOF

rm -f "$ISO_FILE"
grub-mkrescue -o "$ISO_FILE" -V C720_OS "$ISO_ROOT"

ISO_BYTES=$(wc -c < "$ISO_FILE")
ISO_MIB=$((ISO_BYTES / 1048576))
printf 'Created %s (%s bytes, %s MiB)\n' "$ISO_FILE" "$ISO_BYTES" "$ISO_MIB"

if [ "$ISO_BYTES" -ge 1000000000 ]; then
    echo "ERROR: ISO exceeds the strict 1,000 MB limit" >&2
    exit 2
fi
