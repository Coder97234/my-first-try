# Acer C720 hardware support

This directory records the Acer C720-specific hardware support and common x86
PC drivers. The builds target both x86_64 and 32-bit x86; generic kernel drivers
cover common storage and graphics, while device-specific Wi-Fi or firmware may
still need additional support. The manifest is the source of truth:
`load-c720-drivers.sh` mirrors its driver lists so optional hardware is probed
at boot without blocking startup when a device is absent.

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

The live boot does not need WLAN before the root filesystem is mounted, so
the ISO keeps the Atheros firmware in the rootfs and loads the Wi-Fi and
Bluetooth drivers during OpenRC startup. If network access is later added to
the initramfs, include the matching radio modules and firmware there too.

## Graphics and display

`i915` provides Intel Haswell graphics and HDMI/DisplayPort output. Common
AMD, NVIDIA, and virtual-machine graphics modules are also probed when
available. `xf86-video-modesetting` is the preferred X.Org DDX;
`xf86-video-intel` is also bundled for compatibility. `mesa-dri-gallium`
provides hardware-accelerated userspace graphics.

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
3. Include the selected kernel's optical, USB, SATA, loop, squashfs,
   overlay, virtual, NVMe, and SD-storage modules in the initramfs.
4. Keep the Atheros firmware in the rootfs; the radio modules are loaded after
   the live root is mounted.
5. Enable OpenRC's `local` service so it runs
   `/etc/local.d/c720-drivers.start` after switch-root.
6. Run `mkinitfs` for the selected kernel and custom live-init script.
7. Copy the complete rootfs package set into the ISO filesystem.

The init script is non-fatal. Missing optional modules or firmware are logged
instead of preventing boot, while modules present in `/sys/module` are marked
as loaded.

## ISO and boot requirements

The x86_64 output is `output/c720-os.iso` and its raw hybrid disk equivalent is
`output/c720-os.img`. The 32-bit x86 build creates `output/xyvora-x86.iso` and
`output/xyvora-x86.img`. The images use GRUB arranged for:

- Legacy BIOS using an El Torito or hybrid MBR boot path.
- 64-bit UEFI using a FAT EFI System Partition and `bootx64.efi`.
- QEMU testing as both `-bios` and legacy BIOS.
- Acer C720 testing through its MrChromebox firmware.
- Legacy-BIOS 32-bit PCs and emulators such as copy.sh/v86 using the
  BIOS-bootable `.img`.

The desktop target is Openbox with the Xyvora GTK3 shell, an X-branded app
drawer, automatic login, and no installer. Normal and safe-graphics GRUB
entries keep boot messages on the display console; a startup-debug entry traces
the early live-boot commands only. The build retains `gcompat` for standard
Linux binaries and enforces the 1,000,000,000-byte image-size ceiling.
