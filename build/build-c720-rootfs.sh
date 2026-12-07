#!/bin/sh
set -eu

SRC_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SRC_DIR/.." && pwd)

ROOTFS=${1:-output/rootfs}
ARCH=${2:-x86_64}

case "$ARCH" in
    x86|x86_64) ;;
    *)
        echo "ERROR: unsupported architecture: $ARCH (expected x86 or x86_64)" >&2
        exit 2
        ;;
esac

rm -rf "$ROOTFS"
mkdir -p "$ROOTFS/etc/apk"

mkdir -p "$ROOTFS/dev"
if [ ! -e "$ROOTFS/dev/null" ]; then
    mknod -m 666 "$ROOTFS/dev/null" c 1 3
fi
mkdir -p "$ROOTFS/proc"
mountpoint -q "$ROOTFS/dev" 2>/dev/null || mount --bind /dev "$ROOTFS/dev"
mountpoint -q "$ROOTFS/proc" 2>/dev/null || mount --bind /proc "$ROOTFS/proc"

mkdir -p "$ROOTFS/etc/apk/keys"
cp -a /etc/apk/keys/. "$ROOTFS/etc/apk/keys/"

cat > "$ROOTFS/etc/apk/repositories" <<'EOF'
https://dl-cdn.alpinelinux.org/alpine/v3.25/main
https://dl-cdn.alpinelinux.org/alpine/v3.25/community
EOF

set --
while IFS= read -r package; do
    case "$package" in
        ''|'#'*) continue ;;
    esac
    set -- "$@" "$package"
done < "$SRC_DIR/packages-rootfs.txt"
# Allow non-fatal trigger errors (e.g. grub-probe failing when /dev is not
# fully populated inside the chroot). The kernel-modules check below catches
# real package-installation failures.
apk add --root "$ROOTFS" --initdb --no-cache --arch "$ARCH" "$@" || true

KERNEL_VERSION=
for module_dir in "$ROOTFS"/lib/modules/*; do
    [ -d "$module_dir" ] && KERNEL_VERSION=${module_dir##*/}
done
[ -n "$KERNEL_VERSION" ] || {
    echo "ERROR: no kernel modules found after package installation" >&2
    exit 1
}
mkinitfs -b "$ROOTFS" -F "base ata cdrom ext4 mmc nvme scsi usb" \
    -o "$ROOTFS/boot/initramfs-lts" "$KERNEL_VERSION"
[ -s "$ROOTFS/boot/initramfs-lts" ] || {
    echo "ERROR: could not create the installed-system initramfs" >&2
    exit 1
}

mkdir -p \
    "$ROOTFS/etc/xdg/openbox" \
    "$ROOTFS/etc/X11/xorg.conf.d" \
    "$ROOTFS/etc/acpi/events" \
    "$ROOTFS/etc/flatpak" \
    "$ROOTFS/etc/flatpak/remotes.d" \
    "$ROOTFS/etc/modprobe.d" \
    "$ROOTFS/etc/skel/.config/pcmanfm" \
    "$ROOTFS/usr/share/applications" \
    "$ROOTFS/usr/share/backgrounds/xyvora" \
    "$ROOTFS/etc/local.d" \
    "$ROOTFS/etc/NetworkManager/conf.d" \
    "$ROOTFS/usr/local/bin" \
    "$ROOTFS/usr/local/sbin"

cat > "$ROOTFS/etc/NetworkManager/conf.d/10-xyvora-iwd.conf" <<'EOF'
[device]
wifi.backend=iwd
EOF
printf '%s\n' 'xyvora' > "$ROOTFS/etc/hostname"
cat > "$ROOTFS/etc/modules" <<'EOF'
chromeos_laptop
i2c_designware_platform
cyapatp
ath9k
ath3k
btusb
i915
snd_hda_intel
snd_hda_codec_alc269
EOF

cp "$REPO_ROOT/desktop/autostart" "$ROOTFS/etc/xdg/openbox/autostart"
cp "$REPO_ROOT/desktop/rc.xml" "$ROOTFS/etc/xdg/openbox/rc.xml"
cp "$REPO_ROOT/desktop/menu.xml" "$ROOTFS/etc/xdg/openbox/menu.xml"
cp "$REPO_ROOT/desktop/applications/c720-app-store.desktop" \
    "$ROOTFS/usr/share/applications/c720-app-store.desktop"
cp "$REPO_ROOT/desktop/applications/c720-optimizer.desktop" \
    "$ROOTFS/usr/share/applications/c720-optimizer.desktop"
cp "$REPO_ROOT/desktop/applications/xyvora-installer.desktop" \
    "$ROOTFS/usr/share/applications/xyvora-installer.desktop"
cp "$REPO_ROOT/drivers/load-c720-drivers.sh" \
    "$ROOTFS/etc/local.d/c720-drivers.start"
cp "$REPO_ROOT/ui/power/c720-acpi-wakeup" \
    "$ROOTFS/etc/local.d/c720-acpi.start"
cp "$REPO_ROOT/ui/picom.conf" "$ROOTFS/etc/xdg/picom.conf"
cp "$REPO_ROOT/ui/keyboard/c720-keyboard-map" \
    "$ROOTFS/usr/local/bin/c720-keyboard-map"
cp "$REPO_ROOT/ui/xorg/40-cyapa-touchpad.conf" \
    "$ROOTFS/etc/X11/xorg.conf.d/40-cyapa-touchpad.conf"
cp "$REPO_ROOT/ui/modprobe/c720-ath9k.conf" \
    "$ROOTFS/etc/modprobe.d/c720-ath9k.conf"
cp "$REPO_ROOT/ui/modprobe/c720-alsa.conf" \
    "$ROOTFS/etc/modprobe.d/c720-alsa.conf"
cp "$REPO_ROOT/ui/power/lid" "$ROOTFS/etc/acpi/events/lid"
cp "$REPO_ROOT/ui/power/lid-handler" "$ROOTFS/etc/acpi/lid-handler"
cp "$REPO_ROOT/ui/power/c720-suspend" \
    "$ROOTFS/usr/local/sbin/c720-suspend"
cp "$REPO_ROOT/ui/shell/c720-desktop-shell" "$ROOTFS/usr/local/bin/c720-desktop-shell"
cp "$REPO_ROOT/ui/settings/c720-settings" "$ROOTFS/usr/local/bin/c720-settings"
cp "$REPO_ROOT/ui/optimizer/c720-optimizer" "$ROOTFS/usr/local/bin/c720-optimizer"
cp "$REPO_ROOT/ui/optimizer/c720-optimizer-admin" \
    "$ROOTFS/usr/local/sbin/c720-optimizer-admin"
cp "$REPO_ROOT/ui/store/c720-app-store" "$ROOTFS/usr/local/bin/c720-app-store"
cp "$REPO_ROOT/ui/store/c720-app-store.desktop" \
    "$ROOTFS/usr/share/applications/c720-app-store.desktop"
cp "$REPO_ROOT/ui/wallpaper/c720-wallpaper" \
    "$ROOTFS/usr/local/bin/c720-wallpaper"
cp "$REPO_ROOT/ui/wallpaper/c720-wallpaper.desktop" \
    "$ROOTFS/usr/share/applications/c720-wallpaper.desktop"
cp "$REPO_ROOT/ui/settings/c720-settings.desktop" \
    "$ROOTFS/usr/share/applications/c720-settings.desktop"
cp "$REPO_ROOT/ui/power/c720-power-action" \
    "$ROOTFS/usr/local/sbin/c720-power-action"
cp "$REPO_ROOT/build/xyvora-installer" \
    "$ROOTFS/usr/local/sbin/xyvora-installer"
cp "$REPO_ROOT/build/wallpapers/LICENSE.txt" \
    "$ROOTFS/usr/share/backgrounds/xyvora/LICENSE.txt"
python3 "$SRC_DIR/wallpapers/generate.py" \
    "$ROOTFS/usr/share/backgrounds/xyvora"

chmod 0755 "$ROOTFS/etc/xdg/openbox/autostart"
chmod 0755 "$ROOTFS/etc/local.d/c720-drivers.start"
chmod 0755 "$ROOTFS/etc/local.d/c720-acpi.start"
chmod 0755 "$ROOTFS/etc/acpi/lid-handler"
chmod 0755 "$ROOTFS/usr/local/bin/c720-app-store"
chmod 0755 "$ROOTFS/usr/local/bin/c720-wallpaper"
chmod 0755 "$ROOTFS/usr/local/bin/c720-keyboard-map"
chmod 0755 "$ROOTFS/usr/local/bin/c720-desktop-shell"
chmod 0755 "$ROOTFS/usr/local/bin/c720-settings"
chmod 0755 "$ROOTFS/usr/local/bin/c720-optimizer"
chmod 0755 "$ROOTFS/usr/local/sbin/c720-optimizer-admin"
chmod 0755 "$ROOTFS/usr/local/sbin/c720-power-action"
chmod 0755 "$ROOTFS/usr/local/sbin/c720-suspend"
chmod 0755 "$ROOTFS/usr/local/sbin/xyvora-installer"

cat > "$ROOTFS/etc/conf.d/zram-init" <<'EOF'
load_on_start=yes
unload_on_stop=yes
num_devices=1
type0=swap
flag0=
size0=1024
mlim0=
algo0=zstd
labl0=xyvora-zram
EOF

cat > "$ROOTFS/etc/conf.d/local" <<'EOF'
# C720 hardware probe and ACPI wakeup setup run in the Alpine local service.
EOF

curl -fsSL https://dl.flathub.org/repo/flathub.flatpakrepo \
    -o "$ROOTFS/etc/flatpak/remotes.d/flathub.flatpakrepo"

umount "$ROOTFS/proc" 2>/dev/null || true
umount "$ROOTFS/dev" 2>/dev/null || true
echo "rootfs assembled at $ROOTFS"
