# C720 firmware and boot instructions

The Acer C720 is the Chromebook board **Peppy** (Haswell Celeron 2955U). It
boots a standard hybrid BIOS/UEFI ISO in two ways: MrChromebox UEFI full ROM
(recommended) or the stock SeaBIOS legacy payload. Both paths are covered here.
Firmware work can brick the device or erase data; read the warnings and back up
first. Do not follow instructions for a different Chromebook board.

## 0. Before you start

1. Confirm the board is **Peppy**: on the ChromeOS recovery screen or in
   `chrome://system` the board name is `PEPPY`.
2. Back up ChromeOS data. Enabling Developer Mode and flashing firmware wipe
   local data.
3. Have a ChromeOS recovery USB ready in case you need to recover.
4. Know the write-protect screw location: remove the bottom panel (12 visible
   screws plus one under the warranty sticker), separate the plastic from the
   back, and remove the motherboard screw labelled **#7** in the annotated C720
   innards picture. Reinstall it before flashing back to stock.

## Option A: MrChromebox UEFI full ROM (recommended)

This replaces the firmware with a UEFI build and removes ChromeOS boot
restrictions. It is the most reliable way to boot the installed system and the
live USB.

1. Enable Developer Mode: hold `Esc + Refresh` and press Power to enter
   recovery, press `Ctrl+D`, confirm, and wait for the wipe and reboot.
2. Starting with ChromeOS R117 the firmware script must run from a VT2
   terminal, not crosh and not Crostini. At the login screen press
   `Ctrl+Alt+F2` (the Forward key), log in as `chronos` (no password).
3. Download and run the script as a **normal user** (do not `sudo su` first):
   ```sh
   cd; curl -LOf https://mrchromebox.tech/firmware-util.sh && sudo bash firmware-util.sh
   ```
   If the certificate check fails, add `-k`: `curl -LOfk`.
4. Choose **Install/Update UEFI (Full ROM) firmware**. Read the warnings. The
   script automatically preserves the serial number, region, and other
   device-specific data. Write protection must be disabled for this option; the
   script shows the current state.
5. After flashing, reboot. The UEFI firmware boot menu is reached with the
   UEFI boot hotkey (usually `Esc`, `F12`, or the firmware's boot menu key).
   Disable Secure Boot if you enabled it, then insert the Xyvora USB and select
   its UEFI boot entry.
6. The C720 is past Google's Automatic Update Expiration date, so the script
   blocks RW_LEGACY updates and stock restoration for it. UEFI Full ROM remains
   fully supported; use it.

## Option B: SeaBIOS legacy boot (stock or RW_LEGACY)

Use this if you prefer to keep ChromeOS firmware. Haswell Chromebooks mostly
ship with a functional SeaBIOS legacy payload.

1. Enable Developer Mode as above.
2. In a VT2 terminal as `chronos`, become root and enable legacy boot:
   ```sh
   sudo su -
   crossystem dev_boot_legacy=1
   ```
3. Reboot. At the white developer warning screen press `Ctrl+L`, then select the
   USB device from the SeaBIOS boot menu.
4. The installed system has a BIOS GRUB path in the 4 MiB GPT BIOS-boot
   partition, so after installing you can also boot the internal disk with
   `Ctrl+L`.
5. Optional: to make SeaBIOS the default, disable write protection and set the
   GBB flags with `set_gbb_flags.sh 0x489`. MrChromebox's script can do this for
   you. Without it, a fully discharged or disconnected battery can clear
   `dev_boot_legacy`.

## Install Xyvora to the internal 16 GB eMMC

1. Boot the live USB (UEFI or `Ctrl+L`).
2. Open the app drawer and choose **Install Xyvora to internal storage**.
3. Enter the whole internal disk, `/dev/mmcblk0` (never a partition).
4. Type `ERASE` when prompted. The installer creates a 4 MiB BIOS-boot
   partition, a 512 MiB EFI System partition, and an ext4 root partition, then
   installs both BIOS and removable-media UEFI GRUB paths.
5. Remove the USB and reboot. The installed system is persistent; the live
   session is not.

## Recovery

- To restore ChromeOS, boot a ChromeOS recovery USB (`Esc + Refresh + Power`,
  then follow the recovery prompt).
- To restore stock firmware with MrChromebox, run the same firmware utility and
  choose **Restore Stock Firmware** (blocked on EOL devices, so a hardware
  flashrom/SOIC clip may be required instead).
- Keep a copy of the firmware backup the script offers on external storage
  before you reboot after flashing.
