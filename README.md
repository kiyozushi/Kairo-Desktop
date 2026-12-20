# Kairo Desktop

A Niri and Quickshell desktop for Arch Linux and EndeavourOS. Kairo includes a
themed Kitty terminal, a Fish prompt, Fastfetch, a launcher and six wallpapers.

## Getting started

Use a regular user account with Python 3, Git, sudo, pacman and systemd.
Review the installer and preview the menu before installing.

```sh
git clone https://github.com/kiyozushi/Kairo-Desktop.git
cd Kairo-Desktop
bash install.sh --preview
bash install.sh --check
bash install.sh
```

Choose **Install** and review the package list. The installer adds a per-user
launcher in `/usr/local/bin` and a login entry in `/usr/share/wayland-sessions`.
Choose **Kairo Desktop** at login. Kairo stores a private copy in
`~/.local/share/kairo-desktop/Kairo-Dotfiles`. Edit personal Niri overrides in
`~/.config/kairo/niri-custom.kdl`. The theme preference is in
`~/.config/kairo-desktop/theme.ini` by default.

## Controls

| Shortcut | Action |
| --- | --- |
| Super + Q | Open Kairo Terminal |
| Super + R | Open launcher |
| Super + E | Open file manager |
| Super + Mouse Wheel | Switch workspace |
| Super + C | Close window |
| Right-click Kairo logo | Cycle themes |

Workspace transitions use a damped spring. Kairo uses the packaged
`niri-session` to bring up the graphical session target for screen sharing.
PipeWire, a working session manager and the GNOME desktop portal are required.
On an older Kairo login, run `bash install.sh --fix-login` once and sign back in.
The temporary `--share-now` option restarts the desktop portal on legacy sessions.

## Updates and removal

From this checkout, pull changes with `git pull --ff-only` and run
`bash install.sh --update`. To remove Kairo from a different desktop session,
run `bash install.sh --uninstall`. Backups, installed packages and preferences remain.

Hardware support is experimental. Check `quickshell/Brightness.qml` for your
backlight device and DDC bus before using brightness controls. Network, audio,
power and Bluetooth controls use services already configured on the host.
