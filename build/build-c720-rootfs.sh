#!/bin/sh
set -eu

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
https://dl-cdn.alpinelinux.org/alpine/v3.20/main
https://dl-cdn.alpinelinux.org/alpine/v3.20/community
EOF

apk add --root "$ROOTFS" --initdb --no-cache --arch "$ARCH" \
    alpine-base linux-lts mkinitfs kmod agetty \
    i2c-tools usbutils \
    linux-firmware \
    mesa-dri-gallium xf86-video-intel xf86-video-modesetting xf86-video-vesa \
    alsa-utils pipewire pipewire-pulse pipewire-alsa wireplumber pavucontrol brightnessctl \
    openbox xorg-server xinit xsetroot picom feh xdotool \
    xf86-input-libinput xf86-input-synaptics \
    pcmanfm gvfs gvfs-mtp gvfs-smb udisks2 \
    lxterminal mousepad badwolf arandr \
    networkmanager networkmanager-cli networkmanager-wifi networkmanager-openrc \
    network-manager-applet iwd iwd-openrc \
    bluez bluez-openrc blueman \
    dbus dbus-openrc polkit polkit-gnome fuse3 flatpak xdg-desktop-portal-gtk procps \
    py3-gobject3 py3-cairo gtk+3.0 adwaita-icon-theme font-dejavu zram-init zram-init-openrc \
    gcompat

find "$ROOTFS/lib/firmware" -mindepth 1 -maxdepth 1 \
    ! -name ath9k \
    ! -name ar3k \
    ! -name ath3k-1.fw \
    ! -name ar9271.fw \
    ! -name ar7010.fw \
    -exec rm -rf {} +

mkdir -p \
    "$ROOTFS/etc/xdg/openbox" \
    "$ROOTFS/etc/skel/.config/pcmanfm" \
    "$ROOTFS/usr/share/applications" \
    "$ROOTFS/etc/local.d" \
    "$ROOTFS/etc/NetworkManager/conf.d" \
    "$ROOTFS/usr/local/bin" \
    "$ROOTFS/usr/local/sbin"

cat > "$ROOTFS/etc/NetworkManager/conf.d/10-xyvora-iwd.conf" <<'EOF'
[device]
wifi.backend=iwd
EOF
printf '%s\n' 'xyvora' > "$ROOTFS/etc/hostname"

cp /workspace/desktop/autostart "$ROOTFS/etc/xdg/openbox/autostart"
cp /workspace/desktop/rc.xml "$ROOTFS/etc/xdg/openbox/rc.xml"
cp /workspace/desktop/menu.xml "$ROOTFS/etc/xdg/openbox/menu.xml"
cp /workspace/desktop/applications/c720-app-store.desktop \
    "$ROOTFS/usr/share/applications/c720-app-store.desktop"
cp /workspace/desktop/applications/c720-optimizer.desktop \
    "$ROOTFS/usr/share/applications/c720-optimizer.desktop"
cp /workspace/drivers/load-c720-drivers.sh \
    "$ROOTFS/etc/local.d/c720-drivers.start"
cp /workspace/ui/picom.conf "$ROOTFS/etc/xdg/picom.conf"
cp /workspace/ui/shell/c720-desktop-shell "$ROOTFS/usr/local/bin/c720-desktop-shell"
cp /workspace/ui/settings/c720-settings "$ROOTFS/usr/local/bin/c720-settings"
cp /workspace/ui/optimizer/c720-optimizer "$ROOTFS/usr/local/bin/c720-optimizer"
cp /workspace/ui/optimizer/c720-optimizer-admin \
    "$ROOTFS/usr/local/sbin/c720-optimizer-admin"
cp /workspace/ui/store/c720-app-store "$ROOTFS/usr/local/bin/c720-app-store"
cp /workspace/ui/store/c720-app-store.desktop \
    "$ROOTFS/usr/share/applications/c720-app-store.desktop"
cp /workspace/ui/settings/c720-settings.desktop \
    "$ROOTFS/usr/share/applications/c720-settings.desktop"

chmod 0755 "$ROOTFS/etc/xdg/openbox/autostart"
chmod 0755 "$ROOTFS/etc/local.d/c720-drivers.start"
chmod 0755 "$ROOTFS/usr/local/bin/c720-app-store"
chmod 0755 "$ROOTFS/usr/local/bin/c720-desktop-shell"
chmod 0755 "$ROOTFS/usr/local/bin/c720-settings"
chmod 0755 "$ROOTFS/usr/local/bin/c720-optimizer"
chmod 0755 "$ROOTFS/usr/local/sbin/c720-optimizer-admin"

cat > "$ROOTFS/etc/conf.d/local" <<'EOF'
# C720 hardware probe is started during Alpine local service activation.
EOF

umount "$ROOTFS/proc" 2>/dev/null || true
umount "$ROOTFS/dev" 2>/dev/null || true
echo "rootfs assembled at $ROOTFS"
