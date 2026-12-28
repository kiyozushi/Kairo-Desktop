"""Kōkei status bridge. One reader for all screens, independent device workers."""
import concurrent.futures as futures
import json, os, re, shutil, subprocess, sys, threading, time
from pathlib import Path
from queue import Queue, Empty

def run(*cmd, timeout=3):
    try:
        p=subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True, text=True,
            timeout=timeout, env=dict(os.environ,LC_ALL="C"))
        if p.returncode==0: return p.stdout.strip()
    except (OSError, subprocess.TimeoutExpired, UnicodeError): pass
    return None

def read(path):
    try: return Path(path).read_text().strip()
    except OSError: return ''

last=None
def stats():
    global last
    ticks=list(map(int,read('/proc/stat').splitlines()[0].split()[1:9]))
    now=sum(ticks),sum(ticks[3:5])
    total,idle=last or now
    last=now
    mem={line.split(':')[0]:int(line.split()[1]) for line in read('/proc/meminfo').splitlines()}
    return dict(cpu=round(100*(1-(now[1]-idle)/max(1,now[0]-total))) if now[0]>total else None,
        ram=round(100*(1-mem['MemAvailable']/mem['MemTotal'])))

def battery():
    cells=[p for p in Path('/sys/class/power_supply').glob('*') if read(p/'type')=='Battery'
        and read(p/'scope')!='Device' and read(p/'capacity').isdigit()]
    return dict(bat=round(sum(int(read(p/'capacity')) for p in cells)/len(cells)) if cells else None,
        charging=any(read(p/'status')=='Charging' for p in cells))

sink='@DEFAULT_AUDIO_SINK@'
def sound():
    raw=run('wpctl','get-volume',sink) or ''
    m=re.search(r'Volume:\s*([.0-9]+)',raw)
    return dict(volume=round(float(m[1])*100) if m else None,mute='MUTED' in raw)

def radios():
    w=run('nmcli','radio','wifi')
    return dict(wifi=w=='enabled' if w in ('enabled','disabled') else None)
def blue():
    b=re.search(r'Powered:\s*(yes|no)',run('bluetoothctl','show') or '')
    return dict(bt=b[1]=='yes' if b else None)
def quiet():
    q=run('swaync-client','-D')
    if q in ('true','false'): return dict(dnd=q=='true',daemon='swaync')
    q=run('dunstctl','is-paused')
    return dict(dnd=q=='true' if q in ('true','false') else None,daemon='dunst')

def displays():
    # Only use an unambiguous panel backlight or the connector's own DDC bus.
    connectors={}
    for p in Path('/sys/class/drm').glob('card*-*'):
        if read(p/'status')=='connected':
            connectors.setdefault(p.name.split('-',1)[1],[]).append(p)
    panels=[k for k in connectors if k.startswith(('eDP-','LVDS-','DSI-'))]
    result={}
    for name,paths in connectors.items():
        if len(paths)!=1: continue
        if name in panels:
            if len(panels)!=1 or not shutil.which('brightnessctl'): continue
            lights=list(Path('/sys/class/backlight').glob('*'))
            if lights:
                p=max(lights,key=lambda f: int(read(f/'max_brightness') or 0))
                result[name]=('panel',p)
        elif shutil.which('ddcutil'):
            bus=(paths[0]/'ddc').resolve().name
            if re.fullmatch('i2c-[0-9]+',bus) and os.access('/dev/'+bus,os.R_OK|os.W_OK):
                result[name]=('ddc',bus[4:])
    return result
def lights():
    levels={}
    for name,(kind,p) in displays().items():
        if kind=='panel':
            val,maximum=read(p/'brightness'),read(p/'max_brightness')
        else:
            line=run('ddcutil','--bus',p,'getvcp','10','--terse') or ''
            m=re.search(r'\bC\s+(\d+)\s+(\d+)',line)
            if not m: continue
            val,maximum=m.groups()
        if val.isdigit() and maximum.isdigit() and int(maximum):
            levels[name]=round(int(val)*100/int(maximum))
    return dict(levels=levels)

jobs={'stats':(stats,2),'battery':(battery,12),'volume':(sound,2),'wifi':(radios,7),
      'bt':(blue,9),'dnd':(quiet,6),'light':(lights,25)}
def control(key,value,screen):
    if key in ('volume','light'):
        v=max(0 if key=='volume' else 5,min(100,int(value)))
        if key=='volume': return run('wpctl','set-volume',sink,str(v)+'%')
        kind,p=displays().get(screen,(None,None))
        if kind=='panel': return run('brightnessctl','-d',p.name,'set',str(v)+'%')
        if kind=='ddc': return run('ddcutil','--bus',p,'setvcp','10',str(v))
    if key=='mute': return run('wpctl','set-mute',sink,'toggle')
    if key=='wifi': return run('nmcli','radio','wifi','on' if value else 'off')
    if key=='bt': return run('bluetoothctl','power','on' if value else 'off')
    if key=='dnd':
        q=quiet()
        if q['dnd'] is None: return None
        if q['daemon']=='swaync': return run('swaync-client','-dn' if value else '-df')
        return run('dunstctl','set-paused',str(bool(value)).lower())
    if key=='power':
        if value=='Log out': return run('niri','msg','action','quit','--skip-confirmation')
        if value in ('Suspend','Restart','Power off'):
            return run('systemctl',{'Suspend':'suspend','Restart':'reboot','Power off':'poweroff'}[value],timeout=10)

def execute(group,req):
    result={}
    if req:
        k,v,s=req
        if control(k,v,s) is None: result['error']=k.upper()+'  /  FAILED'
    if group in jobs: result.update(jobs[group][0]())
    return result

def main():
    events=Queue()
    def ingest():
        for line in sys.stdin:
            try: events.put(('cmd',json.loads(line)))
            except ValueError: pass
        events.put(('end',None))
    threading.Thread(target=ingest,daemon=True).start()
    pending={}; active=set(); due=dict.fromkeys(jobs,0)
    with futures.ThreadPoolExecutor(6) as pool:
        while True:
            for key in list(due):
                if key in active or (time.monotonic()<due[key] and key not in pending): continue
                active.add(key)
                task=pool.submit(execute,key,pending.pop(key,None))
                task.add_done_callback(lambda f,k=key: events.put((k,f)))
            try: key,payload=events.get(timeout=.25)
            except Empty: continue
            if key=='end': return
            if key=='cmd':
                k,v,s=payload
                if k=='refresh':
                    for g in jobs: due[g]=0
                elif k in ('volume','light','mute','wifi','bt','dnd','power'):
                    group='volume' if k=='mute' else k
                    pending[group]=payload
                    due[group]=0
                continue
            active.remove(key)
            due[key]=time.monotonic()+(jobs[key][1] if key in jobs else float('inf'))
            try: result=payload.result()
            except Exception as e:
                print(key,e,file=sys.stderr)
                result={'error':key.upper()+'  /  UNAVAILABLE'}
            print(json.dumps(result),flush=True)

if __name__=='__main__': main()
