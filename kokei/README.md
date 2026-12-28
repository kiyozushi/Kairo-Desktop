# Kairo Kōkei

**Alpha 01 — Industrial / Photographic**

A photography-led desktop experience built with Niri and
Quickshell for Arch Linux and EndeavourOS.

Kōkei is the third edition of the Kairo desktop ecosystem,
alongside Kairo Desktop and Kairo Paper.

## Roll 01

| Roll | Location | Accent |
| --- | --- | --- |
| 01 Signal | Tokyo | `#ff4937` |
| 02 Phosphor | Kyoto | `#76edaf` |
| 03 Amber | Ninenzaka | `#ffb345` |
| 04 Carbon | Tokyo | `#dedede` |
| 05 Blueprint | Minamiaoyama | `#78caff` |
| 06 Thermal | Shirakawa | `#ffeccc` |

All six photographic rolls are included.

Custom rolls can be created through Kōkei Studio.
Personal wallpapers and preferences remain separate from
the public release.

## Features

- Photographic wallpaper and palette synchronisation.
- Multi-monitor desktop interface.
- Integrated media playback and system controls.
- Kōkei Studio for personal photographic rolls.
- Contact Sheet for switching between rolls.
- Kōkei Archive.
- Darkroom lock screen.
- Dedicated launcher, notifications and power menu.
- DotMatrix typography.
- Custom Kitty, Fish and Fastfetch configuration.
- Live palette updates across open Kōkei terminals.
- Optional Signal animation for Ly.
- Independent login session.

## Installation

Run the following from the root of the Kairo repository
as your regular user:

```sh
bash install.sh --kokei --preview
bash install.sh --kokei --check
bash install.sh
```

Select Kairo Kōkei in the edition menu.

Choose your starting roll, review the dependency report
and optionally enable the Signal login theme.

Keep another working desktop available while testing
this Alpha release.

The Signal login theme modifies Ly system-wide and is optional.

After installation, save your work, log out and select
Kairo Kōkei in your login manager.

## Shortcuts

| Shortcut | Action |
| --- | --- |
| Super + Q | Kōkei Terminal |
| Super + R | Application launcher |
| Super + C | Close focused window |
| Super + I | Kōkei Studio |
| Super + Space | Contact Sheet |
| Super + V | Kōkei Archive |
| Super + L | Darkroom lock screen |
| Super + N | Notifications |
| Super + Shift + Q | Power menu |
| Super + B | Browser |
| Super + E | File manager |
| Super + T | Audio visualiser |
| Super + Shift + E | Yazi |
| Super + \` (backtick) | Screen recording |
| Alt + Tab | Workspace overview |
| Ctrl + Alt + Delete | Log out |

See [session/config.kdl](session/config.kdl) for the
complete Niri configuration.

## Screen recording · v1.3.1

Press **Super + \` (backtick)** and select a display. **Video only** is the default.
**Desktop audio** also captures the default playback device when a
PulseAudio-compatible server is available. Neither mode requests a microphone.
Press **Esc** to cancel the picker or **Super + \` (backtick)** again to stop recording.
Clips go to `~/Videos/Kōkei/` as timestamped MP4 files. The whole selected
display is recorded, including any visible notifications.

The installer adds wf-recorder, FFmpeg and libpulse. No HakuSpace scripts
are needed for recording. If upgrading from v1.3.0, follow Updating below.
Updates preserve your Niri bindings. If you previously used Super + F11,
it still works. To switch, replace `Mod+F11` with `Mod+grave` on the
screen recording line in `~/.local/share/kairo-kokei-alpha1/session/config.kdl`
after checking that the new shortcut is free.

## Configuration

| Location | Purpose |
| --- | --- |
| `~/.local/share/kairo-kokei-alpha1/` | Desktop runtime |
| `~/.local/share/kairo-kokei-archive/` | Archive component |
| `~/.local/share/kairo-kokei-power/` | Power component |
| `~/.local/share/kairo-kokei-intro/` | Intro component |
| `~/.config/kairo-kokei/` | Saved roll preferences |
| `~/.local/share/kairo-kokei/photos/` | Personal photographs |
| `~/.local/state/kairo-kokei/` | Session state and logs |
| `~/.local/share/kairo-kokei-backups/` | Deployment backups |

Kōkei maintains its own configuration independently of
Kairo Desktop, Kairo Paper and your existing desktop.

## Updating

Log into another desktop before updating Kōkei.

From the repository root:

```sh
bash install.sh --kokei --update
```

The updater stages the components, validates the configuration
and archives the previous installation.

Your existing personal Niri configuration is preserved.

## Uninstalling

Log into another desktop and run:

```sh
bash install.sh --kokei --uninstall
```

Review the removal prompt before continuing.

## Alpha status

Kōkei is experimental software under active development.

Hardware compatibility, graphical sessions and optional
system integrations may vary between installations.

Keep another working desktop available.

## Credits

Photography and font attribution:
[WALLPAPERS.md](WALLPAPERS.md).

DotMatrix Mono is distributed under the
[SIL Open Font License](OFL.txt).

Part of the Kairo ecosystem.
