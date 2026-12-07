#!/bin/sh

# Acer C720 first-boot hardware loader.
# It is intentionally non-fatal: optional radios, touchpads, or firmware
# variations must not prevent the system from reaching a graphical session.

LOG_TAG="c720-drivers"

log() {
    logger -t "$LOG_TAG" "$*" 2>/dev/null || echo "$LOG_TAG: $*"
}

probe_module() {
    name=$1

    if modprobe -q "$name"; then
        if [ -d "/sys/module/$name" ]; then
            log "loaded $name"
            return 0
        fi
    fi

    log "warning: $name unavailable or compiled into the kernel"
    return 1
}

for module in \
    chromeos_laptop \
    i2c_designware_core \
    i2c_designware_platform \
    cyapa \
    elan_i2c \
    ath9k \
    ath9k_common \
    ath9k_hw \
    ath3k \
    btusb \
    i915 \
    amdgpu \
    bochs_drm \
    cirrus \
    nouveau \
    qxl \
    radeon \
    virtio_gpu \
    vmwgfx \
    snd_hda_intel \
    snd_hda_codec_realtek \
    snd_hda_codec_hdmi \
    ahci \
    sd_mod \
    xhci_pci \
    ehci_pci \
    usb_storage \
    binder_linux
do
    probe_module "$module"
done

# Establish a working brightness control before starting a display manager.
if [ -d /sys/class/backlight ]; then
    for backlight in /sys/class/backlight/*; do
        [ -f "$backlight/brightness" ] || continue
        chmod a+w "$backlight/brightness" 2>/dev/null || true
        log "backlight control available at $backlight"
    done
else
    log "warning: no /sys/class/backlight device found"
fi

if [ -d /sys/class/i2c-dev ]; then
    chmod a+r /dev/i2c-* 2>/dev/null || true
fi

exit 0
