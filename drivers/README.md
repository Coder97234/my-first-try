# Acer C720 hardware support

The target is the x86_64 Acer C720 (Peppy) with a Haswell Celeron 2955U.
Hardware module names are in [manifest.yml](manifest.yml), early load order is
in `/etc/modules`, and [load-c720-drivers.sh](load-c720-drivers.sh) logs a
non-fatal post-boot probe.

## Wi-Fi and Bluetooth

The AR9462 WLAN uses the in-kernel `ath9k` driver. NetworkManager uses iwd as
its Wi-Fi backend; `nm-applet` runs in the Openbox session and `stalonetray`
hosts its status icon. `/etc/modprobe.d/c720-ath9k.conf` enables Bluetooth
coexistence (`btcoex_enable=1`) and keeps ath9k power saving off
(`ps_enable=0`), which has been linked to freezes and dropouts on this card.
The AR3012 Bluetooth interface uses `ath3k` and `btusb`; the build keeps the
`ar3k/` firmware files from Alpine's `linux-firmware-ar3k` package, plus
`ath3k-1.fw.zst` from `linux-firmware-other`. The 6.18 kernel is built with
Zstandard-compressed firmware support. BlueZ and Blueman provide the service
and pairing UI.

## Audio

The HDA controller is handled by `snd_hda_intel` and its codec modules.
`/etc/modprobe.d/c720-alsa.conf` sets `index=1` so the analog output is the
default sink instead of HDMI, and `model=,alc283-chrome` to enable the internal
microphone on the C720's ALC283 codec. The user session starts PipeWire,
WirePlumber, and the PulseAudio compatibility server; the Settings Sound tab,
`wpctl`, and `alsamixer` control volume.

## Keyboard, touchpad, display, and suspend

The keyboard setup maps Search/Caps Lock to Super and maps F1–F10 (keycodes
67–76) to the C720 back, forward, refresh, fullscreen, app-drawer, brightness,
and volume keys. The Cypress APA touchpad (`cyapatp`) uses Xorg's libinput driver with
tap-to-click, natural scrolling, and disable-while-typing enabled. Libinput
palm rejection is automatic when the device supplies the required contact data.

The Haswell display uses the kernel `i915` driver and Xorg's built-in
modesetting driver. GRUB uses its text console to avoid firmware-specific
graphics-mode failures. `mem_sleep_default=deep` requests ACPI S3 suspend.

Suspend is handled by `/usr/local/sbin/c720-suspend`, which the ACPI lid event
and the Settings power button both call. It unbinds `ehci-pci` and
`snd_hda_intel` before S3 and rebinds them after the machine wakes (the calling
shell is frozen during suspend and resumes afterwards), and it disables every
ACPI wakeup source except `LID0` so the closed lid pressing the touchpad cannot
instantly wake the machine. `/etc/local.d/c720-acpi.start` applies the same
wakeup filter at boot. TLP applies battery-saving defaults.

## Storage and boot

The initramfs includes the SATA, USB, NVMe, eMMC, squashfs, and ext4 support
needed for booting and installation. The internal-disk installer creates GPT
BIOS-boot, EFI, and ext4 root partitions, then installs both SeaBIOS and UEFI
GRUB paths. It refuses to continue until the user types `ERASE`. Firmware
flashing and boot instructions are in [docs/FIRMWARE.md](../docs/FIRMWARE.md).
