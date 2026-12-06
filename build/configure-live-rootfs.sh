#!/bin/sh
set -eu

ROOTFS=${1:-output/rootfs}

if [ ! -x "$ROOTFS/sbin/agetty" ]; then
    echo "ERROR: agetty is missing from the rootfs" >&2
    exit 1
fi

mount --bind /dev "$ROOTFS/dev"
mount -t proc proc "$ROOTFS/proc"
trap 'umount "$ROOTFS/proc" 2>/dev/null || true; umount "$ROOTFS/dev" 2>/dev/null || true' EXIT

apk add --root "$ROOTFS" --no-cache --arch x86_64 doas

if ! chroot "$ROOTFS" /usr/sbin/adduser -D -u 1000 \
    -h /home/c720 -s /bin/ash c720 2>/dev/null; then
    grep -q '^c720:' "$ROOTFS/etc/passwd" || {
        echo "ERROR: could not create the c720 live user" >&2
        exit 1
    }
fi

for group in audio video input netdev plugdev wheel; do
    chroot "$ROOTFS" /usr/sbin/addgroup c720 "$group" >/dev/null 2>&1 || true
done

mkdir -p "$ROOTFS/home/c720"
cat > "$ROOTFS/home/c720/.profile" <<'EOF'
if [ "$(tty 2>/dev/null)" = /dev/tty1 ] && [ -z "$DISPLAY" ]; then
    exec startx
fi
EOF
cat > "$ROOTFS/home/c720/.xinitrc" <<'EOF'
exec openbox-session
EOF
chown -R 1000:1000 "$ROOTFS/home/c720"
chmod 0755 "$ROOTFS/home/c720"
chmod 0644 "$ROOTFS/home/c720/.profile" "$ROOTFS/home/c720/.xinitrc"

mkdir -p "$ROOTFS/etc/doas.d"
cat > "$ROOTFS/etc/doas.conf" <<'EOF'
permit nopass c720 as root cmd /sbin/poweroff
permit nopass c720 as root cmd /sbin/reboot
permit nopass c720 as root cmd /usr/local/sbin/c720-optimizer-admin
EOF
chmod 0600 "$ROOTFS/etc/doas.conf"

sed -i \
    's#^tty1::respawn:.*#tty1::respawn:/sbin/agetty --autologin c720 --noclear 38400 tty1 linux#' \
    "$ROOTFS/etc/inittab"

for service in dbus networkmanager bluetooth; do
    if [ -x "$ROOTFS/etc/init.d/$service" ]; then
        ln -sf "/etc/init.d/$service" "$ROOTFS/etc/runlevels/default/$service"
    fi
done

echo "Configured automatic C720 desktop login"
