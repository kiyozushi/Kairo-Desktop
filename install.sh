#!/usr/bin/env bash
# Kairo Desktop · Arch Linux and EndeavourOS
# bash install.sh [--preview | --check | --install | --update | --uninstall] [--theme NAME]
set -euo pipefail
if (( EUID == 0 )); then
    echo "Run as your regular user. The installer calls sudo only where needed." >&2
    exit 1
fi
# Kairo Kōkei direct installer and Python bootstrap.
if [[ ${1:-} == --kokei ]]; then
    shift
    export KAIRO_DIRECT_KOKEI=1

    if [[ ! -x /usr/bin/python3 ]]; then
        if [[ ! -x /usr/bin/pacman ]]; then
            echo "Kōkei requires Arch Linux or EndeavourOS." >&2
            exit 1
        fi

        echo "Python is missing. Installing the required runtime..."
        sudo /usr/bin/pacman -S --needed python
    fi
elif [[ ! -x /usr/bin/python3 ]]; then
    echo 'Install Python first with sudo pacman -S --needed python' >&2
    exit 1
fi
if [[ ${1:-} == --paper ]]; then
    shift
    exec /usr/bin/bash "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/paper/install.sh" "$@"
fi

if [[ ${1:-} == --desktop ]]; then
    shift
    export KAIRO_DIRECT_DESKTOP=1
fi

exec /usr/bin/python3 -I -u /dev/fd/3 "$(dirname "$(realpath "${BASH_SOURCE[0]}")")" "$@" 3<<'PYTHON'
import argparse, datetime, os, re, shutil, subprocess, sys, tempfile
import select, termios, tty as terminal
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path

parser = argparse.ArgumentParser(prog="bash install.sh",description="Kairo Desktop · interactive setup, or read-only checks when piped")
actions = parser.add_mutually_exclusive_group()
actions.add_argument("--check", action="store_true", help="stage and check a temporary copy only")
actions.add_argument("--install", action="store_true", help="install missing packages, desktop files and login entry")
actions.add_argument("--uninstall", action="store_true", help="archive this installation and remove its login entry")
actions.add_argument("--update",action="store_true",help="archive and refresh the installed copy from this checkout")
actions.add_argument("--preview",action="store_true", help="interactive demo with all write actions disabled")
actions.add_argument("--share-now",action="store_true",help="test screencasting in the original Kairo login until logout")
actions.add_argument("--fix-login",action="store_true",help="upgrade the original launcher only, with backup")
parser.add_argument("--theme",type=str.capitalize,choices="All Midnight Sakura Aurora Eclipse Frost Sunset".split(), help="All keeps your saved starting theme and includes all six palettes")
args = parser.parse_args(sys.argv[2:])
src = Path(sys.argv[1])
home = Path.home()
uid = os.getuid()
base = home / ".local/share/kairo-desktop"
live = base / "Kairo-Dotfiles"
marker = ".kairo-install"
tag = f"kairo-desktop-v1-{uid}\n"
launcher = Path(f"/usr/local/bin/kairo-session-{uid}")
desktop = Path(f"/usr/share/wayland-sessions/kairo-{uid}.desktop")
packages = """niri quickshell awww fish kitty fastfetch thunar gvfs tumbler
noto-fonts ttf-nerd-fonts-symbols-mono cantarell-fonts swaync playerctl zenity brightnessctl
ddcutil gammastep upower git procps-ng gawk ncurses xdg-utils gtk3
xdg-desktop-portal-gtk xdg-desktop-portal-gnome""".split()
themes = "Midnight Sakura Aurora Eclipse Frost Sunset".split()
files = """fastfetch/config.jsonc fastfetch/kairo-fetch.fish fish/config.fish scripts/kairo-notify.py
fish/functions/fish_prompt.fish fish/functions/kairo_terminal_colors.fish
fish/functions/kairo_theme.fish kitty/kitty.conf scripts/kairo-terminal
niri/animations.kdl niri/autostart.kdl niri/config.kdl niri/keybinds.kdl
niri/rules.kdl niri/settings.kdl quickshell/Bar.qml quickshell/KairoMark.qml
quickshell/Theme.qml quickshell/shell.qml quickshell/QuickSettings.qml
quickshell/CalendarPanel.qml quickshell/Brightness.qml quickshell/Island.qml
quickshell/Launcher.qml quickshell/Notifications.qml quickshell/QuickAction.qml
quickshell/QuickCaption.qml quickshell/QuickTile.qml quickshell/SliderControl.qml
quickshell/Sound.qml quickshell/StatusIndicators.qml""".split()
# No user-supplied paths are executed by the display manager as root.
old_wrapper = f'''#!/usr/bin/bash
set -eu
[[ $UID == {uid} ]] || {{ echo "This Kairo session belongs to another account." >&2; exit 1; }}
cfg="$HOME/.local/share/kairo-desktop/Kairo-Dotfiles/niri/config.kdl"
[[ -r "$cfg" ]] || exit 1
export XDG_CURRENT_DESKTOP=niri
export XDG_SESSION_DESKTOP=niri
exec /usr/bin/niri --session --config "$cfg"
'''
wrapper = old_wrapper.split("exec /usr/bin/niri --session")[0]+'''# Kairo only. The stock niri-session starts niri.service and its graphical target.
[[ -x /usr/bin/niri-session ]] || exit 1
/usr/bin/niri validate --config "$cfg"
previous=$(systemctl --user show-environment | grep '^NIRI_CONFIG=' || true)
restore_config() {
    if systemctl --user show-environment | grep -Fxq "NIRI_CONFIG=$cfg"; then
        if [[ -n "$previous" ]]; then
            systemctl --user set-environment "$previous"
        else
            systemctl --user unset-environment NIRI_CONFIG
        fi
    fi
}
trap restore_config EXIT
export NIRI_CONFIG="$cfg"
/usr/bin/niri-session
'''
entry = f"""[Desktop Entry]
Name=Kairo Desktop
Comment=Kairo Desktop on Niri
Type=Application
Exec={launcher}
TryExec={launcher}
"""
system = {launcher:(wrapper,"755"),desktop:(entry,"644")}
startup = '''#!/usr/bin/env bash
set -eu
root="$HOME/.local/share/kairo-desktop/Kairo-Dotfiles"
if ! awww query >/dev/null 2>&1; then
    awww-daemon &
    for ((i=0; i<60; i++)); do
        awww query >/dev/null 2>&1 && break
        sleep 0.1
    done
fi
if ! busctl --user list --acquired --no-legend | grep -q '^org[.]freedesktop[.]Notifications '; then
    export KAIRO_NOTIFY_DIR
    if KAIRO_NOTIFY_DIR=$(mktemp -d "${XDG_RUNTIME_DIR:?}/kairo-notify.XXXXXX") &&
       python3 "$root/scripts/kairo-notify.py"; then
        swaync --config "$KAIRO_NOTIFY_DIR/config.json" --style "$KAIRO_NOTIFY_DIR/style.css" &
        export KAIRO_NOTIFY_PID=$!
        export KAIRO_NOTIFY_SCRIPT="$root/scripts/kairo-notify.py"
    else
        echo "Could not prepare Kairo notifications" >&2
    fi
fi
exec qs -p "$root/quickshell"
'''

# Installer colours are read from the checkout. The fallback lets the preview
# run on its own (for example, straight from the Downloads directory).
fallback = {
    "Midnight": ("a78bfa","67e8f9","14141f","343349"),
    "Sakura":   ("fd99b0","fde7cf","23151e","49303e"),
    "Aurora":   ("02f896","85fcf6","0e201c","25463b"),
    "Eclipse":  ("fb0025","cccfd7","201216","49252e"),
    "Frost":    ("80d1fe","ebf4fe","101c2e","29445e"),
    "Sunset":   ("fd7b00","f92778","241423","503041"),
}

def read_palettes():
    path = src/"quickshell/Theme.qml"
    if not path.is_file():
        return fallback
    try:
        qml = path.read_text()
    except (OSError, UnicodeError):
        return fallback
    palettes = {}
    for obj in re.findall(r"\{([^{}]*)\}",qml):
        fields = dict(re.findall(r'\b(name|accent2?|surface|line)\s*:\s*"([^"]+)"',obj))
        name = fields.get("name")
        colors = tuple(fields.get(key,"").lstrip("#") for key in ("accent","accent2","surface","line"))
        if name in themes and all(re.fullmatch("[0-9a-fA-F]{6}",c) for c in colors):
            palettes[name] = colors
    return palettes if set(palettes)==set(themes) else fallback

palettes = read_palettes()
tty = sys.stdout.isatty() and os.environ.get("TERM")!="dumb"
interactive = tty and sys.stdin.isatty()
use_color = tty and "NO_COLOR" not in os.environ
white, muted, ok, warn = "f4f4f5","b6b4ca","79e6b1","ffc580"
chosen = None if args.theme=="All" else args.theme
preview = args.preview

def tone(text, hexcolor, strong=False, bg=None):
    if not use_color: return str(text)
    if hexcolor == white:
        style = "1;39" if strong else "39"
        return f"\033[{style}m{text}\033[0m"
    if hexcolor == muted:
        return f"\033[39m{text}\033[0m"
    rgb = lambda c: ";".join(str(n) for n in bytes.fromhex(c))
    style = ("1;" if strong else "") + "38;2;" + rgb(hexcolor)
    if bg: style += ";48;2;" + rgb(bg)
    return f"\033[{style}m{text}\033[0m"

def saved_label():
    config=os.getenv("XDG_CONFIG_HOME") or str(home/".config")
    path=Path(config)/"kairo-desktop/theme.ini"
    try:
        if path.is_file():
            found=re.search(r"(?m)^theme=(\w+)$",path.read_text())
            if found and found[1] in themes: return "Keep "+found[1]
        else: return "Default Midnight"
    except (OSError,UnicodeError): pass
    return "Keep current"

def colors():
    return palettes[chosen or "Midnight"]

def visible(text):
    return len(re.sub(r"\033\[[0-9;]*m","",text))

def size():
    return shutil.get_terminal_size((80,26))

def width():
    return max(10,min(68,size().columns-4))

def emit(text=""):
    print(" " * max(0,(size().columns-width())//2) + text)

def pair(left,right,room):
    gap = room-visible(left)-visible(right)
    return left+" "*gap+right if gap>0 else left

def rule():
    a,_,_,line=colors()
    emit(tone("─"*width(),line if use_color else a))

def header(title):
    a,b,_,line=colors()
    if tty and size().lines>=22 and width()>=46:
        if os.getenv("KITTY_WINDOW_ID") and use_color:
            # Only the wordmark uses Kitty text sizing. No palette changes.
            emit(tone("\033]66;s=3;kairo.\a",a,True))
            emit("")
            emit(" "*(width()-len(title))+tone(title,b))
        else:
            for i,row in enumerate(("█ ▄▀  ▄▀█  █  █▀█  █▀█   ",
                                    "█▀▄   █▀█  █  █▀▄  █▄█  ●")):
                emit(pair(tone(row,a,True),tone(title if i else "",b),width()))
    else:
        emit(pair(tone("kairo.",a,True),tone(title,b),width()))
    rule()

def prompt(text):
    a,b,_,_=colors()
    return input(" "*max(0,(size().columns-width())//2)+tone(text+"  ",muted)+tone("❯ ",b,True)).strip()

def box(rows):
    a,b,_,line=colors()
    room=width()-4
    if room<24:
        for label,_ in rows: emit(label)
        return
    emit(tone("╭"+"─"*(width()-2)+"╮",a))
    for left,right in rows:
        value=pair(left,right,room)
        emit(tone("│ ",a)+value+" "*max(0,room-visible(value))+tone(" │",a))
    emit(tone("╰"+"─"*(width()-2)+"╯",a))

def progress(done,total,task):
    a,b,_,line=colors()
    count=max(5,min(21,width()-len(task)-11))
    completed=done*count//total
    meter=tone("━"*completed,a)+tone("─"*(count-completed),muted)
    emit(meter+tone(f" {round(done*100/total):3d}%  ",b)+tone(task,white))

def keypress():
    """Read a single selection, including normal and application cursor keys."""
    fd=sys.stdin.fileno()
    saved=termios.tcgetattr(fd)
    try:
        terminal.setcbreak(fd,termios.TCSANOW)
        key=os.read(fd,1)
        if key==b"\x1b":
            # An isolated Escape goes back. Consume an entire CSI/SS3 sequence
            # so modifier digits can never select a menu item.
            if not select.select([fd],[],[],0.09)[0]: return "back"
            if os.read(fd,1) not in (b"[",b"O"): return ""
            for _ in range(32):
                if not select.select([fd],[],[],0.09)[0]: return ""
                part=os.read(fd,1)
                if b"@"<=part<=b"~":
                    return {b"A":"up",b"B":"down",b"H":"home",b"F":"end"}.get(part,"")
            return ""
        if key in (b"",b"\x04"): return "quit"
        if key in (b"\r",b"\n"): return "enter"
        return key.decode("ascii","ignore").lower()
    finally:
        termios.tcsetattr(fd,termios.TCSANOW,saved)

def nav(position,key,count):
    if key in ("up","k"): return (position-1)%count
    if key in ("down","j"): return (position+1)%count
    if key=="home": return 0
    if key=="end": return count-1
    return position

def option(index,label,focused,ink):
    marker=tone("❯ ",ink,True) if focused else "  "
    return marker+tone(index,ink,True)+"  "+tone(label,ink if focused else white,focused)

def show_editions(position):
    a,b,_,line=colors()
    header("installer  /  select edition")
    emit(tone("Choose your Kairo experience",white,True))
    emit()

    editions=[
        ("1","Kairo Desktop","Modern / Dynamic"),
        ("2","Kairo Paper","Retro / Expressive"),
        ("3","Kairo Kōkei","Industrial / Photographic"),
        ("Q","Exit","")
    ]

    rows=[]
    for index,(number,label,hint) in enumerate(editions):
        ink="ff4937" if index==2 else ("df9da9" if index==1 else a)
        rows.append((
            option(number,label,index==position,ink),
            tone(hint,ink if index==position else muted)
        ))

    box(rows)
    emit()
    emit(tone("All three editions can coexist.",muted))
    emit(tone("Each has its own login session.",muted))
    emit()
    emit(tone("↑ ↓ Move    Enter Select    Q Exit",muted))


def edition_menu():
    position=0
    print("\033[?1049h\033[?25l",end="",flush=True)
    try:
        while True:
            paint(show_editions,position)
            key=keypress()

            if key in ("q","quit","back","0"):
                return None

            if key in ("1","2","3"):
                position=int(key)-1
                continue

            if key=="enter":
                return ("desktop","paper","kokei",None)[position]

            position=nav(position,key,4)
    finally:
        print("\033[?25h\033[?1049l",end="",flush=True)

def show_menu(position):
    a,b,_,line=colors()
    installed=present(live)
    header("desktop  /  "+("preview" if preview else "setup"))
    emit(pair(tone("Kairo Desktop",white,True),tone("Installed" if installed else "New installation",muted),width()))
    if preview: emit(tone("Preview only · no changes",b,True))
    if palettes is fallback: emit(tone("Built-in theme previews",warn))
    if size().lines>=22: emit()
    data=[("1","Check system","read only"),
          ("2","Choose theme",chosen or "All themes"),
          ("3","Install","already installed" if installed else "new session"),
          ("4","Update","from this folder" if installed else "requires install"),
          ("5","Uninstall","archive files"),
          ("Q","Exit","")]
    rows=[]
    for i,(number,label,hint) in enumerate(data):
        rows.append((option(number,label,i==position,a),tone(hint,b if i in (position,1) else muted,i==position)))
    box(rows)
    if size().lines>=22: emit()
    dots=" ".join(tone("●",c) for c in (line,a,b,muted,white))
    helptext="↑ ↓  Move    Enter  Select    Q  Exit" if width()>=48 else "↑↓ Move  Enter Select  Q Exit"
    emit(pair(tone(helptext,muted),dots,width()))

def show_themes(position,options,original,keep):
    header("desktop  /  themes")
    names=["All themes"]+themes
    rows=[]
    for index,name in enumerate(names):
        if index:
            a,b,s,l=palettes[name]
            sample=" ".join(tone("●",c) for c in (l,a,b,muted,white))
            if width()>=45: sample+="   "+tone("#"+a,b)
        else:
            a,b,_,_=colors()
            sample=" ".join(tone("●",palettes[t][0]) for t in themes)
        label=option(str(index),name,position==index,a)
        if options[index]==original: label+=tone("  ✓",b,True)
        rows.append((label,sample))
    box(rows)
    a,b,s,_=colors()
    if width()>=36:
        right=(chosen or "All themes").lower()+" │ "+datetime.datetime.now().strftime("%H:%M")+" "
        emit(tone(" kairo.".ljust(width()-len(right)),a,True,s)+tone(right,b,False,s))
    if not chosen:
        emit(tone("All six included · "+keep,b,True))
    else:
        emit(tone("Start with "+chosen+" · all six included",b,True))
    emit(tone("↑ ↓  Preview    Enter  Choose    A  All    Esc  Back" if width()>=52 else "↑↓ Move  Enter Pick  A All  Esc Back",muted))

def choose():
    global chosen
    original=chosen
    options=[None]+themes
    position=options.index(chosen)
    keep=saved_label()
    while True:
        chosen=options[position]
        paint(show_themes,position,options,original,keep)
        key=keypress()
        if key in ("q","b","back","quit"):
            chosen=original
            return
        if key=="enter": return
        if key=="a": position=0
        elif key in ("0","1","2","3","4","5","6"): position=int(key)
        else: position=nav(position,key,len(options))

# Navigation screens are rendered in memory. Normal arrow movement changes
# just the two highlighted rows. Do not clear the terminal between keypresses.
last_screen=None

def paint(draw,*args):
    global last_screen
    if not interactive:
        draw(*args)
        return
    bounds=size()
    buffer=StringIO()
    with redirect_stdout(buffer):
        draw(*args)
    rows=buffer.getvalue().splitlines()[:bounds.lines]
    old_size,old=last_screen or (None,[])
    refresh=old_size!=bounds
    updates=[]
    if refresh:
        # Initial draw, resize or return from unstructured command output.
        updates.append("\033[H\033[J")
    large=bool(rows and "\033]66;" in rows[0])
    for i in range(max(len(rows),0 if refresh else len(old))):
        text=rows[i] if i<len(rows) else ""
        if not refresh and i<len(old) and text==old[i]:
            continue
        if large and i==1:
            # Kitty's logo spans the first three terminal rows.
            continue
        if large and i==2:
            # Position the title directly so padding cannot erase the logo.
            label=text.lstrip(" ")
            col=len(text)-len(label)+1
            start=max(1,(bounds.columns-width())//2+19)
            updates.append(f"\033[3;{start}H\033[K\033[3;{col}H"+label)
        else:
            updates.append(f"\033[{i+1};1H"+text+"\033[K")
    if updates:
        # Group changes into one write. Kitty can present them together.
        sys.stdout.write("\033[?2026h"+"".join(updates)+"\033[?2026l")
        sys.stdout.flush()
    last_screen=(bounds,rows)

def report_page():
    global last_screen
    last_screen=None
    print("\033[H\033[J",end="")

def simulate(action):
    header("preview  /  "+action)
    emit(tone("Simulation · no changes",warn,True))
    if action=="uninstall":
        steps=["Check ownership","Remove login entry","Archive Kairo files"]
    else:
        steps=["Check files","Check packages","Validate configuration","Stage desktop","Register session"]
    for i,step in enumerate(steps,1):
        progress(i,len(steps),step)
    if action!="uninstall":
        emit("Themes · All six")
        emit("Startup · "+(chosen or saved_label()))
    emit("Preview complete. No files or packages changed.")

def menu():
    # Read single keys only on navigation screens. Restore normal input for
    # the review, confirmations and package manager.
    position=0
    actions=["check","themes","install","update","uninstall","exit"]
    if interactive: print("\033[?1049h\033[?25l",end="")
    try:
        while True:
            paint(show_menu,position)
            if not interactive: return None
            key=keypress()
            if key in ("q","quit","back","0"): return None
            if key in ("1","2","3","4","5"):
                position=int(key)-1
                continue
            if key!="enter":
                position=nav(position,key,len(actions))
                continue
            action=actions[position]
            if action=="exit": return None
            if action=="themes":
                choose()
                continue
            if preview or action=="check":
                report_page()
                try:
                    if action=="check": transaction("check")
                    else: simulate(action)
                except (SystemExit,OSError,subprocess.CalledProcessError) as err:
                    print(tone(str(err),warn))
                emit(tone("Enter to return",muted))
                while keypress() not in ("enter","back","q","quit"): pass
                continue
            if action=="install" and present(live):
                report_page()
                emit("Already installed. Choose Update. Enter to return")
                keypress()
                continue
            if action=="update" and not present(live):
                report_page()
                emit("Install Kairo first. Enter to return")
                keypress()
                continue
            return action
    finally:
        if interactive: print("\033[?1049l\033[?25h",end="")

def prepare_choice(qml):
    # A fresh token lets Quickshell use the choice on its first successful
    # wallpaper load only. The installer never edits the live preference file.
    if not chosen: return qml
    if palettes is fallback: stop("Cannot verify all six QML palettes. Review Theme.qml before choosing a theme.")
    token=os.urandom(12).hex()
    restore=r'(?m)^(\s*)const savedTheme\s*=\s*preferences\.value\("theme",\s*"Midnight"\)'
    code=(f'const savedTheme = preferences.value("kairoInstallChoice", "") === "{token}"'
          f' ? preferences.value("theme", "Midnight") : "{chosen}"')
    qml,n=re.subn(restore,lambda m:m[1]+code,qml)
    if n!=1 or qml.count("preferences.sync()")!=1:
        stop("Theme.qml has changed. Choose Keep saved theme or review its startup logic.")
    return qml.replace("preferences.sync()",f'preferences.setValue("kairoInstallChoice", "{token}")\n                preferences.sync()')


def stop(msg):
    raise SystemExit("Kairo · "+msg)

def present(path):
    return path.exists() or path.is_symlink()

def run(*cmd):
    subprocess.run(cmd, check=True)

def check_ownership():
    if base.is_symlink() or live.is_symlink():
        stop("Refusing to follow a symlink at the Kairo install location.")
    if present(live):
        stamp = live / marker
        if not stamp.is_file() or stamp.is_symlink() or stamp.read_text() != tag:
            stop(f"Unmanaged directory, leaving untouched: {live}")
    for path,(body,_) in system.items():
        if present(path) and (path.is_symlink() or not path.is_file() or
                              path.stat().st_uid != 0 or path.read_text() not in ((body,old_wrapper) if path==launcher else (body,))):
            stop(f"Existing or edited system file, leaving untouched: {path}")

def archive():
    path = base / datetime.datetime.now().strftime("backup-%Y%m%d-%H%M%S-%f")
    live.rename(path)
    print("Preserved previous copy at",path)
    return path

def make_stage(stage):
    missing = []
    for rel in files:
        p = src / rel
        if not p.is_file() or p.is_symlink() or not p.resolve().is_relative_to(src):
            missing.append(rel)
    art = {}
    for theme in themes:
        name = f"Kairo-{theme}-1920x1080.png"
        for directory in (src/"wallpapers",src/"Wallpapers",home/"Pictures/Wallpapers"):
            p = directory/name
            if p.is_file():
                with p.open("rb") as f:
                    if f.read(8) == b"\x89PNG\r\n\x1a\n":
                        art[name]=p
                        break
        else:
            missing.append("wallpapers/"+name)
    if missing:
        stop("Missing or invalid source files:\n  "+"\n  ".join(missing))
    print(tone(f"  ✓  {len(files)} runtime files and {len(art)} wallpapers",ok))
    stage.mkdir()
    (stage/marker).write_text(tag)
    (stage/"wallpapers").mkdir()
    for name,path in art.items():
        shutil.copyfile(path,stage/"wallpapers"/name)
    # Only adapt the private copy. Preserve the user's own config and repository.
    suffix = "/.local/share/kairo-desktop/Kairo-Dotfiles"
    for rel in files:
        dest=stage/rel
        dest.parent.mkdir(parents=True,exist_ok=True)
        s=(src/rel).read_text()
        if rel=="niri/autostart.kdl":
            lines=[line for line in s.splitlines() if line.strip() and not line.lstrip().startswith("//")]
            if len(lines)!=1 or not re.match(r'^\s*spawn-at-startup\s+"qs"\s+"-p"',lines[0]):
                stop("Unrecognised niri/autostart.kdl. Review additional startup commands before installing.")
            s='spawn-at-startup "sh" "-c" "exec \\"$HOME'+suffix+'/scripts/kairo-start\\""\n'
        if rel=="niri/keybinds.kdl":
            s=s.replace('spawn "kitty";', 'spawn "sh" "-c" "exec \\"$HOME'+suffix+'/scripts/kairo-terminal\\"";')
            if "scripts/kairo-terminal" not in s:
                stop("Check Mod+Q in niri/keybinds.kdl. Kairo terminal binding missing.")
            if not re.search(r'(?im)^\s*Mod\+E(?=\s|\{)',s):
                s,n=re.subn(r'(?m)^\s*binds\s*\{', 'binds {\n    Mod+E repeat=false hotkey-overlay-title="Open Thunar" { spawn "thunar"; }',s,count=1)
                if not n: stop("Could not find the Niri binds block.")
                print("Added Mod+E for Thunar to the staged copy.")
            else:
                print("Preserving existing Mod+E binding.")
            s=s.replace('qs ipc -p $HOME/Projects/Kairo-Dotfiles/quickshell ', 'qs ipc -p \\"$HOME'+suffix+'/quickshell\\" ')
        if rel=="quickshell/Theme.qml":
            s=prepare_choice(s)
            s=s.replace(".*Kairo-Dotfiles/fish/config[.]fish", ".*[.]local/share/kairo-desktop/Kairo-Dotfiles/fish/config[.]fish")
        if rel=="quickshell/Bar.qml" and "KairoMark" not in s:
            stop("Bar.qml is missing KairoMark. Save the updated bar first.")
        if rel.endswith(".qml"):
            s=s.replace("/Pictures/Wallpapers/Kairo-", suffix+"/wallpapers/Kairo-")
        s=s.replace("$HOME/Projects/Kairo-Dotfiles","$HOME"+suffix)
        s=s.replace("~/Projects/Kairo-Dotfiles","~"+suffix)
        active="\n".join(row for row in s.splitlines() if not row.lstrip().startswith(("//","#")))
        if re.search(r'/home/[^/\s]+/|Projects/Kairo-Dotfiles|\bhakuspace\b',active,re.I):
            stop(f"Unresolved developer path or HakuSpace reference in {rel}. Review this file first.")
        dest.write_text(s)
    (stage/"scripts/kairo-start").write_text(startup)
    for name in ("kairo-start","kairo-terminal"):
        (stage/"scripts"/name).chmod(0o755)
    if "intel_backlight" in (stage/"quickshell/Brightness.qml").read_text():
        print("Note: brightness controls still target your laptop and external monitor.")
    if "pkill" in (stage/"quickshell/Theme.qml").read_text():
        if not re.search(r'--on-signal\s+USR1\b',(stage/"fish/config.fish").read_text()):
            stop("The Fish theme signal handler is missing.")
        if "[.]local/share/kairo-desktop/" not in (stage/"quickshell/Theme.qml").read_text():
            stop("Review the installed Fish signal matcher before deploying.")

def validate(stage,write):
    for name in ("kairo-start","kairo-terminal"):
        run("bash","-n",stage/"scripts"/name)
    import json
    with tempfile.TemporaryDirectory() as runtime:
        subprocess.run([sys.executable, stage/"scripts/kairo-notify.py"],
                       env=dict(os.environ, KAIRO_NOTIFY_DIR=runtime), check=True)
        widgets=json.loads((Path(runtime)/"config.json").read_text())["widget-config"]
        if len(widgets["buttons-grid"]["actions"])!=8 or not (Path(runtime)/"style.css").stat().st_size:
            stop("Incomplete notification layout.")
    if shutil.which("fish"):
        for path in stage.rglob("*.fish"):
            run("fish","--no-config","-n",path)
    elif write: stop("Fish missing after installation.")
    else: print("Skipped Fish syntax check (fish unavailable).")
    if shutil.which("niri"):
        run("niri","validate","--config",stage/"niri/config.kdl")
    elif write: stop("Niri missing after installation.")
    else: print("Skipped KDL validation (niri unavailable).")
    print(tone("  ✓  All available checks passed",ok))

def dependencies():
    if not shutil.which("pacman"):
        print(tone("  ?  pacman unavailable. Packages could not be checked.",warn))
        return packages
    result=subprocess.run(["pacman","-T",*packages],capture_output=True,text=True)
    if result.returncode not in (0,127):
        stop("Could not query package dependencies. "+result.stderr.strip())
    missing=result.stdout.split()
    if not set(missing).issubset(packages) or (result.returncode and not missing):
        stop("Unrecognised package query result.")
    print(tone(f"  ✓  {len(packages)-len(missing)} of {len(packages)} dependencies present",ok if not missing else muted))
    if missing:
        print(tone("  +  Needed · "+" ".join(missing),warn))
    return missing

def migrate_login():
    """Upgrade only our exact v1 launcher, leaving the desktop entry unchanged."""
    check_ownership()
    if not present(live) or not present(launcher) or not present(desktop):
        stop("An existing Kairo installation and login entry are required.")
    if launcher.read_text()==wrapper:
        print("Kairo already uses niri-session.")
        return
    if not os.access("/usr/bin/niri-session",os.X_OK):
        stop("The packaged /usr/bin/niri-session is missing.")
    run("niri","validate","--config",live/"niri/config.kdl")
    with tempfile.TemporaryDirectory(prefix="kairo-login-") as tmp:
        new=Path(tmp)/"launcher"
        new.write_text(wrapper)
        run("bash","-n",new)
        print("Upgrade only",launcher,"for the next Kairo login.")
        if prompt("Type REPAIR to continue")!="REPAIR": stop("Cancelled.")
        check_ownership()
        if launcher.read_text()!=old_wrapper: stop("Launcher changed. Stopping.")
        backup=base/("previous-launcher-"+datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
        backup.write_text(old_wrapper)
        print("Previous launcher saved in",backup)
        staging=launcher.with_name(".kairo-new-"+os.urandom(10).hex())
        run("sudo","/usr/bin/install","-m","755","--",new,staging)
        run("sudo","/usr/bin/mv","-T","--",staging,launcher)
        print("Login launcher updated. It takes effect next time you log into Kairo.")

def share_now():
    """Keep the target needed only while the current Niri IPC connection lasts."""
    check_ownership()
    socket=os.getenv("NIRI_SOCKET","")
    if not present(live) or not socket or not Path(socket).is_socket() or os.getenv("XDG_CURRENT_DESKTOP")!="niri":
        stop("Run this in the installed Kairo session.")
    # Check that this socket belongs to Kairo's currently running direct launcher.
    cfg=os.fsencode(live/"niri/config.kdl")
    import socket as unix, struct
    with unix.socket(unix.AF_UNIX,unix.SOCK_STREAM) as client:
        client.settimeout(2)
        client.connect(socket)
        pid,owner,_=struct.unpack("3i",client.getsockopt(unix.SOL_SOCKET,unix.SO_PEERCRED,12))
    argv=Path(f"/proc/{pid}/cmdline").read_bytes().split(b"\0")
    matches=owner==uid and Path(os.fsdecode(argv[0])).name=="niri" and cfg in argv
    if not matches:
        stop("Could not verify the original Kairo session. No services changed. Check the active Niri login session.")
    user=["systemctl","--user"]
    def active(unit):
        return subprocess.run([*user,"is-active","--quiet",unit]).returncode==0
    print("This will restart your desktop portal. Finish any other screen shares first.")
    if prompt("Type TEST to continue")!="TEST": stop("Cancelled.")
    if not active("graphical-session.target"):
        run("systemd-run","--user","--collect","--unit=kairo-share-session",
            "--property=BindsTo=graphical-session.target","--property=Before=graphical-session.target",
            "--property=StandardOutput=null","--setenv=NIRI_SOCKET="+socket,
            "/usr/bin/niri","msg","event-stream")
    run(*user,"is-active","graphical-session.target")
    run(*user,"start","xdg-desktop-portal-gnome.service")
    run(*user,"restart","xdg-desktop-portal.service")
    for field in ("version","AvailableSourceTypes"):
        result=subprocess.check_output(["busctl","--user","--timeout=8s","get-property",
            "org.freedesktop.portal.Desktop","/org/freedesktop/portal/desktop",
            "org.freedesktop.portal.ScreenCast",field],text=True).strip()
        print(field,result)
        if not re.fullmatch(r"u [1-9][0-9]*",result):
            stop("No usable ScreenCast response. Check the user portal logs.")
    print("ScreenCast advertises sources. Reopen Vesktop and test Share Screen.")


def transaction(action):
    write=action in ("install","update")
    if preview and action!="check":
        stop("Preview cannot install, update or remove files.")
    if action=="install" and present(live):
        action="update"
    header("desktop  /  "+action)
    print("  Files   ",live)
    print("  Session ",launcher)
    print("  Login   ",desktop)
    check_ownership()
    if action!="check" and (live in src.parents or live==src):
        stop("Run this action from the source checkout.")
    if action=="uninstall":
        if not present(live) and not any(present(p) for p in system):
            print("No Kairo installation found.")
            return
        progress(1,3,"Ownership checked")
        print("Packages, preferences and backups will stay. Use another session for removal.")
        if prompt("Type REMOVE to archive and uninstall")!="REMOVE": stop("Cancelled.")
        check_ownership()
        for p in reversed(system):
            if present(p): run("sudo","/usr/bin/rm","--",p)
        progress(2,3,"Login files removed")
        if present(live): archive()
        progress(3,3,"Uninstalled")
        print("Kairo preferences, packages and backups retained.")
        return
    if write and present(launcher) and launcher.read_text()==old_wrapper:
        stop("Run bash install.sh --fix-login before updating this installation.")
    if action=="update" and not present(live):
        stop("No installed copy. Choose Install first.")
    if write and (not Path("/etc/arch-release").exists() or not shutil.which("pacman")):
        stop("Installation requires an Arch-based system with pacman.")
    total=6 if write else 4
    active=chosen or saved_label()
    print("  Themes   All six included")
    print("  Startup ",active)
    if chosen:
        print("  Applies at first Kairo login, then uses the shared Kairo theme preference.")
    with tempfile.TemporaryDirectory(prefix="kairo-check-") as tmp:
        tmp=Path(tmp)
        stage=tmp/"Kairo-Dotfiles"
        make_stage(stage)
        progress(1,total,"Files and wallpapers")
        for path,(body,_) in system.items():
            (tmp/path.name).write_text(body)
        run("bash","-n",tmp/launcher.name)
        if shutil.which("desktop-file-validate"):
            run("desktop-file-validate",tmp/desktop.name)
        else:
            print(tone("  ·  desktop-file-validate unavailable. Skipped entry validation.",muted))
        progress(2,total,"Session files prepared")
        missing=dependencies()
        progress(3,total,"Dependency report")
        if write:
            print("The source checkout stays in place. Missing packages are system-wide.")
            if action=="update":
                print("The existing installed copy will be archived. This uses your local checkout.")
            word=action.upper()
            if prompt("Type "+word+" to continue")!=word: stop("Cancelled.")
            if missing: run("sudo","/usr/bin/pacman","-S","--needed",*missing)
        validate(stage,write)
        progress(4,total,"Configuration review")
        if not write:
            print(tone("Preview only. No install or package changes.",colors()[1],True))
            return
        base.mkdir(mode=0o700,parents=True,exist_ok=True)
        with tempfile.TemporaryDirectory(dir=base,prefix=".new-") as temp:
            candidate=Path(temp)/live.name
            shutil.copytree(stage,candidate)
            check_ownership()
            if (action=="update")!=present(live):
                stop("Installation state changed during setup. Check again.")
            progress(5,total,"Private copy ready")
            backup=archive() if present(live) else None
            created=[]
            try:
                candidate.rename(live)
                for path,(_,mode) in system.items():
                    if not present(path):
                        run("sudo","/usr/bin/install","-D","-m",mode,"--",tmp/path.name,path)
                        created.append(path)
            except (Exception,KeyboardInterrupt):
                if present(live): live.rename(Path(temp)/"failed")
                if backup: backup.rename(live)
                for path in reversed(created):
                    if path.is_file() and path.read_text()==system[path][0]:
                        run("sudo","/usr/bin/rm","--",path)
                raise
    progress(total,total,"Session registered")
    box([(tone("Kairo Desktop",ok,True),"Updated" if action=="update" else "Installed"),
         ("Themes","All six"),
         ("Starting theme",tone(chosen or saved_label(),colors()[1])),
         ("Packages requested",str(len(missing))),
         ("Previous copy","Archived" if backup else "None")])
    print("Choose Kairo Desktop at login. Mod+Q opens the terminal.")
    print("Host networking, sound, Bluetooth and power services are reused.")
    print("Graphical login and hardware still need a live test.")

try:
    if os.getenv("KAIRO_DIRECT_KOKEI"):
        if args.theme or args.share_now or args.fix_login:
            parser.error("Unsupported Kokei option.")

        action = next((key for key in ("check", "install", "update", "uninstall") if getattr(args, key)), None)

        if action == "check" or (action is None and not interactive and not preview):
            sys.exit(subprocess.call(["bash", str(src/"kokei/install.sh"), "--check"]))

        if action in ("install", "update"):
            sys.exit(subprocess.call([sys.executable, str(src/"kokei/transaction.py"), action]))

        if action == "uninstall":
            sys.exit(subprocess.call([sys.executable, str(src/"kokei/uninstall.py")]))

        exec(compile(
            (src/"kokei/installer_ui.py").read_text(),
            "installer_ui.py", "exec"
        ), globals())
        kokei_menu()
        sys.exit(0)

    if args.share_now or args.fix_login:
        if args.theme: parser.error("Theme selection does not apply to repair.")
        if args.fix_login: migrate_login()
        else: share_now()
        sys.exit(0)
    if args.uninstall and args.theme: parser.error("--theme does not apply to uninstall")
    action=next((key for key in ("check","install","update","uninstall") if getattr(args,key)),None)
    if action is None:
        if interactive and not os.getenv("KAIRO_DIRECT_DESKTOP"):
            edition=edition_menu()

            if edition is None:
                sys.exit(0)

            if edition=="kokei":
                exec(compile(
                    (src/"kokei/installer_ui.py").read_text(),
                    "installer_ui.py", "exec"
                ), globals())
                kokei_menu()
                sys.exit(0)

            if edition=="paper":
                os.execv("/usr/bin/bash",[
                    "bash",str(src/"paper/install.sh")
                ]+(["--preview"] if preview else []))

            last_screen=None

        action=menu() if interactive or preview else "check"
    if action: transaction(action)
except (OSError,subprocess.CalledProcessError,EOFError,KeyboardInterrupt) as exc:
    stop(str(exc) or "Interrupted.")
PYTHON
