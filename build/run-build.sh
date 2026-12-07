#!/bin/sh
set -eu

ARCH=${1:-x86_64}
case "$ARCH" in
    x86_64) ROOTFS=output/rootfs ;;
    x86) ROOTFS=output/rootfs-x86 ;;
    *)
        echo "Usage: $0 [x86_64|x86]" >&2
        exit 2
        ;;
esac

docker build -t c720-os-builder build/

mkdir -p output

docker run --rm \
    --privileged \
    -v "$(pwd):/workspace" \
    c720-os-builder \
    sh -c "/workspace/build/build-c720-rootfs.sh /workspace/$ROOTFS $ARCH && /workspace/build/configure-live-rootfs.sh /workspace/$ROOTFS $ARCH && /workspace/build/validate-c720-rootfs.sh /workspace/$ROOTFS $ARCH"
