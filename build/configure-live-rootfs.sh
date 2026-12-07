#!/bin/sh
set -eu

ROOTFS=${1:-output/rootfs}
ARCH=${2:-}
if [ -z "$ARCH" ] && [ -f "$ROOTFS/etc/apk/arch" ]; then
    ARCH=$(sed -n '1p' "$ROOTFS/etc/apk/arch")
fi
case "$ARCH" in
    x86|x86_64) ;;
    *)
        echo "ERROR: could not determine a supported rootfs architecture (x86 or x86_64)" >&2
        exit 2
        ;;
esac

if [ ! -x "$ROOTFS/sbin/agetty" ]; then
    echo "ERROR: agetty is missing from the rootfs; install the agetty package" >&2
    exit 1
fi
if [ ! -x "$ROOTFS/usr/bin/startx" ]; then
    echo "ERROR: startx is missing from the rootfs" >&2
    exit 1
fi
if [ ! -x "$ROOTFS/usr/bin/openbox-session" ]; then
    echo "ERROR: openbox-session is missing from the rootfs" >&2
    exit 1
fi

mount --bind /dev "$ROOTFS/dev"
mount -t proc proc "$ROOTFS/proc"
trap 'umount "$ROOTFS/proc" 2>/dev/null || true; umount "$ROOTFS/dev" 2>/dev/null || true' EXIT

if ! chroot "$ROOTFS" /usr/sbin/adduser -D -u 1000 \
    -h /home/c720 -s /bin/ash c720 2>/dev/null; then
    grep -q '^c720:' "$ROOTFS/etc/passwd" || {
        echo "ERROR: could not create the c720 live user" >&2
        exit 1
    }
fi

for group in audio video input netdev plugdev wheel; do
    if ! grep -q "^${group}:" "$ROOTFS/etc/group"; then
        chroot "$ROOTFS" /usr/sbin/addgroup -S "$group" >/dev/null 2>&1 || true
    fi
    chroot "$ROOTFS" /usr/sbin/addgroup c720 "$group" >/dev/null 2>&1 || true
done

mkdir -p "$ROOTFS/home/c720"
cat > "$ROOTFS/home/c720/.profile" <<'EOF'
if [ "$(tty 2>/dev/null)" = /dev/tty1 ] && [ -z "$DISPLAY" ]; then
    startx
    printf '\nXyvora desktop stopped (exit %s). You are at the recovery shell.\n' "$?"
fi
EOF
cat > "$ROOTFS/home/c720/.xinitrc" <<'EOF'
# Flatpak-installed desktop launchers should appear in Xyvora's app drawer.
XDG_DATA_DIRS=${XDG_DATA_DIRS:-/usr/local/share:/usr/share}
export XDG_DATA_DIRS="$HOME/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:$XDG_DATA_DIRS"

if [ -z "${XDG_RUNTIME_DIR:-}" ] || [ ! -d "$XDG_RUNTIME_DIR" ]; then
    XDG_RUNTIME_DIR="/tmp/xyvora-runtime-$(id -u)"
fi
export XDG_RUNTIME_DIR
mkdir -p "$XDG_RUNTIME_DIR"
chmod 0700 "$XDG_RUNTIME_DIR"
export XDG_SESSION_TYPE=x11
export XDG_CURRENT_DESKTOP=Xyvora

if command -v dbus-run-session >/dev/null 2>&1; then
    exec dbus-run-session -- openbox-session
fi
exec openbox-session
EOF
chown -R 1000:1000 "$ROOTFS/home/c720"
chmod 0755 "$ROOTFS/home/c720"
chmod 0644 "$ROOTFS/home/c720/.profile" "$ROOTFS/home/c720/.xinitrc"

mkdir -p "$ROOTFS/etc/doas.d" "$ROOTFS/etc/runlevels/default"
cat > "$ROOTFS/etc/doas.conf" <<'EOF'
permit nopass c720 as root cmd /sbin/poweroff
permit nopass c720 as root cmd /sbin/reboot
permit nopass c720 as root cmd /usr/local/sbin/c720-optimizer-admin
permit nopass c720 as root cmd /usr/local/sbin/c720-power-action
permit nopass c720 as root cmd /usr/local/sbin/xyvora-installer
EOF
chmod 0600 "$ROOTFS/etc/doas.conf"

inittab="$ROOTFS/etc/inittab"
if [ ! -f "$inittab" ]; then
    echo "ERROR: /etc/inittab is missing from the rootfs" >&2
    exit 1
fi
# Replace any stock tty1 getty entry and add the auto-login entry if none exists.
sed -i '/^tty1:/d' "$inittab"
printf '%s\n' \
    'tty1::respawn:/sbin/agetty --autologin c720 --noclear 38400 tty1 linux' \
    >> "$inittab"
printf '%s\n' 'xyvora' > "$ROOTFS/etc/hostname"

# The rootfs is assembled with apk rather than setup-alpine, so the
# sysinit/boot/shutdown runlevels arrive empty. Enable the same base service
# set the Alpine ISO uses; without it the installed system boots without
# device hotplug, module loading, hostname, loopback, or boot cleanup.
mkdir -p "$ROOTFS/etc/network"
cat > "$ROOTFS/etc/network/interfaces" <<'EOF'
auto lo
iface lo inet loopback
EOF
mkdir -p "$ROOTFS/etc/runlevels/sysinit" \
    "$ROOTFS/etc/runlevels/boot" \
    "$ROOTFS/etc/runlevels/shutdown"
for service in devfs dmesg mdev hwdrivers; do
    if [ -x "$ROOTFS/etc/init.d/$service" ]; then
        ln -sf "/etc/init.d/$service" "$ROOTFS/etc/runlevels/sysinit/$service"
    fi
done
for service in hwclock modules sysctl hostname bootmisc syslog networking \
    swap seedrng; do
    if [ -x "$ROOTFS/etc/init.d/$service" ]; then
        ln -sf "/etc/init.d/$service" "$ROOTFS/etc/runlevels/boot/$service"
    fi
done
for service in mount-ro killprocs savecache; do
    if [ -x "$ROOTFS/etc/init.d/$service" ]; then
        ln -sf "/etc/init.d/$service" "$ROOTFS/etc/runlevels/shutdown/$service"
    fi
done

for service in dbus iwd networkmanager bluetooth zram-init acpid tlp local; do
    if [ -x "$ROOTFS/etc/init.d/$service" ]; then
        ln -sf "/etc/init.d/$service" "$ROOTFS/etc/runlevels/default/$service"
    fi
done

chroot "$ROOTFS" flatpak remote-add --system --if-not-exists --from \
    flathub /etc/flatpak/remotes.d/flathub.flatpakrepo

echo "Configured automatic Xyvora desktop login (no setup wizard)"
