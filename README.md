# Xyvora OS

Xyvora is a bootable live Linux desktop for the Acer C720 Chromebook and x86_64
virtual machines. It boots straight into a ready-to-use desktop—there is no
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

## Build a bootable ISO

Requires Docker. Build and validate the root filesystem, then create the
hybrid BIOS/UEFI ISO:

```sh
./build/run-build.sh
./build/make-c720-iso.sh
```

The final image is `output/c720-os.iso` (the boot menu and desktop are branded
Xyvora). In a VM or browser-based PC emulator, attach the ISO as boot media and
choose **Xyvora (live desktop)**. The default entry starts automatically after
four seconds; choose **Xyvora (safe graphics)** if the virtual or physical video
adapter does not initialize normally.

The rootfs validator enforces a strict 1,000,000,000-byte ceiling and reports
the 650–800 MiB target range. Generated images stay in the ignored `output/`
directory.

## Hardware and build details

- Acer C720 kernel and module manifest: [drivers/manifest.yml](drivers/manifest.yml)
- C720 module probe: [drivers/load-c720-drivers.sh](drivers/load-c720-drivers.sh)
- Rootfs and live-ISO build scripts: [build/](build/)
- Xyvora desktop shell and apps: [ui/](ui/)
