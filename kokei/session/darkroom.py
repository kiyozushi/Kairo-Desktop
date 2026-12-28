#!/usr/bin/env python3
"""Kōkei Darkroom • user session only. No password handling."""
from pathlib import Path
import os,sys,shutil,subprocess as sp,tempfile,re,html,json,datetime
from urllib.parse import urlsplit,unquote
home=Path.home()
live=home/'.local/share/kairo-kokei-alpha1'
project=home/'Projects/Kairo-Kokei-Alpha1'
rel='session/darkroom.py'
state=home/'.local/state/kairo-kokei/darkroom'
def theme():
    try:
        sys.path.insert(0,str(live))
        import rolls
        d=rolls.load()
        i=d['index']
        t=rolls.valid(rolls.frames(d)[i])
        path=Path(unquote(urlsplit(t['image']).path))
        return t,i+1,path if path.is_file() else None
    except Exception as exc:
        print('Using plain background:',exc,file=sys.stderr)
        return dict(name='Signal',place='Tokyo',accent='#ff4937',base='#101012',ink='#fff8eb'),1,None

def music():
    try:
        r=sp.run(['playerctl','metadata','--format','{{artist}}  —  {{title}}'],capture_output=True,timeout=1,check=True)
        text=' '.join(r.stdout.decode(errors='replace').split()).strip(' —')
        if text:return '▶   '+(text[:48]+'…' if len(text)>49 else text)
    except (OSError,sp.SubprocessError):pass
    return '▪   STANDBY'

def layout():
    t,n,path=theme()
    return t,path,[
        ('///   KŌKEI    /    DARKROOM',14,0,212,'accent'),
        ('$TIME',100,0,100,'ink'),
        ('DATE',16,0,-4,'ink'),
        ('MEDIA',14,0,-192,'ink'),
        ('ROLL  %02d    /    %02d   %s    +    %s'%((n-1)//6+1,n,t['name'].upper(),t['place'].upper()),13,0,-270,'accent')]
def config():
    t,path,labels=layout()
    def color(k):return 'rgb('+t[k][1:]+')'
    state.mkdir(mode=0o700,parents=True,exist_ok=True)
    bg=''
    if path:
        link=state/('frame'+(path.suffix.lower() if path.suffix.lower() in ['.jpg','.jpeg','.png','.webp'] else '.jpg'))
        try:
            if link.is_symlink():link.unlink()
            link.symlink_to(path)
            bg='path = '+str(link)
        except OSError:pass
    conf=f"""general {{
    hide_cursor = true
}}
background {{
    monitor =
    color = {color('base')}
    {bg}
    blur_passes = 2
    blur_size = 4
    brightness = 0.38
}}
input-field {{
    monitor =
    size = 368, 52
    position = 0, -92
    halign = center
    valign = center
    rounding = 0
    outline_thickness = 2
    outer_color = {color('accent')}
    inner_color = {color('base')}
    font_color = {color('ink')}
    font_family = DotMatrix Mono
    placeholder_text = PASSWORD
    fail_text = TRY AGAIN
    fail_color = rgb(ff6351)
    capslock_color = rgb(ffb345)
    fade_on_empty = false
    dots_center = true
    dots_size = 0.24
}}
"""
    for text,size,x,y,k in labels:
        if text=='DATE': text="cmd[update:10000] LC_ALL=C date '+%a   %d   %b   %Y' | tr '[:lower:]' '[:upper:]'"
        if text=='MEDIA':text='cmd[update:4000] python3 ~/.local/share/kairo-kokei-alpha1/session/darkroom.py --media'
        conf+=f"""label {{
    monitor =
    text = {text}
    font_family = DotMatrix Mono
    font_size = {size}
    color = {color(k)}
    position = {x}, {y}
    halign = center
    valign = center
}}
"""
    return conf

def write(path,data,mode=0o600):
    with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as f:
        f.write(data)
    os.chmod(f.name,mode)
    os.replace(f.name,path)

def lock():
    exe=shutil.which('hyprlock')
    if not exe:sys.exit('Install hyprlock first.')
    target=state/'hyprlock.conf'
    try:
        conf=config()
        write(target,conf.encode())
        result=sp.run([exe,"--config",str(target),"--grace","0"])
        if result.returncode:
            if shutil.which("notify-send"):sp.run(["notify-send","-u","critical","Darkroom","Hyprlock exited with an error. Check your session."])
            sys.exit(result.returncode)
    except Exception as e:
        print('Could not launch Darkroom:',e,file=sys.stderr)
        raise

def preview():
    from PySide6.QtWidgets import QApplication,QLabel,QVBoxLayout,QWidget,QGraphicsBlurEffect
    from PySide6.QtCore import Qt
    from PySide6.QtGui import QFont,QFontDatabase,QPixmap
    app=QApplication([])
    QFontDatabase.addApplicationFont(str(live/'DotMatrixMono-Regular.ttf'))
    t,path,labels=layout()
    win=QWidget()
    win.setWindowTitle('Kōkei Darkroom  /  Preview only — desktop unlocked')
    w,h=1120,630
    win.setFixedSize(w,h)
    win.setStyleSheet('background:'+t['base'])
    if path:
        image=QLabel(win)
        image.setGeometry(-10,-10,w+20,h+20)
        image.setAlignment(Qt.AlignCenter)
        image.setPixmap(QPixmap(str(path)).scaled(w+20,h+20,Qt.KeepAspectRatioByExpanding,Qt.SmoothTransformation))
        effect=QGraphicsBlurEffect();effect.setBlurRadius(7);image.setGraphicsEffect(effect)
    veil=QLabel(win);veil.setGeometry(0,0,w,h);veil.setStyleSheet('background:rgba(0,0,0,158)')
    def label(text,size,y,color,box=False):
        item=QLabel(win)
        item.setTextFormat(Qt.PlainText);item.setText(text)
        font=QFont('DotMatrix Mono');font.setPixelSize(round(size*1.33))
        item.setFont(font);item.setAlignment(Qt.AlignCenter)
        width,height=(368,52) if box else (w,round(size*1.8))
        item.setGeometry((w-width)//2,(h-height)//2-y,width,height)
        item.setStyleSheet('color:'+color+';background:'+ (t['base']+';border:2px solid '+t['accent'] if box else 'transparent'))
    for text,size,x,y,k in labels:
        if text=='$TIME':text=datetime.datetime.now().strftime('%H:%M')
        if text=='DATE':text=datetime.datetime.now().strftime('%a   %d   %b   %Y').upper()
        if text=='MEDIA':text=music()
        label(text,size,y,t[k])
    label('PASSWORD',12,-92,t['ink'],True)
    label('PREVIEW   /   UNLOCKED',9,296,t['ink'])
    win.show()
    return app,win

binding='    Mod+L repeat=false hotkey-overlay-title="Lock • Kōkei Darkroom" { spawn "python3" "'+str(live/rel)+'" "--lock"; }\n'
def install(undo=False,check=False):
    if os.geteuid()==0:sys.exit('Run as your own user.')
    if not (live/'rolls.py').is_file():sys.exit('Kōkei Film Studio installation missing.')
    if not undo and not check and not shutil.which('hyprlock'):sys.exit('Install hyprlock first with sudo pacman -S --needed hyprlock playerctl')
    if not shutil.which('niri'):sys.exit('Niri required for config validation.')
    changes={}
    script=Path(__file__).read_bytes()
    for root in dict.fromkeys([live.resolve(),project.resolve()]):
        cfg=root/'session/config.kdl'
        if root!=live.resolve() and not cfg.exists():continue
        helper=root/rel
        backup=cfg.with_name('config.kdl.before-darkroom')
        if any(p.is_symlink() for p in (cfg,helper,backup)):sys.exit('Preserving symlinks under '+str(root))
        old=cfg.read_text()
        if undo:
            if old.count(binding)!=1 or not helper.exists() or helper.read_bytes()!=script:sys.exit('Preserving changed files in '+str(root))
            edited=old.replace(binding,'',1)
            changes[helper]=None
            if backup.is_file() and backup.read_text()==edited:changes[backup]=None
        else:
            if helper.exists() or backup.exists():sys.exit('Already installed or an existing backup found in '+str(root))
            if re.search(r'(?im)^\s*(mod|super)\+l(?=\s|\{)',old):sys.exit('Super+L is already assigned in '+str(cfg))
            edited,n=re.subn(r'(?m)^[ \t]*binds[ \t]*\{[ \t]*\n',lambda m:m[0]+binding,old)
            if n!=1:sys.exit('Expected one binds section in '+str(cfg))
            changes[backup]=cfg.read_bytes()
            changes[helper]=script
        with tempfile.NamedTemporaryFile(mode='w',dir=cfg.parent,suffix='.kdl') as f:
            f.write(edited);f.flush()
            sp.run(['niri','validate','-c',f.name],check=True)
        changes[cfg]=edited.encode()
    if check:
        print('Niri validation passed. No changes. Hyprlock:',shutil.which('hyprlock') or 'missing')
        return
    before={p:p.read_bytes() if p.exists() else None for p in changes}
    modes={p:p.stat().st_mode & 0o777 if p.exists() else 0o600 for p in changes}
    def apply(items):
        for p,data in items:
            if data is None:p.unlink(missing_ok=True)
            else:write(p,data,modes[p])
    try:apply(changes.items())
    except BaseException:
        apply(reversed(list(before.items())))
        raise
    print('Darkroom shortcut removed.' if undo else 'Darkroom installed. Super+L locks your session. Your desktop is still unlocked.')

if __name__=='__main__':
    args=sys.argv[1:]
    if args==['--preview']:
        app,win=preview();app.exec()
    elif args==['--media']:print(html.escape(music()))
    elif args==['--lock']:lock()
    elif args in ([],['--check'],['--undo']):install(args==['--undo'],args==['--check'])
    else:sys.exit('Options: --check, --preview, --lock, --undo')
