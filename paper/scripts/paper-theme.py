"""Paper's wallpaper picker and shared palette. 'init' never talks to a session."""
import json, os, re, subprocess, sys, tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
profile = root/'paper.json'
wall = root/'wallpapers/Kairo-Paper.png'
presets = json.loads((root/'presets.json').read_text())
keys = ['accent','surface','ink','frame','shadow']

def write(path, data):
    if path.exists() and path.read_bytes()==data: return
    with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as f:
        f.write(data)
    os.replace(f.name,path)

def rgb(s):
    return bytes.fromhex(s[1:])

def colour(channels):
    return '#' + bytes(int(x+.5) for x in channels).hex()

def blend(a,b,t):
    return colour(x*(1-t)+y*t for x,y in zip(rgb(a),rgb(b)))

def luminance(c):
    return sum(w*(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4)
               for w,x in zip((.2126,.7152,.0722),(v/255 for v in rgb(c))))

def sample(path):
    from PIL import Image
    from collections import Counter
    with Image.open(path,formats=['PNG']) as image:
        if image.width*image.height>40000000: raise ValueError('Image too large')
        thumb=image.convert('RGBA').resize((100,60),Image.Resampling.BILINEAR)
    hist=Counter(tuple(min(255,(n+8)//16*16) for n in (r,g,b))
                 for r,g,b,a in (thumb.get_flattened_data() if hasattr(thumb,'get_flattened_data') else thumb.getdata()) if a>=180)
    if not hist: return presets['Midnight']
    seed=max(hist,key=lambda c:(max(c)-min(c))**2*hist[c]**.5)
    if max(seed)-min(seed)<12: return presets['Midnight']
    dark=sum(luminance(colour(c))*n for c,n in hist.items()) < .32*sum(hist.values())
    a=colour(seed)
    if dark:
        while luminance(a)<.32: a=blend(a,'#ffffff',.09)
        return [a,blend('#101018',a,.055),blend('#ffffff',a,.09),
                blend('#252530',a,.4),blend('#030306',a,.05)]
    while luminance(a)>.15: a=blend(a,'#000000',.08)
    ink=blend('#202026',a,.12)
    return [a,blend('#fcfbfa',a,.035),ink,blend('#bfb8ba',a,.38),ink]

import hashlib
collection=['Midnight','Sakura','Aurora','Eclipse','Frost','Sunset']
gallery=Path.home()/'.local/share/kairo-paper/themes'
cache=Path.home()/'.cache/kairo-paper/fit'

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def design(path):
    if not path or not path.is_file(): return ''
    size=path.stat().st_size
    for name in collection:
        for folder in (wall.parent,wall.parent/'1366x768'):
            item=folder/(name+'.png')
            if item.is_file() and item.stat().st_size==size and digest(item)==digest(path): return name
    return ''

def entries():
    result=[]
    for f in gallery.glob('*.json'):
        try:
            if not re.fullmatch('[a-f0-9]{24}',f.stem): continue
            data=json.loads(f.read_text())
            img=f.with_suffix('.png')
            if not img.is_file() or not isinstance(data['title'],str): continue
            if data['mode'] not in ('custom','automatic','preset') or data['preset'] not in presets: continue
            if not all(re.fullmatch('#[0-9a-fA-F]{6}',data[k]) for k in keys): continue
            result.append(dict(id=f.stem,title=data['title'][:40],image=img.as_uri(),time=f.stat().st_mtime))
        except (OSError,ValueError,TypeError,KeyError): continue
    return sorted(result,key=lambda e:e['time'],reverse=True)

def remember(image,p,title):
    gallery.mkdir(parents=True,exist_ok=True)
    record={k:p[k] for k in keys+['preset','mode']}
    record.update(title=title[:40],source=digest(image))
    key=hashlib.sha256((title+record['source']).encode()).hexdigest()[:24]
    write(gallery/(key+'.png'),image.read_bytes())
    write(gallery/(key+'.json'),json.dumps(record).encode())
    return 'saved:'+key

def rotation(image):
    choices=['paper:'+n for n in collection if (wall.parent/(n+'.png')).is_file()]
    choices+=['saved:'+e['id'] for e in entries()]
    if not image: return choices,''
    def matches(token):
        if token.startswith('paper:'): return token=='paper:'+art
        candidate=gallery/(token[6:]+'.png')
        return candidate.stat().st_size==image.stat().st_size and digest(candidate)==digest(image)
    art=design(image)
    try: last=json.loads((root/'palette.json').read_text()).get('selection','')
    except (OSError,ValueError): last=''
    if last in choices and matches(last): return choices,last
    return choices,next((item for item in choices if matches(item)),'')

def displays():
    try:
        data=json.loads(subprocess.check_output(['niri','msg','-j','outputs'],timeout=2,stderr=subprocess.DEVNULL))
        screens=[]
        for output in data.values():
            if output.get('current_mode') is None: continue
            mode=output['modes'][output['current_mode']]
            w,h=int(mode['width']),int(mode['height'])
            if str((output.get('logical') or {}).get('transform','')).endswith(('90','270')): w,h=h,w
            if 0<w<=8192 and 0<h<=8192: screens.append((output['name'],w,h))
        if screens: return screens
    except (OSError,ValueError,IndexError,TypeError,KeyError,subprocess.SubprocessError): pass
    return [('',1920,1080)]

def fitted(image,width,height,p):
    from PIL import Image
    with Image.open(image,formats=['PNG']) as src:
        w,h=src.size
        if w>=h: return image
        bg=colour(src.convert('RGB').getpixel((w-2,1)))
    # Leave room for the bar, including its hard shadow.
    top=min(height//4,p['top']+p['barHeight']+p['offset']+10)
    cache.mkdir(parents=True,exist_ok=True)
    target=cache/(digest(image)+f'-{width}x{height}-{top}.png')
    if not target.exists():
        with tempfile.TemporaryDirectory(dir=cache) as tmp:
            out=Path(tmp)/'fit.png'
            subprocess.run(['magick',str(image)+'[0]','-filter','Lanczos','-resize',
                f'{int(width*.48)}x{height-top}','-background',bg,'-gravity','SouthWest',
                '-extent',f'{width}x{height}','-strip',str(out)],check=True,stdout=subprocess.DEVNULL)
            os.replace(out,target)
    return target

def display(image,p):
    art=design(image)
    commands=[]
    for output,width,height in displays():
        if art:
            file=wall.parent/f'{width}x{height}'/(art+'.png')
            if not file.is_file(): file=wall.parent/(art+'.png')
        else:
            file=fitted(image,width,height,p)
        opts=['--outputs',output] if output else []
        commands.append(['awww','img',str(file),*opts,'--resize','fit','--filter','Lanczos3',
                        '--fill-color','fff6e9','--transition-type','fade','--transition-duration','0.55','--transition-fps','60'])
    for cmd in commands: subprocess.run(cmd,check=True,stdout=subprocess.DEVNULL)

def apply(p,values,name,selection):
    if not all(re.fullmatch('#[0-9a-fA-F]{6}',v) for v in values): raise ValueError('Invalid palette')
    a,s,i,l,h=values
    b='#67e8f9' if values==presets['Midnight'] else blend(i,a,.28)
    muted=blend(i,s,.27)
    state=dict(selection=selection,design=design(wall),saved=[] if sys.argv[1]=="init" else entries(),name=name,accent=a,accent2=b,surface=s,line=l,shadow=h,text=i,
               muted=muted,card=blend(s,i,.075),image=wall.exists(),
               choices=[dict(name=k,accent=v[0]) for k,v in presets.items()])
    for file,mapping in [('niri/settings.kdl',{'active-color':a,'inactive-color':l,'color':h}),
                         ('kitty/kitty.conf',{'foreground':i,'background':s,'cursor':a,
                           'selection_background':a,'selection_foreground':s,
                           'color4':a,'color7':s,'color0':i}),
                         ('kitty/cava.conf',{'foreground':a})]:

        path=root/file
        data=path.read_text()
        for key,val in mapping.items():
            data=re.sub(r'''(?m)^(\s*'''+re.escape(key)+r'''\s+(?:=\s*)?["']?)#[\da-fA-F]{6}''',
                        lambda m:m[1]+val,data)
        write(path,data.encode())
    yazi_theme = """
[mgr]
cwd = { fg = "blue" }
hovered = { fg = "white", bg = "blue" }
preview_hovered = { underline = true }
border_style = { fg = "blue" }

[mode]
normal_main = { fg = "white", bg = "blue", bold = true }
normal_alt = { fg = "blue", bg = "white" }

[filetype]
rules = [
    { url = "*/", fg = "blue" },
    { url = "*", fg = "black" }
]
"""

    (root/'yazi').mkdir(parents=True, exist_ok=True)
    write(root/'yazi/theme.toml', yazi_theme.encode())
    write(root/'palette.txt',('\n'.join([name,a,b,s,l,muted,i,'#ff8899' if luminance(s)<.32 else '#b5264e'])+'\n').encode())
    write(root/'palette.json',json.dumps(state).encode())
    write(profile,(json.dumps(p,indent=2)+'\n').encode())
    if sys.argv[1]!="init": print(json.dumps(state),flush=True)

def main(action):
    p=json.loads(profile.read_text())
    image=wall if wall.exists() else None
    imported=False
    choices,selection=rotation(image) if action!='init' else ([], '')
    if action=='next':
        if not choices: return
        pos=choices.index(selection) if selection in choices else -1
        action=choices[(pos+1)%len(choices)]
    if action.startswith(('paper:','saved:')): selection=action
    if action=='save':
        if not image: raise ValueError("Choose a wallpaper first.")
        result=subprocess.run(['zenity','--entry','--title=Save custom theme','--text=Name this wallpaper and colour combination'],capture_output=True,text=True)
        title=result.stdout.strip()
        if result.returncode or not title: return
        selection=remember(image,p,title)
    elif action.startswith('saved:'):
        key=action[6:]
        if not any(e['id']==key for e in entries()): raise ValueError("Saved theme unavailable")
        record=json.loads((gallery/(key+'.json')).read_text())
        image=gallery/(key+'.png')
        for k in keys+['mode','preset']: p[k]=record[k]
        action='pick'
    elif action in ['paper:'+name for name in ['Midnight', 'Sakura', 'Aurora', 'Eclipse', 'Frost', 'Sunset']]:
        image=wall.parent/(action[6:]+'.png')
        if not image.is_file(): raise ValueError('Wallpaper missing')
        action='pick'
    elif action=='pick':
        result=subprocess.run(['zenity','--file-selection','--title=Paper · Choose wallpaper',
                               '--file-filter=PNG | *.png *.PNG'],capture_output=True,text=True)
        if result.returncode: return
        imported=True
        image=Path(result.stdout.rstrip('\n'))
        if image.stat().st_size>32*1024**2: raise ValueError('Choose a PNG under 32 MiB')
    elif action=='edit':
        args=['zenity','--forms','--title=Custom colours','--separator=|',
              '--text=Enter #RRGGBB or leave a field blank to keep it.']
        for key in keys:
            args.append('--add-entry='+key.capitalize()+'  '+p[key])
        result=subprocess.run(args,capture_output=True,text=True)
        if result.returncode: return
        for key,value in zip(keys,result.stdout.rstrip('\n').split('|'),strict=True):
            if value.strip():
                value='#'+value.strip().removeprefix('#')
                if not re.fullmatch('#[0-9a-fA-F]{6}',value): raise ValueError('Use six hex digits for '+key)
                p[key]=value
        p['mode']='custom'
    elif action in presets:
        p.update(mode='preset',preset=action)
    elif action in ('Automatic','Custom'):
        p['mode']=action.lower()
    elif action not in ('init','restore'): raise ValueError('Unknown theme')
    mode=p['mode']
    auto=sample(image) if image and (mode=='automatic' or action in ('pick','init')) else presets['Midnight']
    if mode=='automatic': values,name=auto,'Automatic'
    elif mode=='preset': values,name=presets[p['preset']],p['preset']
    else: values,name=[p[k] for k in keys],'Custom'
    if action!='init':
        if image and action in ('pick','restore'):
            display(image,p)
            if imported:
                selection=remember(image,p,'Ellen Joe' if image.stem=='wallhaven-jewlym' else image.stem)
            elif action=='restore' and not design(image) and not any(Path(gallery/(e['id']+'.png')).stat().st_size==image.stat().st_size and digest(gallery/(e['id']+'.png'))==digest(image) for e in entries()):
                selection=remember(image,p,'Imported wallpaper')
            if action=='pick': write(wall,image.read_bytes())
        elif not image:
            subprocess.run(['awww','clear',values[1][1:]],check=True,stdout=subprocess.DEVNULL)
    apply(p,values,name,selection)
    if action!='init':
        for signal,pattern in [('USR1',r'^fish --no-config -C source .*'+re.escape(str(root/'fish/config.fish'))+r'"?$'),
                               ('USR1','^cava -p '+re.escape(str(root/'kitty/cava.conf'))+'$')]:
            subprocess.run(['pkill','-'+signal,'-u',str(os.getuid()),'-f',pattern],check=False)

if __name__=='__main__':
    try: main(sys.argv[1])
    except Exception as exc:
        if sys.argv[1]=='init': raise
        print(exc,file=sys.stderr)
        subprocess.run(['zenity','--error','--no-markup','--text=Paper could not apply the theme. '+str(exc)],stdout=subprocess.DEVNULL)
        sys.exit(1)
