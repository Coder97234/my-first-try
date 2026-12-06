#!/bin/sh
set -eu

ROOTFS=${1:-output/rootfs}
LIMIT_BYTES=1000000000
TARGET_MIN_BYTES=681574400
TARGET_MAX_BYTES=838860800

if [ ! -d "$ROOTFS" ]; then
    echo "ERROR: rootfs directory does not exist: $ROOTFS" >&2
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
/usr/local/bin/c720-app-store
/usr/share/applications/c720-app-store.desktop
/etc/xdg/openbox/autostart
/etc/xdg/openbox/rc.xml
/etc/xdg/openbox/menu.xml
/etc/local.d/c720-drivers.start
"

for file in $required_files; do
    if [ ! -f "$ROOTFS$file" ]; then
        echo "ERROR: required rootfs file missing: $file" >&2
        exit 3
    fi
done

echo "PASS: required desktop and C720 support files are present"
