#!/bin/sh
set -eu

docker build -t c720-os-builder build/
docker run --rm --privileged \
    -v "$(pwd):/workspace" \
    c720-os-builder \
    sh /workspace/build/make-c720-iso-in-container.sh
