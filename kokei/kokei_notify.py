"""Kōkei session notification controller. Never writes ~/.config/swaync."""
import fcntl, os, json, subprocess as sp, sys, time, tempfile
from pathlib import Path
from rolls import environment
base=Path.home()/'.local/state/kairo-kokei'
folder=base/'notifications'
config=folder/'config.json'
style=folder/'style.css'
pidfile=folder/'pid'
log=base/'notifications.log'
settings={
 'ignore-gtk-theme':True,'positionX':'right','positionY':'top','layer':'overlay',
 'control-center-layer':'overlay','layer-shell':True,'cssPriority':'user',
 'control-center-margin-top':14,'control-center-margin-right':14,'control-center-margin-bottom':14,
 'control-center-width':404,'control-center-height':548,'fit-to-screen':False,
 'notification-window-width':392,'notification-window-height':520,
 'notification-body-image-height':100,'notification-body-image-width':200,
 'timeout':5,'timeout-low':3,'timeout-critical':0,'relative-timestamps':True,
 'hide-on-clear':False,'hide-on-action':True,'keyboard-shortcuts':True,'transition-time':140,
 'notification-grouping':True,'text-empty':'No notifications',
 'notification-visibility':{'kokei-capture':{'summary':'^Screenshot captured[.!]?$','state':'muted'}},
 'widgets':['title','dnd','notifications'],
 'widget-config':{'title':{'text':'NOTIFICATIONS','button-text':'CLEAR ALL','clear-all-button':True},
                  'dnd':{'text':'Do not disturb'},'notifications':{'vexpand':True}}
}

def stylesheet():
    env=environment()
    a='#'+env['KOKEI_ACCENT']; b=env['KOKEI_BASE']; f=env['KOKEI_INK']
    def mix(t):
        return '#'+''.join('%02x'%round(int(b[i:i+2],16)*(1-t)+int(f[i:i+2],16)*t) for i in (1,3,5))
    return """
:root {
 --border-radius: 0px;
 --notification-icon-size: 38px;
 --notification-app-icon-size: 15px;
 --notification-group-icon-size: 24px;
 --text-color: INK;
 --text-color-disabled: MUTED;
 --bg-selected: ACCENT;
 --cc-bg: BASE;
 --noti-border-color: LINE;
 --noti-bg-alpha: 1;
 --noti-bg-hover: HOVER;
 --noti-bg-focus: HOVER;
 --notification-shadow: none;
}
* { border-radius:0; box-shadow:none; text-shadow:none; }
label, button, entry { font-family:"DotMatrix Mono",monospace; font-size:15px; font-weight:normal; color:INK; }
.blank-window { background:transparent; }
.floating-notifications { background:transparent; padding:76px 4px 0 0; }
.notification-row .notification-background { padding:5px 12px; }
.notification-row .notification-background .notification {
 background:BASE; border:1px solid LINE; border-left:3px solid ACCENT; border-radius:0; box-shadow:none;
}
.notification-row .notification-background .notification.critical { border:2px solid ACCENT; }
.notification-row .notification-background .notification .notification-default-action {
 background:BASE; padding:9px 12px; border:0; border-radius:0;
}
.notification-row .notification-background .notification .notification-default-action:hover,
.notification-row .notification-background .notification .notification-action:hover { background:HOVER; }
.notification-row .notification-background .notification .notification-default-action .notification-content .text-box .summary {
 color:ACCENT; font-weight:normal; font-size:16px;
}
.notification-row .notification-background .notification .notification-default-action .notification-content .text-box .time {
 color:MUTED; font-size:12px;
}
.notification-row .notification-background .notification .notification-default-action .notification-content .text-box .body {
 color:INK; font-size:15px;
}
.notification-action, .notification-action button, .close-button, .notification-group-buttons button {
 background:HOVER; color:INK; border:0;
}
.control-center { background:BASE; border:1px solid LINE; border-top:3px solid ACCENT; padding:5px; }
.control-center .notification-row .notification-background { padding:4px 0; }
.widget { padding:4px 8px; margin:4px; }
.widget-title { padding:9px 8px 12px; border-bottom:1px solid LINE; }
.widget-title > label { color:INK; font-size:17px; letter-spacing:1px; }
.widget-title > button { background:BASE; border:1px solid LINE; padding:5px 9px; }
.widget-title > button label { color:ACCENT; font-size:13px; }
.widget-title > button:hover, .close-button:hover { background:ACCENT; color:BASE; }
.widget-title > button:hover label { color:BASE; }
.widget-dnd { padding-bottom:12px; border-bottom:1px solid LINE; }
.widget-dnd label { color:INK; font-size:16px; }
.widget-dnd switch { background:LINE; min-width:46px; min-height:19px; padding:2px; border:0; }
.widget-dnd switch slider { background:INK; border:0; min-height:16px; min-width:16px; }
.widget-dnd switch:checked, progressbar progress { background:ACCENT; }
.widget-dnd switch:checked slider { background:BASE; }
.control-center-list-placeholder label { color:MUTED; }
""".replace('ACCENT',a).replace('BASE',b).replace('INK',f).replace('LINE',mix(.32)).replace('MUTED',mix(.68)).replace('HOVER',mix(.10))

def update(path,text):
    if path.exists() and path.read_text()==text:return False
    with tempfile.NamedTemporaryFile('w',dir=folder,delete=False) as tmp:tmp.write(text)
    os.replace(tmp.name,path)
    return True

def call(*cmd):
    try:
        r=sp.run(cmd,capture_output=True,text=True,timeout=2)
        if not r.returncode:return r.stdout.strip()
    except (OSError,sp.TimeoutExpired):pass
    return None

def ours():
    try:
        pid=int(pidfile.read_text())
        args=Path(f'/proc/{pid}/cmdline').read_bytes().split(b'\0')
        return os.fsencode(config) in args and os.fsencode(style) in args
    except (OSError,ValueError):return False

def start(restore=False):
    dnd=call('swaync-client','-sw','-D')
    args=['swaync','--replace']
    if not restore:args+=['-c',str(config),'-s',str(style)]
    with log.open('ab') as f:
        p=sp.Popen(args,stdin=sp.DEVNULL,stdout=f,stderr=f,start_new_session=True)
    if not restore:update(pidfile,str(p.pid))
    for _ in range(20):
        time.sleep(.15)
        if p.poll() is not None:raise RuntimeError('SwayNC exited. Check '+str(log))
        if call('swaync-client','-sw','-D') in ('true','false'):
            if dnd in ('true','false'):call('swaync-client','-dn' if dnd=='true' else '-df')
            return
    raise RuntimeError('SwayNC did not answer. Check '+str(log))

def main(action,monitor=''):
    folder.mkdir(parents=True,exist_ok=True)
    with (folder/'sync.lock').open('a') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        if action=='restore':
            if ours():start(True)
            pidfile.unlink(missing_ok=True)
            return
        changed=update(config,json.dumps(settings,indent=2))
        recolor=update(style,stylesheet())
        if not ours():start()
        else:
            if changed:call('swaync-client','-R')
            if recolor:call('swaync-client','-rs')
        if action=='toggle':
            if not monitor:
                try:monitor=(json.loads(call('niri','msg','-j','focused-output') or '{}') or {}).get('name','')
                except ValueError:pass
            if monitor:call('swaync-client','--change-cc-monitor',monitor)
            if call('swaync-client','-t') is None:raise RuntimeError('Panel toggle failed')
        if action=='dnd':call('swaync-client','-d')

if __name__=='__main__':main(*sys.argv[1:])
