# Acer C720 Xyvora build and installation

This repository builds Xyvora, an x86_64 Alpine Linux live system for the Acer
C720 (Peppy, Haswell Celeron 2955U). It uses OpenRC, Xorg, Openbox, and a small
GTK3 desktop shell. The build scripts and package manifests are in this
directory; hardware configuration and the installer are copied into the image.

## Distribution choice

1. Alpine Linux 3.23 uses musl and OpenRC and has a small base system.
2. Its x86_64 repositories provide the kernel, desktop, network, audio, and
   Chromebook hardware packages used here.
3. The measured uncompressed installed root filesystem is 966,799,360 bytes,
   below the strict 1,000,000,000-byte limit.

The package lists are in `packages-rootfs.txt` and `packages-build.txt`.
Package names were checked against the Alpine v3.23 main and community
repositories, and the complete rootfs package install succeeded. Repository
package revisions are not individually locked, so later builds can contain
updated packages; this is a reproducible procedure, not a byte-for-byte
reproducible image.

## Build and write the live image

Requirements: x86_64 Linux, Docker with permission to run privileged
containers, and an internet connection. From the repository root:

```sh
./build/run-build.sh
./build/make-c720-iso.sh
```

The ISO is `output/c720-os.iso`; `output/c720-os.img` is a byte-for-byte copy
of the same hybrid ISO for raw-disk writers. To write it, first identify the
USB device carefully:

```sh
lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS
```

Unmount any mounted partitions on that USB device, then use its whole-disk
device path (not a partition path). This erases the selected device:

```sh
sudo dd if=output/c720-os.iso of=/dev/sdX bs=4M status=progress conv=fsync
sync
```

Replace `/dev/sdX` with the whole USB device identified above. Do not copy
this command unchanged. Boot the USB in UEFI or legacy BIOS mode. Use
**Xyvora (safe graphics)** if the normal display entry fails; the normal GRUB
entry uses text output to avoid the C720's “no suitable video mode” failure.
**Xyvora (startup debug)** prints early boot diagnostics.

An optional 32-bit image for legacy-BIOS PCs and x86 emulators can be built
with:

```sh
./build/run-build.sh x86
./build/make-c720-iso.sh x86
```

Its files are `output/xyvora-x86.iso` and `output/xyvora-x86.img`. The Acer
C720 itself requires the x86_64 image.

## Install to the C720's internal storage

**Back up all data first. The installer repartitions and erases the selected
disk.** The C720 has 16 GB internal storage, which exceeds the installer's
8 GB minimum.

1. Boot the live USB and open the app drawer.
2. Select **Install Xyvora to internal storage**.
3. Confirm the whole internal disk device, such as `/dev/mmcblk0`, not a
   partition such as `/dev/mmcblk0p1`.
4. Type `ERASE` when prompted, then wait for the installer to finish.
5. Remove the USB and reboot.

The installer creates a GPT BIOS-boot partition, a 512 MiB EFI System
partition, and an ext4 root partition. It installs both legacy-BIOS and
removable-media UEFI GRUB boot paths and writes a persistent `/etc/fstab`.
It does not configure disk encryption, a separate swap partition, or dual
boot. It refuses to use the currently mounted live USB and any disk with
mounted partitions.

### Firmware options

The C720 can boot this image through MrChromebox UEFI firmware or SeaBIOS.
Firmware operations can brick a device or erase its data; confirm the exact
board and follow the current instructions from
[MrChromebox](https://mrchromebox.tech/). The C720 is known as **Peppy**.

**MrChromebox UEFI (recommended):**

1. Confirm the board is Peppy and review MrChromebox's current supported
   devices, firmware, write-protect, and recovery instructions.
2. Back up ChromeOS data and firmware. Disable hardware write protection only
   as directed for the C720; the required method depends on board revision.
3. In ChromeOS Developer Mode, open a shell and run the firmware utility using
   the instructions at [MrChromebox Firmware Utility Script](https://docs.mrchromebox.tech/docs/fwscript.html).
   Select the Full ROM UEFI option only after reviewing its warnings.
4. Disable Secure Boot if enabled, insert the Xyvora USB, and select its UEFI
   boot entry.

**SeaBIOS / legacy boot:**

1. Enable ChromeOS Developer Mode using Google's current C720 instructions.
   This removes local data and reduces ChromeOS security protections.
2. If the device offers Legacy Boot, enable it. At the developer warning
   screen, press `Ctrl+L`, then select the USB.
3. The installer writes a BIOS GRUB boot path for the internal disk.

Legacy boot availability depends on the device's existing firmware and
firmware version. If `Ctrl+L` is unavailable, use supported MrChromebox UEFI
firmware instead. Do not use instructions for a different Chromebook board.

## C720 hardware configuration

- **Wi-Fi:** the AR9462 uses the in-kernel `ath9k` module and NetworkManager
  with the iwd backend. `nm-applet` and `stalonetray` provide the tray control.
- **Bluetooth:** BlueZ and Blueman use `ath3k`/`btusb`. Firmware files
  `ath3k-1.fw.zst` and `ar3k/*.dfu.zst` come from the selected Alpine firmware
  packages; the kernel supports Zstandard-compressed firmware loading.
- **Keyboard:** Search/Caps Lock maps to Super; the top row maps back, forward,
  refresh, fullscreen, app drawer, brightness, and volume actions.
- **Touchpad:** Xorg's libinput configuration enables tap-to-click, natural
  scrolling, and disable-while-typing. Palm rejection is applied when the
  touchpad reports the contact data libinput needs.
- **Display and boot:** GRUB uses `terminal_output console` and
  `gfxpayload=text`; the kernel uses `i915.modeset=1`. The safe-graphics entry
  uses `nomodeset`.
- **Suspend and battery:** `mem_sleep_default=deep` requests deep ACPI sleep;
  acpid handles lid-close suspend and TLP applies its power settings.
- **Audio:** PipeWire, WirePlumber, the PulseAudio compatibility service, and
  `pavucontrol` provide audio and volume control.
- **Swap:** OpenRC starts `zram-init` with one 1 GiB zstd-compressed swap
  device. The configured capacity is not preallocated physical RAM.

See `../drivers/manifest.yml`, `../drivers/README.md`, and
`../ui/README.md` for the hardware manifest and desktop component details.

## Desktop, store, and browser

The X11 session uses Openbox, a GTK3 shell, a taskbar/app drawer, and
`c720-settings` for display, network, Bluetooth, sound, keyboard, power, and
appearance controls. Mousepad is the notepad. `c720-wallpaper` selects five
original CC0 PPM wallpapers (3,456,075 bytes total, under 5 MB).

Flatpak is installed with the system Flathub remote already registered.
`c720-app-store` is a small GTK3 frontend (11,973 bytes of application code)
for user-scoped Flatpak installs. It adds no separate toolkit dependency
beyond the GTK/Python packages already required by the desktop. Its own
additional runtime memory is expected to be roughly 20–40 MiB while open;
the application code itself is tiny. Flatpak runtimes and applications
installed later by the user are outside the base-rootfs size budget and can
consume substantial additional storage and RAM.

**Browser choice: NetSurf.** Approximate Linux desktop resident-memory ranges
for one ordinary page are shown below as planning estimates, not measurements
on this image; pages, media, builds, and caches change usage considerably.

| Browser | Approximate one-page RSS | Trade-off |
|---|---:|---|
| NetSurf | 60–150 MiB | Smallest footprint; limited JavaScript and compatibility with modern sites |
| Falkon | 250–500 MiB | QtWebEngine/Chromium stack is much heavier |
| Epiphany (GNOME Web) | 300–600 MiB | WebKitGTK and GNOME integration add memory and package cost |
| Firefox ESR | 350–700 MiB | Broad compatibility, but highest expected cost here |

NetSurf is selected to leave the most memory for the C720's 2–4 GB hardware
and other applications. A site may still exceed these estimates or fail due
to NetSurf's web-platform limitations.

## Resource budgets

### Installed uncompressed root filesystem

Measured with `du -sk` on the successful x86_64 rootfs. The limit is decimal
1,000,000,000 bytes (not 1 GiB). The subdirectory rows are rounded and include
the kernel, modules, applications, and firmware in their respective parent
directories; the component list is a breakdown, not a second package budget.

| Component | Approximate size | Included items |
|---|---:|---|
| `/usr` | 733.4 MiB | Desktop and applications, Mesa/LLVM graphics libraries, fonts, wallpapers |
| `/lib` | 141.5 MiB | About 133.6 MiB of kernel modules and about 5.9 MiB of firmware |
| `/boot` | 39.7 MiB | Kernel and 19.3 MB installed-system initramfs |
| Other root directories | 7.4 MiB | `/etc`, `/bin`, `/sbin`, `/var`, `/home`, `/root`, etc. |
| **Total uncompressed rootfs** | **922.0 MiB / 966,799,360 bytes** | **33,200,640 bytes below the strict cap** |

This build is below the requested ceiling but has only about 33.2 MB of
decimal headroom. Avoid adding packages without rebuilding and running
`./build/validate-c720-rootfs.sh`. The ISO compresses the rootfs separately;
its size is not the installed-rootfs budget.

### Idle memory after login

These are conservative planning allowances for an idle X11 desktop without a
browser, settings window, or Flatpak application open. **They have not been
measured on a physical C720**, and RSS is affected by kernel, driver, and
display state. Shared-library RSS can make per-process estimates overlap.

| Component | Planning allowance |
|---|---:|
| Kernel, OpenRC, and base session | 125 MiB |
| Xorg, Openbox, shell, taskbar, and compositor | 125 MiB |
| NetworkManager/iwd, Bluetooth, policy, and tray | 85 MiB |
| PipeWire and WirePlumber | 40 MiB |
| dbus, acpid, TLP, zram, and remaining services | 45 MiB |
| **Estimated idle total** | **420 MiB** |
| **Target** | **under 512 MiB** |

This leaves an estimated 92 MiB before the target, not a guarantee of
measured usage. Check on the actual C720 using `free -h` and `ps -eo
pid,comm,rss --sort=-rss | head`. Browser and Flatpak app memory is additional.

## Test checklist

Run these checks on the actual C720 after installation; a successful image
build does not prove that the physical device works.

- [ ] Boot the USB in the chosen UEFI or legacy mode. Confirm GRUB is readable
  and does not report “no suitable video mode.”
- [ ] Confirm Wi-Fi hardware and driver with `lspci -k`; scan/connect using
  NetworkManager or the tray applet.
- [ ] Pair a Bluetooth device in Blueman; confirm the adapter is powered and
  firmware loads (`dmesg | grep -iE 'ath3k|bluetooth|firmware'`).
- [ ] Play audio and adjust volume with the taskbar/pavucontrol; inspect
  `wpctl status`.
- [ ] Test Search/Super, brightness, volume, back/forward, and refresh keys.
- [ ] Test tap-to-click, two-finger/natural scrolling, and typing suppression.
- [ ] Close the lid, wait, reopen, and check display, Wi-Fi, touchpad, and audio
  after resume. Also test **Suspend** from Settings.
- [ ] Confirm zram with `swapon --show` and `zramctl`.
- [ ] On an installed system with network access, install one small Flatpak:

  ```sh
  flatpak --user install flathub org.gnome.Calculator
  ```

- [ ] Reboot and confirm the installed system and user data persist.

## Known limitations and verification status

- The rootfs package installation and validator passed at 966,799,360 bytes;
  package names were checked against Alpine v3.23 indexes. The generated
  wallpapers total 3,456,075 bytes.
- The image's GRUB configuration uses text output to address the reported
  video-mode error, but the fix has not been tested on the user's physical
  Acer C720.
- ISO generation/boot, internal-disk installation, Wi-Fi/Bluetooth, audio,
  suspend/resume, and the 512 MiB idle-RAM target still require hardware or
  end-to-end testing.
- The rootfs is close to its size cap; Alpine repository updates can change
  its size because exact package revisions are not locked.
- NetSurf does not support every modern web application. There is no GNOME,
  KDE Plasma, Wayland session, encryption setup, or dual-boot installer.
- The live session uses a temporary overlay. User files and Flatpak apps made
  during a live boot are lost at reboot; install to internal storage for
  persistence.
- The MrChromebox and ChromeOS firmware procedures are external, board- and
  revision-dependent, and carry data-loss or device-recovery risks. Follow
  their current official instructions rather than a generic flash guide.
