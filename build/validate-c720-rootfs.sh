#!/bin/sh
set -eu

SRC_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SRC_DIR/.." && pwd)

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
DRIVERS_KB=$(du -sk "$REPO_ROOT/drivers" 2>/dev/null | awk '{print $1}')
UI_KB=$(du -sk "$REPO_ROOT/ui" 2>/dev/null | awk '{print $1}')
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
/usr/bin/netsurf
/usr/bin/nm-applet
/usr/bin/blueman-applet
/usr/bin/stalonetray
/usr/bin/pactl
/usr/bin/tlp-stat
/usr/bin/xmodmap
/usr/bin/setxkbmap
/usr/bin/xsetroot
/bin/lsblk
/bin/findmnt
/sbin/sfdisk
/sbin/blockdev
/sbin/blkid
/sbin/mkfs.vfat
/sbin/mkfs.ext4
/usr/bin/unsquashfs
/usr/sbin/grub-install
/usr/local/bin/c720-desktop-shell
/usr/local/bin/c720-settings
/usr/local/bin/c720-optimizer
/usr/local/bin/c720-app-store
/usr/local/bin/c720-wallpaper
/usr/local/bin/c720-keyboard-map
/usr/local/sbin/c720-optimizer-admin
/usr/local/sbin/c720-power-action
/usr/local/sbin/c720-suspend
/usr/local/sbin/xyvora-installer
/usr/share/applications/c720-app-store.desktop
/usr/share/applications/c720-settings.desktop
/usr/share/applications/c720-wallpaper.desktop
/usr/share/applications/xyvora-installer.desktop
/usr/share/backgrounds/xyvora/LICENSE.txt
/etc/inittab
/etc/doas.conf
/etc/init.d/dbus
/etc/init.d/iwd
/etc/init.d/networkmanager
/etc/init.d/bluetooth
/etc/init.d/acpid
/etc/init.d/tlp
/etc/init.d/zram-init
/etc/acpi/events/lid
/etc/acpi/lid-handler
/etc/X11/xorg.conf.d/40-cyapa-touchpad.conf
/etc/modprobe.d/c720-ath9k.conf
/etc/modprobe.d/c720-alsa.conf
/etc/local.d/c720-acpi.start
/etc/flatpak/remotes.d/flathub.flatpakrepo
/var/lib/flatpak/repo/config
/etc/modules
/etc/conf.d/zram-init
/etc/xdg/openbox/autostart
/etc/xdg/openbox/rc.xml
/etc/xdg/openbox/menu.xml
/etc/local.d/c720-drivers.start
/etc/NetworkManager/conf.d/10-xyvora-iwd.conf
/etc/network/interfaces
/etc/hostname
/boot/initramfs-lts
/home/c720/.profile
/home/c720/.xinitrc
"

for file in $required_files; do
    if [ ! -f "$ROOTFS$file" ]; then
        echo "ERROR: required rootfs file missing: $file" >&2
        exit 3
    fi
done

# /etc/modules must only name drivers the installed kernel really ships.
# Kernel upgrades rename modules (for example cyapa -> cyapatp in Linux 7.3),
# and a stale name silently leaves the touchpad or audio hardware unbound.
KERNEL_VERSION=
for module_dir in "$ROOTFS"/lib/modules/*; do
    [ -d "$module_dir" ] && KERNEL_VERSION=${module_dir##*/}
done
if [ -z "$KERNEL_VERSION" ]; then
    echo "ERROR: no kernel modules directory found in the rootfs" >&2
    exit 13
fi
ROOTFS_ABS=$(CDPATH= cd -- "$ROOTFS" && pwd)
while IFS= read -r module; do
    case "$module" in
        ''|'#'*) continue ;;
    esac
    if ! modprobe -n -d "$ROOTFS_ABS" -S "$KERNEL_VERSION" "$module" \
        >/dev/null 2>&1; then
        echo "ERROR: /etc/modules names a module the rootfs kernel does not provide: $module" >&2
        exit 13
    fi
done < "$ROOTFS/etc/modules"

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
    "$ROOTFS/usr/local/sbin/c720-suspend" \
    "$ROOTFS/usr/local/sbin/c720-power-action" \
    "$ROOTFS/sbin/agetty"; do
    if [ ! -x "$program" ]; then
        echo "ERROR: required program is not executable: $program" >&2
        exit 5
    fi
done
for service in dbus iwd networkmanager bluetooth zram-init acpid tlp local; do
    if [ ! -L "$ROOTFS/etc/runlevels/default/$service" ]; then
        echo "ERROR: OpenRC service is not enabled: $service" >&2
        exit 6
    fi
done
for service in devfs dmesg mdev hwdrivers; do
    if [ ! -L "$ROOTFS/etc/runlevels/sysinit/$service" ]; then
        echo "ERROR: base OpenRC service is not enabled in sysinit: $service" >&2
        exit 6
    fi
done
for service in hwclock modules sysctl hostname bootmisc syslog networking \
    swap seedrng; do
    if [ ! -L "$ROOTFS/etc/runlevels/boot/$service" ]; then
        echo "ERROR: base OpenRC service is not enabled in boot: $service" >&2
        exit 6
    fi
done
for service in mount-ro killprocs savecache; do
    if [ ! -L "$ROOTFS/etc/runlevels/shutdown/$service" ]; then
        echo "ERROR: base OpenRC service is not enabled in shutdown: $service" >&2
        exit 6
    fi
done

if ! grep -Fq 'btcoex_enable=1' "$ROOTFS/etc/modprobe.d/c720-ath9k.conf" ||
    ! grep -Fq 'ps_enable=0' "$ROOTFS/etc/modprobe.d/c720-ath9k.conf"; then
    echo "ERROR: ath9k coexistence/power options are missing" >&2
    exit 7
fi
if ! grep -Fq 'alc283-chrome' "$ROOTFS/etc/modprobe.d/c720-alsa.conf"; then
    echo "ERROR: C720 ALSA board model is missing" >&2
    exit 7
fi
if ! grep -Fq 'c720-suspend' "$ROOTFS/etc/acpi/lid-handler"; then
    echo "ERROR: the lid handler does not use the C720 suspend wrapper" >&2
    exit 7
fi

WALLPAPER_DIR="$ROOTFS/usr/share/backgrounds/xyvora"
WALLPAPER_COUNT=$(find "$WALLPAPER_DIR" -maxdepth 1 -type f -name '*.ppm' | wc -l)
WALLPAPER_BYTES=$(find "$WALLPAPER_DIR" -maxdepth 1 -type f -name '*.ppm' \
    -exec wc -c {} + | awk '$2 != "total" { total += $1 } END { print total + 0 }')
if [ "$WALLPAPER_COUNT" -lt 5 ] || [ "$WALLPAPER_BYTES" -ge 5000000 ]; then
    echo "ERROR: wallpapers must include at least five files totaling under 5 MB" >&2
    exit 8
fi
INITRAMFS_BYTES=$(wc -c < "$ROOTFS/boot/initramfs-lts")
if [ "$INITRAMFS_BYTES" -ge 50000000 ]; then
    echo "ERROR: installed-system initramfs exceeds the 50 MB budget" >&2
    exit 10
fi

if ! grep -q '^num_devices=1$' "$ROOTFS/etc/conf.d/zram-init" ||
    ! grep -q '^type0=swap$' "$ROOTFS/etc/conf.d/zram-init" ||
    ! grep -q '^size0=1024$' "$ROOTFS/etc/conf.d/zram-init"; then
    echo "ERROR: zram-init is not configured for the default 1 GiB zram swap" >&2
    exit 9
fi
if ! grep -Fq '[remote "flathub"]' "$ROOTFS/var/lib/flatpak/repo/config" ||
    ! grep -Fq 'url=https://dl.flathub.org/repo/' \
        "$ROOTFS/var/lib/flatpak/repo/config"; then
    echo "ERROR: the system Flatpak installation has no Flathub remote" >&2
    exit 11
fi
for firmware in \
    "$ROOTFS/lib/firmware/ath3k-1.fw.zst" \
    "$ROOTFS/lib/firmware/ar3k/AthrBT_0x01020001.dfu.zst"; do
    if [ ! -s "$firmware" ]; then
        echo "ERROR: required AR3012 Bluetooth firmware is missing: $firmware" >&2
        exit 12
    fi
done

echo "PASS: boot, automatic desktop login, apps, and C720 support files are present"
