#!/bin/sh
set -eu

# Build the C720 image natively on an Alpine Linux host, without Docker.
# Requires root and the packages in build/packages-build.txt.

ARCH=${1:-x86_64}
case "$ARCH" in
    x86_64) ROOTFS=output/rootfs ;;
    x86) ROOTFS=output/rootfs-x86 ;;
    *)
        echo "Usage: $0 [x86_64|x86]" >&2
        exit 2
        ;;
esac

SRC_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SRC_DIR/.." && pwd)

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: run this script as root" >&2
    exit 1
fi
if ! command -v apk >/dev/null 2>&1; then
    echo "ERROR: apk not found; this script must run on Alpine Linux" >&2
    exit 1
fi
if [ ! -f /etc/apk/repositories ]; then
    echo "ERROR: /etc/apk/repositories is missing; this script must run on Alpine Linux" >&2
    exit 1
fi

BUILD_PKGS=$(grep -Ev '^[[:space:]]*(#|$)' "$SRC_DIR/packages-build.txt")
# shellcheck disable=SC2086
apk add --no-cache $BUILD_PKGS

mkdir -p "$REPO_ROOT/output"
cd "$REPO_ROOT"
sh "$SRC_DIR/build-c720-rootfs.sh" "$ROOTFS" "$ARCH"
sh "$SRC_DIR/configure-live-rootfs.sh" "$ROOTFS" "$ARCH"
sh "$SRC_DIR/validate-c720-rootfs.sh" "$ROOTFS" "$ARCH"
sh "$SRC_DIR/make-c720-iso-in-container.sh" "$ARCH"

echo "Native build complete: $REPO_ROOT/output"
