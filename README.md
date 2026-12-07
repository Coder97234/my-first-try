# Xyvora OS

Xyvora is a bootable live Linux desktop for the Acer C720 Chromebook and x86 PCs.
It boots straight into a ready-to-use desktop—there is no
installer or setup wizard. The live user is logged in automatically, sees a
brief purple **Xyvora** splash, then lands on the desktop.

## Desktop

- Bottom taskbar with an **X** app-drawer button, pinned apps, system controls,
  and a clock.
- Searchable app list and desktop shortcuts.
- Browser: Badwolf; terminal: LXTerminal; notepad: Mousepad; plus Files,
  Settings, Performance Optimizer, and the Xyvora App Store.
- Wi-Fi through NetworkManager and iwd; Bluetooth through BlueZ; audio through
  PipeWire; brightness and display controls.
- Normal and safe-graphics GRUB entries for BIOS/UEFI machines and virtual VGA.

This is a live image: the system is writable during a boot, but installed
Flatpak apps and files in the live user's home are stored in the temporary
session overlay and are lost when the machine reboots. Flathub installs are
per-user and the store can be retried after connecting to the internet.

## Build a bootable image

Requires Docker. Build and validate the 64-bit root filesystem, then create
the hybrid BIOS/UEFI ISO and raw `.img`:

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

This creates `output/xyvora-x86.iso` and `output/xyvora-x86.img`. Attach an ISO
as CD media or an `.img` as a hard disk/USB-style device. The default boot entry
starts automatically after four seconds; choose **Xyvora (safe graphics)** if
the video adapter does not initialize normally. **Xyvora (startup debug)**
prints early live-boot commands to the display before starting the desktop.

The rootfs validator enforces a strict 1,000,000,000-byte ceiling and reports
the 650–800 MiB target range. Generated images stay in the ignored `output/`
directory.

## Hardware and build details

- Acer C720 kernel and module manifest: [drivers/manifest.yml](drivers/manifest.yml)
- C720 module probe: [drivers/load-c720-drivers.sh](drivers/load-c720-drivers.sh)
- Rootfs and live-ISO build scripts: [build/](build/)
- Xyvora desktop shell and apps: [ui/](ui/)
