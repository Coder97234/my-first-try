# Acer C720 hardware support

This directory is the hardware support source for the Acer C720. The same
module and package lists are used by both the initramfs and rootfs build
paths. The manifest is the source of truth: `load-c720-drivers.sh` mirrors
its module lists so hardware is explicitly probed at boot.

## Platform and touchpad

Load `chromeos_laptop`, `i2c_designware_core`,
`i2c_designware_platform`, `cyapa`, and `elan_i2c`. The C720 is found with
either a Cypress APA or Elan touchpad, so both module variants are retained.
ChromeOS sensor/platform helpers initialize keyboard and I2C devices.

Alpine packages:

- `kmod` for `modprobe`
- `i2c-tools` for hardware diagnosis
- `xf86-input-libinput` for X.Org input
- `xf86-input-synaptics` as a fallback input stack

## Wi-Fi and Bluetooth

Load `ath9k`, `ath9k_common`, and `ath9k_hw` for Qualcomm/Atheros Wi-Fi.
Load `ath3k` and `btusb` for the Bluetooth transport and firmware.

Alpine packages:

- `linux-firmware`
- `iwd` for WLAN management
- `bluez` for Bluetooth

Copy firmware into both the initramfs and rootfs. The initramfs copy allows
early WLAN setup; the rootfs copy preserves firmware for runtime updates and
hot-plugged devices.

## Graphics and display

`i915` provides Intel Haswell graphics and HDMI/DisplayPort output.
`xf86-video-modesetting` is the preferred X.Org DDX. `xf86-video-intel` is
also bundled for compatibility. `mesa-dri-gallium` provides hardware-accelerated
userspace graphics.

Alpine packages:

- `i915-fw` if supplied by the selected Alpine release
- `mesa-dri-gallium`
- `xf86-video-intel`
- `xf86-video-modesetting`
- `xorg-server`
- `xinit`

Backlight is exposed under `/sys/class/backlight/`; the boot script enables
write access on the control node. Where permissions differ, a privileged
brightness utility or udev rule can be added later.

## Audio

The C720 ALC283 configuration uses `snd_hda_intel`,
`snd_hda_codec_realtek`, and `snd_hda_codec_hdmi`.

Alpine packages:

- `alsa-utils`
- `pipewire`
- `pipewire-alsa`
- `wireplumber`

ALSA is loaded before PipeWire starts so the HDA controller is available
before session audio services initialize.

## Storage and USB

Load `ahci`, `sd_mod`, `xhci_pci`, `ehci_pci`, and `usb_storage`. These
cover the SATA SSD, USB 3.0 controller, USB 2.0 fallback controller, and
removable storage.

Alpine package: `usbutils`.

## Initramfs bundling

The ISO build script must:

1. Install every package listed in `manifest.yml`.
2. Install `kmod` and place `modprobe` in the initramfs.
3. Install the relevant kernel modules for the selected kernel.
4. Copy `/lib/firmware/ath9k` and `/lib/firmware/atheros` into the initramfs.
5. Copy `load-c720-drivers.sh` into `/etc/local.d/c720-drivers.start` or
   invoke it from the initramfs handoff path.
6. Run `mkinitfs`/`mkinitramfs` with the C720 modules and firmware retained.
7. Copy the complete rootfs package set into the ISO filesystem.

The init script is non-fatal. Missing optional modules or firmware are logged
instead of preventing boot, while modules present in `/sys/module` are marked
as loaded.

## ISO and boot requirements

The final output will be `hybrid-c720.iso`, with GRUB files arranged for:

- Legacy BIOS using an El Torito or hybrid MBR boot path.
- UEFI using a FAT EFI System Partition and `bootx64.efi`.
- QEMU testing as both `-bios` and legacy BIOS.
- Acer C720 testing through its MrChromebox firmware.

The desktop target is Openbox with tint2 and PCManFM. The ISO build must
retain `gcompat` for standard Linux binaries and enforce a 1024 MiB maximum
image size.
