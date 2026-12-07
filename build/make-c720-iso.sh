#!/bin/sh
set -eu

ARCH=${1:-x86_64}
case "$ARCH" in
    x86_64|x86) ;;
    *)
        echo "Usage: $0 [x86_64|x86]" >&2
        exit 2
        ;;
esac

docker build -t c720-os-builder build/
docker run --rm --privileged \
    -v "$(pwd):/workspace" \
    c720-os-builder \
    sh /workspace/build/make-c720-iso-in-container.sh "$ARCH"
