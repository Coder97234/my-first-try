# my-first-try

## Acer C720 bootable OS

This repository is building a small, interactive x86_64 Linux system for the
Acer C720 Chromebook and virtual machines.

- Target: under 1024 MiB
- RAM target: 512 MiB or less
- Desktop: Openbox, tint2, and PCManFM
- Desktop controls: Wi-Fi, Bluetooth, volume, brightness, display settings, and power menu
- Flatpak: Flathub plus a native GTK3 C720 App Store
- Strict rootfs limit: less than 1,000,000,000 bytes
- Target rootfs: 650-800 MiB
- Boot modes: BIOS and UEFI
- Compatibility: `gcompat`
- Hardware manifest: [drivers/manifest.yml](drivers/manifest.yml)
- C720 boot loader: [drivers/load-c720-drivers.sh](drivers/load-c720-drivers.sh)
- Hardware documentation: [drivers/README.md](drivers/README.md)
- Reproducible build environment: [build/Dockerfile](build/Dockerfile)

## Stage 1

Stage 1 establishes the C720 hardware manifest and Alpine build environment.
It intentionally does not build an ISO yet. The next stage will create the
rootfs, kernel, initramfs, and Openbox session from this environment.

## Stage 2 desktop

The desktop layer uses Openbox, tint2, jgmenu, PCManFM, LXTerminal,
FeatherPad, Badwolf, and an in-house GTK3 Flathub App Store. It includes tray
services for NetworkManager and Blueman, a PipeWire/PulseAudio-compatible
volume mixer, brightness controls, display settings, USB auto-mounting, and
top-row keyboard bindings.

Build a preliminary rootfs and run the strict size validation with:

```sh
./build/run-build.sh
```

The validator rejects an uncompressed rootfs at or above 1,000 MB and reports
whether it is inside the 650-800 MiB target range.

## Build a bootable live ISO

After building the rootfs, run:

```sh
./build/make-c720-iso.sh
```

The hybrid BIOS/UEFI image is written to `output/c720-os.iso`. It starts the
live system with a temporary writable overlay and automatically launches the
desktop session for the `c720` user. Use the "safe graphics" GRUB entry if the
display does not initialize on a test machine.

Press **Ctrl+Shift+Esc** on the desktop to open the Performance Optimizer.
It provides live CPU, memory, storage, and network information; game mode
(which uses the performance CPU governor when supported and disables desktop
compositing); configurable DNS with an automatic-DNS reset; DHCP renewal; and
controls for VPN profiles already configured in NetworkManager. DHCP renewal
may change the local address but does not change the public IP address. A VPN
connection requires a configured VPN profile and service.