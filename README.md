# Xyvora OS

Xyvora is a bootable Alpine Linux desktop for the Acer C720 Chromebook and
other x86_64 PCs. The live user is logged in automatically, sees a brief purple
**Xyvora** splash, then lands on the desktop. An installer on the live image
can copy the system to internal storage.

## Distribution choice

Alpine Linux 3.25 (musl, OpenRC) is used because its small base and repositories
fit the strict 1 GB uncompressed-rootfs limit with the required desktop,
network, audio, Flatpak, and Chromebook hardware support. The measured rootfs is
966,799,360 bytes, and the estimated idle desktop is about 420 MiB of RAM.

## Desktop

- Bottom taskbar with an **X** app-drawer button, pinned apps, system controls,
  and a clock.
- Searchable app list and desktop shortcuts.
- Browser: NetSurf; terminal: LXTerminal; notepad: Mousepad; plus Files,
  Settings, Performance Optimizer, and the Xyvora App Store.
- Wi-Fi through NetworkManager/iwd with a tray applet; Bluetooth through
  BlueZ/Blueman; audio through PipeWire; brightness and display controls.
- Chromebook keyboard mapping, Cypress touchpad tapping and natural scrolling,
  TLP battery saving, lid-close suspend, and zram swap.
- Five original CC0 wallpapers and a wallpaper picker.
- Normal and safe-graphics GRUB entries for BIOS/UEFI machines and virtual VGA.
- GRUB uses text output for compatibility with the C720's firmware video modes.

The live image is writable during a boot, but its user home and Flatpak apps
are stored in a temporary overlay and are lost when it reboots. An internal
installation stores changes persistently.

## Build a bootable image

Requires Docker and an internet connection. Build the 64-bit root filesystem,
then create the hybrid BIOS/UEFI ISO and raw `.img`:

```sh
./build/run-build.sh
./build/make-c720-iso.sh
```

The 64-bit artifacts are `output/c720-os.iso` and `output/c720-os.img`. For
32-bit-only PCs with legacy BIOS and 32-bit x86 emulators such as copy.sh/v86,
build the x86 variant:

```sh
./build/run-build.sh x86
./build/make-c720-iso.sh x86
```

This creates `output/xyvora-x86.iso` and `output/xyvora-x86.img`. Write the
image to USB, boot it, then choose **Install Xyvora to internal storage** from
the app drawer. The installer asks for the target disk and requires typing
`ERASE` before repartitioning it. Use **Xyvora (safe graphics)** if normal
graphics do not initialize. **Xyvora (startup debug)** shows early boot
commands.

The rootfs validator enforces the strict 1,000,000,000-byte ceiling and checks
the wallpaper and hardware requirements. The ISO build then verifies the live
SquashFS (magic, superblock, and the kernel's compressor/xattr support), the
initramfs modules, and the finished ISO (volume label, BIOS and UEFI El Torito
entries, hybrid GPT, and the SHA-256 of the image read back out of the ISO), so
a truncated or mismatched image fails the build instead of the boot. Re-check an
existing ISO with `make verify-iso`. Build, hardware setup, installation,
resource budgets, the pre-flash checklist, and tests are documented in
[build/README.md](build/README.md). Firmware flashing and boot steps are in
[docs/FIRMWARE.md](docs/FIRMWARE.md).

## Directory tree

```
.
├── Makefile
├── build/          # rootfs assembly, ISO build, validation, installer, wallpapers
├── desktop/        # Openbox autostart, rc.xml, menu.xml, application launchers
├── docs/           # FIRMWARE.md
├── drivers/        # C720 module manifest, probe script, hardware notes
└── ui/             # shell, settings, store, wallpaper, keyboard, touchpad,
                    # modprobe options, power/suspend, optimizer
```

## Hardware and build details

- Acer C720 kernel and module manifest: [drivers/manifest.yml](drivers/manifest.yml)
- C720 module probe: [drivers/load-c720-drivers.sh](drivers/load-c720-drivers.sh)
- Rootfs and live-ISO build scripts: [build/](build/)
- Xyvora desktop shell and apps: [ui/](ui/)
