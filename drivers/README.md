# Acer C720 hardware support

The target is the x86_64 Acer C720 (Peppy) with a Haswell Celeron 2955U.
Hardware module names are in [manifest.yml](manifest.yml), early load order is
in `/etc/modules`, and [load-c720-drivers.sh](load-c720-drivers.sh) logs a
non-fatal post-boot probe.

## Wi-Fi and Bluetooth

The AR9462 WLAN uses the in-kernel `ath9k` driver. NetworkManager uses iwd as
its Wi-Fi backend; `nm-applet` runs in the Openbox session and `stalonetray`
hosts its status icon. The AR3012 Bluetooth interface uses `ath3k` and
`btusb`; the build keeps the `ar3k/` firmware files from Alpine's
`linux-firmware-ar3k` package, plus `ath3k-1.fw.zst` from
`linux-firmware-other`. The 6.18 kernel is built with
Zstandard-compressed firmware support. BlueZ and Blueman provide the service
and pairing UI.

## Keyboard, touchpad, display, and suspend

The keyboard setup maps Search/Caps Lock to Super and maps F1–F10 to the C720
back, forward, refresh, fullscreen, app-drawer, brightness, and volume keys.
The cyapa touchpad uses Xorg's libinput driver with tap-to-click, natural
scrolling, and disable-while-typing enabled. Libinput palm rejection is
automatic when the device supplies the required contact data.

The Haswell display uses the kernel `i915` driver and Xorg's built-in
modesetting driver. GRUB uses its text console to avoid firmware-specific
graphics-mode failures. `mem_sleep_default=deep` requests ACPI S3 suspend;
OpenRC's `acpid` service suspends on the lid-close event, and TLP applies its
battery-saving defaults.

## Audio and storage

The HDA controller is handled by `snd_hda_intel` and its codec modules. The
user session starts PipeWire, WirePlumber, and the PulseAudio compatibility
server. The initramfs includes the SATA, USB, NVMe, eMMC, and ext4 support
needed for booting and installation.

## Build and installation

The validated package set lives in `build/packages-rootfs.txt`; the kernel
modules, firmware, desktop setup, and installer are integrated by the scripts
in `build/`. The internal-disk installer creates GPT BIOS-boot, EFI, and ext4
root partitions, then installs both SeaBIOS and UEFI GRUB paths. It refuses to
continue until the user types `ERASE`.
