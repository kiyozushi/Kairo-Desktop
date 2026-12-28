"""Kairo Kōkei Alpha 1 personal shortcuts. Run with python3, never sudo."""
from pathlib import Path
import json, os, shutil, subprocess as sp, sys, tempfile

home=Path.home()
live=home/'.local/share/kairo-kokei-alpha1'
project=home/'Projects/Kairo-Kokei-Alpha1'
roots=[project,live]
helper='session/kokei_keys.py'
marker='// Kōkei personal shortcuts v1'
scripts=home/'.local/bin'
tools={'clipboard':['clipboard_menu.sh'],'emoji':['launcher.sh','emoji'],
       'notifications':['notif.sh','toggle'],'power':['shutdown.sh']}
panels=['fetch','wave','files']

def notice(msg):
    print(msg,file=sys.stderr)
    if shutil.which('notify-send'):
        sp.run(['notify-send','Kairo Kōkei',msg])

def run_tool(mode):
    if mode=='record':
        os.execl(sys.executable,sys.executable,str(Path(__file__).with_name('kokei_record.py')))
    if mode=='notifications':
        os.execlp('python3','python3',str(live/'kokei_notify.py'),'toggle')
    if mode in tools:
        script,*args=tools[mode]
        path=scripts/script
        if not os.access(path,os.X_OK):
            return notice(f'Missing executable {path}')
        os.execv(path,[str(path),*args])
    if mode=='browser':
        if shutil.which('xdg-mime') and shutil.which('gtk-launch'):
            app=sp.run(['xdg-mime','query','default','x-scheme-handler/https'],capture_output=True,text=True).stdout.strip()
            if app and 'chatgpt' not in app.lower() and not sp.run(['gtk-launch',app]).returncode:
                return
        for cmd in ['firefox','chromium']:
            if shutil.which(cmd): os.execlp(cmd,cmd)
        return notice('No browser found')
    if mode=='manager':
        if shutil.which('thunar'): os.execlp('thunar','thunar')
        os.execlp('xdg-open','xdg-open',str(home))
    if mode not in panels+['layout']: raise SystemExit('Unknown action')
    windows=json.loads(sp.check_output(['niri','msg','-j','windows']))
    active=next((w['id'] for w in json.loads(sp.check_output(['niri','msg','-j','workspaces'])) if w['is_focused']),None)
    targets=panels if mode=='layout' else [mode]
    matches=[w for w in windows if w['workspace_id']==active and w.get('app_id') in ['kokei-'+p for p in targets]]
    if matches:
        for w in matches:
            sp.run(['niri','msg','action','close-window','--id',str(w['id'])],check=True)
        return
    sys.path.insert(0,str(live))
    from rolls import environment
    env=dict(os.environ,KOKEI_ROOT=str(live),**environment())
    accent=env['KOKEI_ACCENT']
    commands={'fetch':['fish','--no-config','-C','source "$KOKEI_ROOT/terminal/start.fish"'],
              'wave':['cava'],'files':['yazi']}
    for p in targets:
        if not shutil.which(commands[p][0]):
            notice('Missing '+commands[p][0]); continue
        sp.Popen(['kitty','--config',str(live/'terminal/kitty.conf'),'--class','kokei-'+p,
                  '-o','font_size=11','-o','window_padding_width=10',
                  '-o','background='+env['KOKEI_BASE'],'-o','foreground='+env['KOKEI_INK'],'-o','selection_foreground='+env['KOKEI_BASE'],'-o','cursor=#'+accent,'-o','selection_background=#'+accent,
                  '-o','color4=#'+accent,'-o','color12=#'+accent,*commands[p]],env=env)

import re
DEFAULTS='Mod+Return { spawn "sh" "-c" "exec bash \\"$HOME/.local/share/kairo-kokei-alpha1/terminal.sh\\""; }\n    Mod+Shift+Return { spawn "kitty"; }\n    Mod+R { spawn "fuzzel" "--font=DotMatrix Mono:size=13" "--background=101012f5" "--text=fff8ebff" "--selection=fff8ebff" "--selection-text=101012ff" "--border-radius=0"; }\n    Mod+Space { spawn "sh" "-c" "exec python3 \\"$HOME/.local/share/kairo-kokei-alpha1/choose.py\\""; }\n    Mod+Shift+R { spawn "sh" "-c" "exec bash \\"$HOME/.local/share/kairo-kokei-alpha1/shell.sh\\""; }\n    Mod+Q { close-window; }\n    Mod+F { fullscreen-window; }\n    Mod+V { toggle-window-floating; }\n    Mod+M { maximize-column; }\n    Alt+Tab { toggle-overview; }\n    Mod+Left { focus-column-left; }\n    Mod+Right { focus-column-right; }\n    Mod+Up { focus-workspace-up; }\n    Mod+Down { focus-workspace-down; }\n    Mod+Shift+Left { move-column-left; }\n    Mod+Shift+Right { move-column-right; }\n    Mod+Shift+Up { move-column-to-workspace-up; }\n    Mod+Shift+Down { move-column-to-workspace-down; }\n    Mod+Ctrl+Left { focus-monitor-left; }\n    Mod+Ctrl+Right { focus-monitor-right; }\n    Mod+1 { focus-workspace 1; }\n    Mod+2 { focus-workspace 2; }\n    Mod+3 { focus-workspace 3; }\n    Mod+4 { focus-workspace 4; }\n    Mod+5 { focus-workspace 5; }\n    Mod+Shift+S { screenshot; }\n    Mod+Shift+E { quit; }\n    Mod+Shift+Slash { show-hotkey-overlay; }\n    XF86AudioRaiseVolume { spawn "wpctl" "set-volume" "-l" "1" "@DEFAULT_AUDIO_SINK@" "5%+"; }\n    XF86AudioLowerVolume { spawn "wpctl" "set-volume" "@DEFAULT_AUDIO_SINK@" "5%-"; }\n    XF86AudioMute { spawn "wpctl" "set-mute" "@DEFAULT_AUDIO_SINK@" "toggle"; }\n    XF86MonBrightnessUp { spawn "brightnessctl" "set" "+5%"; }\n    XF86MonBrightnessDown { spawn "brightnessctl" "set" "5%-"; }\n'

def entries(body):
    return {line.split()[0].lower():line.strip() for line in body.splitlines() if line.strip()}

def action(line):
    return line.split('{',1)[1].rsplit('}',1)[0].strip().rstrip(';').strip()

def build(old):
    if marker in old:
        raise SystemExit('Already patched. Use --undo before reapplying.')
    matches=list(re.finditer(r'(?m)^[ \t]*binds[ \t]*\{[ \t]*$',old))
    if len(matches)!=1: raise SystemExit('Expected one Alpha 1 binds block.')
    start=matches[0]
    tail=old[start.end():]
    end=re.search(r'(?m)^[ \t]*\}[ \t]*(?://[^\n]*)?$',tail)
    if not end: raise SystemExit('Missing closing brace in binds block.')
    body=tail[:end.start()]
    suffix=tail[end.end():]
    defaults=entries(DEFAULTS)
    original_lines={}
    extras=[]
    for line in body.splitlines():
        raw=line.strip()
        if not raw: continue
        if raw.startswith('//'):
            extras.append(line)
            continue
        if not re.fullmatch(r'[^{}]+\{.*\}\s*(?://.*)?',raw):
            raise SystemExit('Check this multiline/custom shortcut before merging: '+raw)
        key=raw.split()[0].lower()
        if key in original_lines: raise SystemExit('Duplicate shortcut: '+raw)
        original_lines[key]=raw
    out=[old[:start.start()].rstrip(),marker]
    for panel,width,height,x,y in [('fetch',0.46,0.39,32,36),('wave',0.46,0.21,32,24),('files',0.45,0.64,32,36)]:
        corner={'fetch':'top-left','wave':'bottom-left','files':'top-right'}[panel]
        out.append(f'''window-rule {{
    match app-id="^kokei-{panel}$"
    open-floating true
    default-column-width {{ proportion {width}; }}
    default-window-height {{ proportion {height}; }}
    default-floating-position x={x} y={y} relative-to="{corner}"
}}''')
    out.append('binds {')
    seen=set()
    def bind(key,action,title='',flags=''):
        if key.lower() in seen: raise ValueError(key)
        seen.add(key.lower())
        opts=(' '+flags if flags else '')+(f' hotkey-overlay-title="{title}"' if title else '')
        out.append(f'    {key}{opts} {{ {action}; }}')
    def spawn(key,action,title):
        bind(key,action,title,'repeat=false')
    def script(key,mode,title):
        spawn(key,'spawn "sh" "-c" '+json.dumps('exec python3 "$HOME/.local/share/kairo-kokei-alpha1/session/kokei_keys.py" --run '+mode),title)
    def original(key):
        if key=='Mod+Q': return action(defaults['mod+return'])
        if key=='Mod+C': return 'close-window'
        return action(original_lines.get(key.lower(),defaults[key.lower()]))
    for k,title in [('Q','Kōkei terminal'),('Shift+Return','Fallback Kitty'),('C','Close window'),('R','Launcher'),('Space','Contact Sheet'),('Shift+R','Start Kōkei shell')]:
        spawn('Mod+'+k,original('Mod+'+k),title)
    for k in ['Y','Shift+Y']: spawn('Mod+'+k,original('Mod+Space'),'Contact Sheet')
    for k,m,title in [('B','browser','Browser'),('E','manager','File manager'),('Shift+T','fetch','Floating terminal'),('Shift+V','wave','Cava'),('T','wave','Cava'),('Shift+E','files','Yazi'),('Shift+P','layout','Toggle floating group'),('V','clipboard','Clipboard'),('Slash','emoji','Emoji'),('N','notifications','Notifications'),('grave','record','Screen recording'),('Shift+Q','power','Power menu')]:
        script('Mod+'+k,m,title)
    spawn('Mod+Alt+R','spawn "niri" "msg" "action" "load-config-file"','Reload Kōkei config')
    spawn('Ctrl+Alt+Delete','quit','Log out')
    spawn('Alt+Tab','toggle-overview','Overview')
    for k,a in {'F':'maximize-column','Shift+F':'fullscreen-window','Alt+F':'maximize-window-to-edges','M':'maximize-window-to-edges','W':'toggle-window-floating','G':'toggle-overview','Shift+Slash':'show-hotkey-overlay','Alt+S':'screenshot','Alt+Shift+S':'screenshot-screen','P':'screenshot','Alt+P':'screenshot-window','Ctrl+Shift+P':'screenshot-screen'}.items():
        bind('Mod+'+k,a,flags='repeat=false')
    for k,a in {'A':'focus-column-left','S':'focus-column-right','Shift+A':'swap-window-left','Shift+S':'swap-window-right','D':'set-column-width "+10%"','Shift+D':'set-column-width "-10%"'}.items():
        bind('Mod+'+k,a)
    for d in ['Left','Right','Up','Down']:
        direction=d.lower()
        axis='column' if d in ['Left','Right'] else 'workspace'
        bind('Mod+'+d,'focus-'+axis+'-'+direction)
        bind('Mod+Shift+'+d,'focus-monitor-'+direction)
        bind('Mod+Ctrl+'+d,'focus-monitor-'+direction)
        bind('Mod+Alt+'+d,'move-window-to-monitor-'+direction)
        bind('Mod+WheelScroll'+d,'focus-'+axis+'-'+direction,flags='cooldown-ms=150')
        bind('Mod+Ctrl+WheelScroll'+d,('move-column-' if axis=='column' else 'move-column-to-workspace-')+direction,flags='cooldown-ms=150')
    for d,h in [('Up','left'),('Down','right')]:
        bind('Mod+Shift+WheelScroll'+d,'focus-column-'+h)
        bind('Mod+Ctrl+Shift+WheelScroll'+d,'move-column-'+h)
    for n in '123456789':
        bind('Mod+'+n,'focus-workspace '+n)
        bind('Mod+Shift+'+n,'move-column-to-workspace '+n)
    for k in ['AudioRaiseVolume','AudioLowerVolume','AudioMute','MonBrightnessUp','MonBrightnessDown']:
        bind('XF86'+k,original('XF86'+k),flags='allow-when-locked=true')
    bind('XF86AudioMicMute','spawn "wpctl" "set-mute" "@DEFAULT_AUDIO_SOURCE@" "toggle"',flags='allow-when-locked=true')
    for k,a in [('Play','play-pause'),('Pause','play-pause'),('Stop','stop'),('Prev','previous'),('Next','next')]:
        bind('XF86Audio'+k,'spawn "playerctl" "'+a+'"',flags='allow-when-locked=true')
    generated=entries('\n'.join(out[out.index('binds {')+1:]))
    for key,line in original_lines.items():
        act=action(line)
        if key in defaults and act==action(defaults[key]): continue
        if key=='mod+shift+q' and act=='close-window': continue
        if key not in generated:
            extras.append('    '+line)
        elif action(generated[key])==act:
            if not (key in ('mod+q','mod+c') and line.split('{')[0].strip().lower()==key):
                out[out.index('    '+generated[key])]='    '+line
        else:
            raise SystemExit('Conflicting custom shortcut (no changes):\n'+line+'\nProposed: '+generated[key])
    out.extend(extras)
    out.append('}')
    print(len(seen),'merged shortcuts plus any extra local keys')
    return '\n'.join(out)+suffix

def put(path,data):
    with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as f:
        f.write(data)
    os.replace(f.name,path)

def main():
    if len(sys.argv)==3 and sys.argv[1]=='--run':
        return run_tool(sys.argv[2])
    if sys.argv[1:] not in ([],['--undo'],['--check']): raise SystemExit('Options: --check or --undo')
    undo='--undo' in sys.argv
    configs=[r/'session/config.kdl' for r in roots]
    backups=[c.with_suffix('.kdl.before-keys') for c in configs]
    helpers=[r/helper for r in roots]
    old=[c.read_bytes() for c in configs]
    if old[0]!=old[1]: print('Processing the two configs independently.')
    if any(p.is_symlink() for p in configs+helpers+backups): raise SystemExit('Unexpected symlink. No changes made.')
    if not undo and any(p.exists() for p in backups+helpers):
        raise SystemExit('Previous files found. No changes made.')
    new=[]
    for c,b,data in zip(configs,backups,old):
        print(c)
        source=b.read_bytes() if undo else data
        merged=build(source.decode()).encode()
        if undo and merged!=data:
            raise SystemExit('Config changed since install. Kept edits.')
        target=source if undo else merged
        with tempfile.NamedTemporaryFile(dir=c.parent,suffix='.kdl') as candidate:
            candidate.write(target)
            candidate.flush()
            sp.run(['niri','validate','-c',candidate.name],check=True)
        new.append(target)
    for cmd in ['cava','yazi','playerctl','wpctl','brightnessctl']+[str(scripts/v[0]) for v in tools.values()]:
        if not shutil.which(cmd): print('Optional tool missing:',cmd)
    if '--check' in sys.argv: return
    if not os.environ.get('NIRI_SOCKET'): raise SystemExit('Run inside Kōkei.')
    reload=['niri','msg','action','load-config-file']
    if old!=[p.read_bytes() for p in configs]: raise SystemExit('Files changed. Rerun.')
    try:
        if not undo:
            for b,h,data in zip(backups,helpers,old):
                put(b,data)
                put(h,Path(__file__).read_bytes())
        for c,data in zip(configs,new): put(c,data)
        sp.run(reload,check=True)
    except BaseException:
        for c,data in zip(configs,old): put(c,data)
        if not undo:
            for p in helpers+backups: p.unlink(missing_ok=True)
        sp.run(reload,check=False)
        raise
    if undo:
        for p in helpers+backups: p.unlink()
    print('Restored.' if undo else 'Kōkei shortcuts installed and reloaded.')

if __name__=='__main__': main()
