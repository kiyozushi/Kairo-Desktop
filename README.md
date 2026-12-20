<h1 align="center">Kairo Desktop</h1>

<p align="center">
  A scrolling Wayland desktop for Arch Linux and EndeavourOS.<br>
  Built with <strong>Niri</strong> and <strong>Quickshell</strong>.
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#first-login">First login</a> ·
  <a href="#shortcuts">Shortcuts</a> ·
  <a href="#customise">Customise</a> ·
  <a href="#screen-sharing">Screen sharing</a>
</p>

<table>
<tr>
  <td align="center" width="33%"><a href="wallpapers/Kairo-Midnight-1920x1080.png"><img src="wallpapers/Kairo-Midnight-1920x1080.png" alt="Kairo Midnight wallpaper"></a><br><strong>Midnight</strong></td>
  <td align="center" width="33%"><a href="wallpapers/Kairo-Sakura-1920x1080.png"><img src="wallpapers/Kairo-Sakura-1920x1080.png" alt="Kairo Sakura wallpaper"></a><br><strong>Sakura</strong></td>
  <td align="center" width="33%"><a href="wallpapers/Kairo-Aurora-1920x1080.png"><img src="wallpapers/Kairo-Aurora-1920x1080.png" alt="Kairo Aurora wallpaper"></a><br><strong>Aurora</strong></td>
</tr>
<tr>
  <td align="center" width="33%"><a href="wallpapers/Kairo-Eclipse-1920x1080.png"><img src="wallpapers/Kairo-Eclipse-1920x1080.png" alt="Kairo Eclipse wallpaper"></a><br><strong>Eclipse</strong></td>
  <td align="center" width="33%"><a href="wallpapers/Kairo-Frost-1920x1080.png"><img src="wallpapers/Kairo-Frost-1920x1080.png" alt="Kairo Frost wallpaper"></a><br><strong>Frost</strong></td>
  <td align="center" width="33%"><a href="wallpapers/Kairo-Sunset-1920x1080.png"><img src="wallpapers/Kairo-Sunset-1920x1080.png" alt="Kairo Sunset wallpaper"></a><br><strong>Sunset</strong></td>
</tr>
</table>

Right-click the **Kairo logo** to cycle through the six themes, or pick one from **Quick Settings → Themes**. The wallpaper fades into place, the bar changes colour and open Kairo terminals refresh their colours and Fish prompts. Kairo remembers your choice across logins.

## Install

Kairo adds a **separate login session**. You can switch back to your existing desktop at the login screen. Kairo runs its own Kitty, Fish and Fastfetch configuration without replacing your usual dotfiles.

Start on an Arch-based system with `pacman`, systemd, Bash, Python 3, Git and sudo. Run the installer as your regular user.

```sh
git clone https://github.com/kiyozushi/Kairo-Desktop.git
cd Kairo-Desktop
bash install.sh --preview
```

Use **↑ / ↓** to move, **Enter** to select and **Q** to quit. Preview mode lets you explore the menu without installing anything. When you're ready, review [install.sh](install.sh) and run the checks.

```sh
bash install.sh --check
bash install.sh
```

1. Open **Choose theme**. **All themes** keeps your saved choice and defaults to Midnight on a fresh setup. Picking a specific theme sets the starting look. All six are included either way.
2. Select **Install**, review the package list and type `INSTALL` to confirm. The installer requests sudo for missing system packages and the login files.
3. Save your work, log out and select **Kairo Desktop** in your login manager.

<details>
<summary>Where does Kairo put its files?</summary>

| Location | Purpose |
| --- | --- |
| `~/.local/share/kairo-desktop/Kairo-Dotfiles/` | Installed copy of the desktop and wallpapers |
| `~/.config/kairo-desktop/theme.ini` | Saved theme under the default config directory |
| `~/.config/kairo/niri-custom.kdl` | Optional personal Niri settings |
| `/usr/local/bin/kairo-session-<uid>` | Session launcher for your user ID |
| `/usr/share/wayland-sessions/kairo-<uid>.desktop` | Login menu entry |

</details>

## First login

- **Open an app** with a left-click on the Kairo logo or **Super + R**. Niri centres the focused column. Scroll with **Super** held down to switch workspaces.
- **Open Kairo Terminal** with **Super + Q**. The Fish prompt shows your directory, Git branch, active theme and time. Run `kfetch` to refresh the system summary, including RAM and disk usage.
- **Explore the bar** by clicking the clock for the calendar, the status icons for Quick Settings or the bell for notifications.

## Notification centre

Click the bell to open the panel. Kairo generates a private SwayNC configuration
and stylesheet for each session. Your existing SwayNC files stay untouched.
Switching themes recolours the panel and popups without restarting SwayNC.

| Row | Left to right |
| --- | --- |
| 1 | Wi-Fi · Bluetooth · Night light · Mute speakers |
| 2 | Mute microphone · Play or pause · Next theme · Overview |
| 3 | Power menu · App launcher |

Power opens a selection and confirmation dialog. The installer includes Zenity
for this dialog and playerctl for compatible media players. Volume, brightness
and Do Not Disturb sit below the buttons. Device controls need compatible hardware.

If another service already owns desktop notifications at login, Kairo leaves it
running. To check which service is active, run `busctl --user status org.freedesktop.Notifications`.
The Kairo SwayNC command line includes both `--config` and `--style`.

## Shortcuts

| Keys | Action |
| --- | --- |
| **Super + Q** / **Super + B** / **Super + E** | Open Kairo Terminal / browser / Thunar |
| **Super + R** | Toggle the launcher |
| **Super + C** | Close the focused window |
| **Super + A** / **Super + S** | Focus the column to the left / right |
| **Super + Shift + A** / **Super + Shift + S** | Swap windows left / right |
| **Super + Scroll** | Switch workspaces |
| **Super + F** / **Super + Shift + F** | Maximise the column / toggle fullscreen |
| **Alt + Tab** | Toggle the overview |
| **Super + Shift + Arrow** | Focus another monitor |
| **Super + Alt + Arrow** | Move the window to another monitor |
| **Super + Alt + S** | Capture a selected area |
| **Super + Alt + Shift + S** | Capture the screen |
| **Super + Alt + R** | Reload the Niri configuration |

Screenshots go to `~/Pictures/Screenshots/`. See [all keybindings](niri/keybinds.kdl).

## Customise

For personal Niri settings, create `~/.config/kairo/niri-custom.kdl`. Kairo loads it after the bundled settings. This file survives updates.

For changes to the desktop itself, edit the source checkout and run `bash install.sh --update` to refresh the installed copy.

| To change | Start here |
| --- | --- |
| Theme colours and wallpaper transitions | [Theme.qml](quickshell/Theme.qml) |
| Bar and workspace indicator | [Bar.qml](quickshell/Bar.qml) |
| Window placement and movement | [settings.kdl](niri/settings.kdl) · [animations.kdl](niri/animations.kdl) |
| Terminal appearance and prompt | [kitty.conf](kitty/kitty.conf) · [fish_prompt.fish](fish/functions/fish_prompt.fish) |
| System summary | [kairo-fetch.fish](fastfetch/kairo-fetch.fish) · [config.jsonc](fastfetch/config.jsonc) |

> [!NOTE]
> Brightness controls currently target `intel_backlight` and DDC bus `1`. Check your devices with `brightnessctl -l` and `ddcutil detect` before adapting [Brightness.qml](quickshell/Brightness.qml). Network, Bluetooth, audio and power controls depend on services configured on your system.

## Screen sharing

Kairo starts through `niri-session` so the graphical session and screen-sharing portal can start together. Discord screen sharing through **Vesktop** has been tested on EndeavourOS after logging out and back in.

If the share picker never opens, check these services from a Kairo terminal.

```sh
systemctl --user is-active graphical-session.target pipewire.service wireplumber.service xdg-desktop-portal.service
```

With WirePlumber, expect four `active` lines. The installer includes the GNOME desktop portal. Your system needs a working PipeWire session.

**Upgrading an older Kairo login?** Run `bash install.sh --fix-login` once from the checkout, then log out and select Kairo Desktop again. Fresh installs already include the fix.

## Update or remove

To update a clean clone, run these commands from the repository directory. The installer archives the previous installed copy before replacing it.

```sh
git pull --ff-only
bash install.sh --update
```

To remove Kairo, log into another desktop and run the following from the checkout.

```sh
bash install.sh --uninstall
```

This archives the installed copy and removes the Kairo login entry and launcher. Installed packages, preferences and backups remain.
