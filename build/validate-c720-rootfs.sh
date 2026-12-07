#!/bin/sh
set -eu

ROOTFS=${1:-output/rootfs}
ARCH=${2:-}
if [ -z "$ARCH" ] && [ -f "$ROOTFS/etc/apk/arch" ]; then
    ARCH=$(sed -n '1p' "$ROOTFS/etc/apk/arch")
fi
LIMIT_BYTES=1000000000
TARGET_MIN_BYTES=681574400
TARGET_MAX_BYTES=838860800

if [ ! -d "$ROOTFS" ]; then
    echo "ERROR: rootfs directory does not exist: $ROOTFS" >&2
    exit 1
fi
if [ ! -s "$ROOTFS/boot/vmlinuz-lts" ]; then
    echo "ERROR: rootfs kernel is missing: $ROOTFS/boot/vmlinuz-lts" >&2
    exit 1
fi
if [ "$ARCH" != x86 ] && [ "$ARCH" != x86_64 ]; then
    echo "ERROR: unsupported rootfs architecture: ${ARCH:-unknown}" >&2
    exit 1
fi
if [ ! -s "$ROOTFS/etc/apk/arch" ] ||
    [ "$(sed -n '1p' "$ROOTFS/etc/apk/arch")" != "$ARCH" ]; then
    echo "ERROR: rootfs architecture does not match requested architecture: $ARCH" >&2
    exit 1
fi

ROOTFS_KB=$(du -sk "$ROOTFS" | awk '{print $1}')
ROOTFS_BYTES=$((ROOTFS_KB * 1024))
ROOTFS_MIB=$((ROOTFS_BYTES / 1048576))
DRIVERS_KB=$(du -sk drivers 2>/dev/null | awk '{print $1}')
UI_KB=$(du -sk ui 2>/dev/null | awk '{print $1}')
DRIVERS_BYTES=$((DRIVERS_KB * 1024))
UI_BYTES=$((UI_KB * 1024))
TOTAL_BYTES=$((ROOTFS_BYTES + DRIVERS_BYTES + UI_BYTES))
TOTAL_MIB=$((TOTAL_BYTES / 1048576))

printf 'Uncompressed rootfs: %d bytes (%d MiB)\n' "$ROOTFS_BYTES" "$ROOTFS_MIB"
printf 'With drivers and ui: %d bytes (%d MiB)\n' "$TOTAL_BYTES" "$TOTAL_MIB"

if [ "$TOTAL_BYTES" -ge "$LIMIT_BYTES" ]; then
    printf 'ERROR: rootfs + drivers + ui is at or above the strict 1,000 MB limit\n' >&2
    exit 2
fi

if [ "$ROOTFS_BYTES" -lt "$TARGET_MIN_BYTES" ]; then
    printf 'INFO: rootfs is below the 650 MB target; more apps may fit\n'
elif [ "$ROOTFS_BYTES" -le "$TARGET_MAX_BYTES" ]; then
    printf 'PASS: rootfs is in the 650-800 MB target range\n'
else
    printf 'WARN: rootfs is under 1,000 MB but above the 800 MB target\n'
fi

required_files="
/sbin/agetty
/usr/bin/startx
/usr/bin/openbox-session
/usr/bin/nmcli
/usr/bin/xsetroot
/usr/local/bin/c720-desktop-shell
/usr/local/bin/c720-settings
/usr/local/bin/c720-optimizer
/usr/local/bin/c720-app-store
/usr/local/sbin/c720-optimizer-admin
/usr/share/applications/c720-app-store.desktop
/usr/share/applications/c720-settings.desktop
/etc/inittab
/etc/doas.conf
/etc/init.d/dbus
/etc/init.d/iwd
/etc/init.d/networkmanager
/etc/init.d/bluetooth
/etc/init.d/zram-init
/etc/xdg/openbox/autostart
/etc/xdg/openbox/rc.xml
/etc/xdg/openbox/menu.xml
/etc/local.d/c720-drivers.start
/etc/NetworkManager/conf.d/10-xyvora-iwd.conf
/etc/hostname
/home/c720/.profile
/home/c720/.xinitrc
"

for file in $required_files; do
    if [ ! -f "$ROOTFS$file" ]; then
        echo "ERROR: required rootfs file missing: $file" >&2
        exit 3
    fi
done

if ! grep -Fq 'tty1::respawn:/sbin/agetty --autologin c720' "$ROOTFS/etc/inittab"; then
    echo "ERROR: tty1 is not configured for automatic Xyvora desktop login" >&2
    exit 4
fi
if [ "$(cat "$ROOTFS/etc/hostname")" != "xyvora" ]; then
    echo "ERROR: the live system hostname is not set to Xyvora" >&2
    exit 4
fi
for program in \
    "$ROOTFS/usr/local/bin/c720-desktop-shell" \
    "$ROOTFS/usr/local/bin/c720-settings" \
    "$ROOTFS/usr/local/bin/c720-optimizer" \
    "$ROOTFS/usr/local/bin/c720-app-store" \
    "$ROOTFS/sbin/agetty"; do
    if [ ! -x "$program" ]; then
        echo "ERROR: required program is not executable: $program" >&2
        exit 5
    fi
done
for service in dbus iwd networkmanager bluetooth zram-init local; do
    if [ ! -L "$ROOTFS/etc/runlevels/default/$service" ]; then
        echo "ERROR: OpenRC service is not enabled: $service" >&2
        exit 6
    fi
done

echo "PASS: boot, automatic desktop login, apps, and C720 support files are present"
