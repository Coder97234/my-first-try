# Custom C720 desktop UI

The UI has no third-party desktop panel or menu. Openbox is used only as the
X11 window manager. The GTK3 shell owns the bottom taskbar, Start menu,
desktop canvas, status controls, and transparency through picom.

## Files

- `shell/c720-desktop-shell`: taskbar, Start menu, desktop icon canvas, clock,
  and system status controls.
- `settings/c720-settings`: Wi-Fi, Bluetooth, display, brightness, sound, and
  system information.
- `optimizer/c720-optimizer`: live system monitoring, game mode, CPU
  performance profiles, NetworkManager DNS, DHCP renewal, and configured VPN
  controls. Open it with Ctrl+Shift+Esc.
- `optimizer/c720-optimizer-admin`: narrowly scoped CPU-governor helper used
  by the optimizer through `doas`.
- `store/c720-app-store`: GTK3 wrapper around Flatpak and Flathub.
- `picom.conf`: compositing, transparency, fading, and shadows.

## Launchers

The build installs desktop launchers for Settings and App Store and copies the
executables to `/usr/local/bin`.
