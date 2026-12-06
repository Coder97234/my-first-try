#!/bin/sh
set -eu

docker build -t c720-os-builder build/

mkdir -p output

docker run --rm \
    --privileged \
    -v "$(pwd):/workspace" \
    c720-os-builder \
    sh -c '/workspace/build/build-c720-rootfs.sh /workspace/output/rootfs && /workspace/build/configure-live-rootfs.sh /workspace/output/rootfs && /workspace/build/validate-c720-rootfs.sh /workspace/output/rootfs'
