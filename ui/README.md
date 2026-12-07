# Xyvora desktop

Openbox provides the X11 window manager; the GTK3 Xyvora shell draws the
branded desktop, bottom taskbar, searchable app drawer, and startup splash. The
app drawer uses an **X** button instead of a Windows logo. The live system
automatically starts the desktop after login and includes an internal-disk
installer.

## Files

- `shell/c720-desktop-shell`: desktop shortcuts, X taskbar button, pinned
  launchers, searchable list of installed desktop apps, clock, and the brief
  purple Xyvora splash.
- `settings/c720-settings`: Wi-Fi, Bluetooth, display, sound, keyboard, power,
  appearance, and system information.
- `optimizer/c720-optimizer`: live system monitoring, game mode, CPU
  performance profiles, NetworkManager DNS, DHCP renewal, and configured VPN
  controls. Open it with Ctrl+Shift+Esc.
- `optimizer/c720-optimizer-admin`: narrowly scoped CPU-governor helper used
  by the optimizer through `doas`.
- `store/c720-app-store`: asynchronous GTK3 Flathub store using user-scoped
  Flatpak installs.
- `wallpaper/c720-wallpaper`: picker for five generated CC0 PPM backgrounds.
- `keyboard/c720-keyboard-map`: Search-to-Super and Chromebook top-row mapping.
- `xorg/40-cyapa-touchpad.conf`: libinput tap, natural-scroll, and typing
  suppression settings; libinput applies palm rejection automatically where
  the touchpad reports the necessary contact data.
- `modprobe/c720-ath9k.conf`: AR9462 Bluetooth coexistence and power options.
- `modprobe/c720-alsa.conf`: C720 ALC283 analog-output and internal-mic options.
- `power/`: TLP, zram, the `c720-suspend` S3 wrapper, ACPI wakeup filtering,
  suspend action, and lid-close support.
- `picom.conf`: conservative XRender compositing settings for hardware and
  virtual VGA.

The live overlay is temporary. User files and Flatpak applications are lost
when the live machine is rebooted; an internal installation is persistent.
