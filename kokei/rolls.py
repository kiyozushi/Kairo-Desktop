# Photo rolls for Kairo Kōkei. Only personal photos live in the user directory.
import json,sys,os,re,tempfile,fcntl,uuid,shutil
from pathlib import Path
from contextlib import contextmanager
root=Path(__file__).resolve().parent
store=Path.home()/'.config/kairo-kokei'
catalog=store/'rolls.json'
state=Path.home()/'.local/state/kairo-kokei/frame'
photos=Path.home()/'.local/share/kairo-kokei/photos'
builtins=[dict(name=n,place=p,accent='#'+c,ink='#fff8eb',base='#101012',image=(root/'wallpapers'/f'{i}.jpg').as_uri()) for i,(n,p,c) in enumerate(zip(
    'Signal Phosphor Amber Carbon Blueprint Thermal'.split(),
    'Tokyo Kyoto Ninenzaka Tokyo Minamiaoyama Shirakawa'.split(),
    'ff4937 76edaf ffb345 dedede 78caff ffeccc'.split()),1)]

def load():
    if catalog.exists():
        data=json.loads(catalog.read_text())
        if data.get('version')!=1 or not isinstance(data['custom'],list): raise ValueError('Unsupported rolls.json')
        return data
    n=state.read_text().strip() if state.exists() else '1'
    return dict(version=1,index=int(n)-1 if n in list('123456') else 0,custom=[])

def frames(d): return builtins+d['custom']
def atomic(path,text):
    path.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.NamedTemporaryFile(mode='w',dir=path.parent,delete=False) as tmp:tmp.write(text)
    os.replace(tmp.name,path)

@contextmanager
def change():
    store.mkdir(parents=True,exist_ok=True)
    with (store/'rolls.lock').open('a') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        d=load()
        yield d
        if not 0<=d['index']<len(frames(d)): raise ValueError('Unknown frame')
        atomic(state,str(d['index']+1 if d['index']<6 else 1)+'\n')
        atomic(catalog,json.dumps(d,indent=2,ensure_ascii=False)+'\n')
    refresh_terminals()


def refresh_terminals():
    import subprocess
    subprocess.run(
        [
            "pkill", "-USR1",
            "-u", str(os.getuid()),
            "-f", r"^fish --no-config -C .*KOKEI_LIVE_V1$"
        ],
        check=False
    )

def select(action):
    with change() as d:
        if action in ('next','prev'):
            d['index']=(d['index']+(1 if action=='next' else -1))%len(frames(d))
        elif action=='init': pass
        else: d['index']=int(action)-1

def valid(t):
    if not re.fullmatch(r'[\w .+\-]{1,16}',t['name']) or not t['name'].strip():raise ValueError('Name needs 1–16 letters, numbers, spaces or . + - _')
    if not re.fullmatch(r'[\w .,\-]{1,22}',t['place']):raise ValueError('Enter a location of up to 22 characters')
    def luminance(c):
        if not re.fullmatch('#[a-fA-F0-9]{6}',c): raise ValueError('Use #RRGGBB colours')
        vals=[int(c[i:i+2],16)/255 for i in (1,3,5)]
        return .05+sum(w*(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4) for w,v in zip((.2126,.7152,.0722),vals))
    bg=luminance(t['base'])
    if bg>.16 or luminance(t['ink'])/bg<4.5 or luminance(t['accent'])/bg<3.5:
        raise ValueError('Choose a darker base or brighter text and accent')
    return t

def environment(arg=''):
    d=load()
    i=int(arg)-1 if arg.isdigit() and 1<=int(arg)<=len(frames(d)) else d['index']
    t=valid(frames(d)[i])
    return dict(KOKEI_FRAME=str(i+1),KOKEI_STOCK=t['name'],KOKEI_ACCENT=t['accent'][1:],KOKEI_INK=t['ink'],KOKEI_BASE=t['base'])

if __name__=='__main__':
    if sys.argv[1]=='env': print(*environment(sys.argv[2] if len(sys.argv)>2 else '').values(),sep='\n')
    else:select(sys.argv[1])
