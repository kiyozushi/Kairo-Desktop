# Kairo Paper · experimental desktop session

An optional Kairo Desktop variant for EndeavourOS and Arch Linux. Keeps Niri, Quickshell, Kairo's app launcher, Fish, Kitty and SwayNC. Desktop design inspired by u/Live-Novel-2240’s [Sharki desktop](https://www.reddit.com/r/unixporn/comments/1ykyqx3/bspwm_sharki/) using bspwm. You do not need bspwm, X11 or Polybar.

## Try it without installing

Open Studio.html in a browser. Try 1366 × 768 or 1920 × 1080, choose fins, bars, dots or numbers, and change the frame, palette, bar, window spacing and terminal. The preview uses sample data. Tiling gaps apply to tiled windows, while the demonstration uses floating windows.

Use **Choose PNG** to preview a local file. Automatic mode samples its colours on your device. Browser resampling may differ slightly from Pillow. This stays on your device. Save paper.json and keep your PNG separately. Wallpaper and optional package choices appear in the suggested commands, not in the JSON. If the browser changes the downloaded name or path, adjust the command.

Extract the ZIP and open a terminal in Kairo-Paper. Run as a regular user. This tests a temporary copy without installing anything.

```fish
bash install.sh --check
```

## Pick the background and install

Six vector designs are rendered separately at 1920 × 1080 and 1366 × 768. Paper chooses a render per monitor. Midnight opens by default. Choose Midnight, Sakura, Aurora, Eclipse, Frost or Sunset from **Quick Settings → Themes → Paper themes**. All six work offline. In Automatic mode the wallpaper drives the palette. Preset and Custom keep your chosen colours.

```fish
bash install.sh --install
```

Use `--paper Sakura` to start with another design. Updates retain the current background unless you explicitly choose one.

### Use your own wallpaper

The six bundled designs are AI-assisted adaptations of the original Kairo set. For a personal image, use **Import PNG** after login or pass a local file during installation.

```fish
bash install.sh --check --wallpaper ~/Pictures/wallpaper.png
bash install.sh --install --wallpaper ~/Pictures/wallpaper.png
```

Use `--solid` for a plain background. Fresh installations use Midnight. Install asks for confirmation and uses sudo for missing system packages and the new per-account launcher and login entry. Cancel before confirming to leave the machine unchanged. Log out and choose **Kairo Paper** from your display manager. Use your normal Kairo Desktop entry to go back. Do not run both sessions at the same time under one account. They share system and user services.

## Full HD terminal

Open Mod+Shift+T on a 1920 × 1080 desktop for a 44% wide by 44% high floating terminal with 15 pt type. The base layout stays 36% by 38% at 11 pt. Proportions are relative to the Niri working area. Use the 1080p float slider in Studio to change the font independently. Cava shifts left to make room.

The launcher checks Niri's focused logical output at launch. Scaling can change that logical size. If no logical rectangle is reported, the current physical mode is used. Unknown outputs use the base layout. Moving a running window does not reapply launch rules. Mod+Q keeps the regular tiled terminal.

## Terminal banner

New Fish sessions display the two-line kairo paper wordmark by default. Fastfetch colours the first word with your accent and the second with ink. Type kfetch to repeat it. In Studio, open Windows & terminal and choose Pixel shark if preferred. Old profiles default to the wordmark. Use the original installer folder from this updated ZIP for updates.

## Keys

| Input | Result |
| --- | --- |
| Mod+R or click K | Kairo application launcher |
| Right-click K | Cycle Paper wallpapers followed by saved themes. Change colour modes in Quick Settings. |
| Mod+E | Thunar file manager |
| Mod+Q | Tiled terminal |
| Mod+Shift+T | Floating terminal with the two-tone kairo paper ASCII banner |
| Mod+Shift+V | Floating Cava audio visualiser, if available |
| Mod+Shift+E | Floating Yazi terminal file manager, if available |
| Click volume or scroll it | Mute or change output volume |
| Scroll the sun readout | Change the supported monitor's brightness |
| Click the clock, status group or bell | Calendar, quick settings or notification centre |

The floating windows open on demand. Position and size depend on Niri and the display. Use --cava and/or --yazi with --install or --update to request missing extras. Already installed tools are detected when staging. Both flags are optional. Mod+R always uses the Kairo launcher.

## Customise and maintain

Open **Quick Settings → Themes → Custom themes → Import PNG** to select a PNG up to 32 MiB and 40 megapixels. Paper saves a local copy for both monitors. Portraits are fitted on the left below the bar with ImageMagick. The original stays intact.

Use **Save current…** to name a wallpaper and its colour settings. Selecting its thumbnail restores that combination. Saved themes live in ~/.local/share/kairo-paper/themes/ outside the installation. Saving the same name with the same image updates its settings. The default workspace indicators follow the six Paper designs and use fins for personal images. Dots, numbers and bars remain available in Studio.

### Frame a saved theme

Select a saved thumbnail under **Quick Settings → Themes → Custom themes**. The controls appear above the gallery.

- **Position** moves a landscape wallpaper up to 25% left or right. Negative values move it left.
- **Zoom** ranges from 75% to 150%. Release the slider to apply it.
- **Reset** restores the current image’s position and 100% zoom. Your icon stays selected.
- **Replace PNG** keeps the gallery slot and icon, then resets framing for the new image.
- **Workspace icon** offers Fins, Celestial, Crescent, Blossom, Sparkles, Eclipse, Crystal and Sunset. **Auto** restores the configured workspace style.

Select a saved theme and click **+ Add icon** beside **Workspace icon**. Choose a still PNG up to 8 MiB and 4096 × 4096. Paper applies it immediately. Open Themes again to reuse it below the built-in icons. A simple transparent design works best at bar size. Paper keeps a small copy in `~/.local/share/kairo-paper/icons/` so the original can move.

Each saved theme remembers its own settings. Try setting one to 90% and Celestial, switch to another theme, then switch back.

### Colour modes

Use Paper’s picker to trigger colour changes. External wallpaper commands bypass it.

- **Automatic** is the fresh-install default. Paper samples the image locally, gives colourful regions more weight, and chooses a light or dark surface. A solid background, transparent image or neutral wallpaper falls back to Kairo Midnight.
- **Presets** start with Midnight, followed by Petal, Lilac, Seafoam, Ink, Frost and Honey. Choose one to keep its colours when the image changes.
- **Custom** restores your five saved colours. Use **Edit custom colours…** to enter hex values or use the colour pickers in Studio and export your profile. Modes preserve the custom palette. Older profiles without a mode open as Custom.

The bar, launcher, calendar, Paper SwayNC, Niri borders and shadows, Kitty, Fish, Fastfetch and Cava use the shared palette. Open applications may need a restart. Other applications keep their own themes. The installer adds python-pillow for sampling. Use --theme Automatic to explicitly return to automatic mode.

From a different session, run the following inside the extracted source folder. Updates preserve the installed profile and image unless you pass replacements. Use --theme Custom to switch back to the custom accent at next login.

```fish
bash install.sh --update --profile ~/Downloads/paper.json --theme Custom
```

- Installed files and archived versions live in ~/.local/share/kairo-paper/
- Theme selection and custom colours live in ~/.local/share/kairo-paper/Kairo-Dotfiles/paper.json
- Optional personal Niri overrides live in ~/.config/kairo-paper/niri-custom.kdl
- Paper creates /usr/local/bin/kairo-paper-session-UID and /usr/share/wayland-sessions/kairo-paper-UID.desktop, with your numeric UID.
- The source tree is an installer template. Do not launch its raw niri/config.kdl or shell.qml directly. The installer rewrites paths in the staged copy.
- Brightness still uses the original laptop's intel_backlight and DDC bus 1. Verify hardware mappings on other machines before using the controls.
- Use bash install.sh --uninstall outside Paper to archive Paper and remove its login files. Packages and preferences remain.
