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
    meta=gallery/(key+'.json')
    if meta.exists():
        old=json.loads(meta.read_text())
        for field in ('workspaceIcon','frameZoom'):
            if field in old: record[field]=old[field]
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

def display(image,p,percent=100):
    art=design(image)
    commands=[]
    for output,width,height in displays():
        if art:
            file=wall.parent/f'{width}x{height}'/(art+'.png')
            if not file.is_file(): file=wall.parent/(art+'.png')
        else:
            file=fitted(image,width,height,p)
        if percent!=100: file=zoom_file(file,width,height,percent)
        opts=['--outputs',output] if output else []
        commands.append(['awww','img',str(file),*opts,'--resize','fit','--filter','Lanczos3',
                        '--fill-color','fff6e9','--transition-type','fade','--transition-duration','0.55','--transition-fps','60'])
    for cmd in commands: subprocess.run(cmd,check=True,stdout=subprocess.DEVNULL)

def apply(p,values,name,selection):
    if not all(re.fullmatch('#[0-9a-fA-F]{6}',v) for v in values): raise ValueError('Invalid palette')
    a,s,i,l,h=values
    b='#67e8f9' if values==presets['Midnight'] else blend(i,a,.28)
    muted=blend(i,s,.27)
    state=dict(selection=selection,workspaceIcon=workspace_icon(selection),userIcons=icon_list() if sys.argv[1]!="init" else [],frameZoom=paper_zoom(selection),design=design(wall),saved=[] if sys.argv[1]=="init" else entries(),name=name,accent=a,accent2=b,surface=s,line=l,shadow=h,text=i,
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


ICONS=('Fins','Celestial','Midnight','Sakura','Aurora','Eclipse','Frost','Sunset')

icon_dir=gallery.parent/'icons'

def icon_list():
    result=[]
    for f in sorted(icon_dir.glob('*.png')):
        if not f.is_file() or f.is_symlink() or not re.fullmatch('[a-f0-9]{64}',f.stem): continue
        try: title=f.with_suffix('.txt').read_text()[:36]
        except (OSError,UnicodeError): title='Icon'
        result.append(dict(id='png'+f.stem,title=title,image=f.as_uri()))
    return result

def known_icon(key):
    return key in ICONS or (isinstance(key,str) and any(item['id']==key for item in icon_list()))

def import_icon():
    from PIL import Image
    from io import BytesIO
    dialog=subprocess.run(['zenity','--file-selection','--title=Add workspace icon','--file-filter=PNG | *.png *.PNG'],capture_output=True,text=True)
    if dialog.returncode: return None
    path=Path(dialog.stdout.rstrip(chr(10)))
    if not path.is_file() or path.stat().st_size>8*1024**2:
        raise ValueError('Choose a PNG up to 8 MiB.')
    with Image.open(path,formats=['PNG']) as source:
        if max(source.size)>4096 or source.is_animated:
            raise ValueError('Choose a still PNG up to 4096 × 4096.')
        image=source.convert('RGBA')
    bounds=image.getchannel('A').getbbox()
    if not bounds: raise ValueError('The icon is fully transparent.')
    image=image.crop(bounds)
    image.thumbnail((96,96),Image.Resampling.LANCZOS)
    image.info.clear()
    data=BytesIO()
    image.save(data,format='PNG')
    buf=data.getvalue()
    key=hashlib.sha256(buf).hexdigest()
    return key,buf,(' '.join(path.stem.split())[:36] or 'Icon')

def workspace_icon(selection):
    if not re.fullmatch(r'saved:[0-9a-f]{24}',selection or ''): return ''
    try:
        icon=json.loads((gallery/(selection[6:]+'.json')).read_text()).get('workspaceIcon')
        return icon if known_icon(icon) else ''
    except (OSError,ValueError,AttributeError):
        return ''

def set_icon(action,selection):
    match=re.fullmatch(r'icon:([0-9a-f]{24}):([A-Za-z]+|png[0-9a-f]{64})',action)
    if not match or 'saved:'+match[1]!=selection or (match[2] not in ('Auto','Import') and not known_icon(match[2])):
        raise ValueError('Choose an icon for the current saved theme.')
    meta=gallery/(match[1]+'.json')
    old=meta.read_bytes()
    stat=meta.stat()
    times=(stat.st_atime_ns,stat.st_mtime_ns)
    record=json.loads(old)
    palette=root/'palette.json'
    before=palette.read_bytes()
    state=json.loads(before)
    choice=match[2]
    pending=None
    if choice=='Import':
        pending=import_icon()
        if not pending: return
        choice='png'+pending[0]
    if palette.read_bytes()!=before or state.get('selection')!=selection or rotation(wall)[1]!=selection or meta.read_bytes()!=old:
        raise ValueError('Wallpaper changed. Try again.')
    if pending:
        key,buf,title=pending
        icon_dir.mkdir(parents=True,exist_ok=True)
        target=icon_dir/(key+'.png')
        if not target.exists():
            write(target.with_suffix('.txt'),title.encode())
            write(target,buf)
    state['userIcons']=icon_list()
    if choice=='Auto': record.pop('workspaceIcon',None)
    else: record['workspaceIcon']=choice
    state['workspaceIcon']=record.get('workspaceIcon','')
    updated=json.dumps(record).encode()
    write(meta,updated)
    try:
        os.utime(meta,ns=times)
        if palette.read_bytes()!=before: raise ValueError('Theme changed. Try again.')
        write(palette,json.dumps(state).encode())
    except Exception:
        if meta.read_bytes()==updated:
            write(meta,old)
            os.utime(meta,ns=times)
        raise
    print(json.dumps(state),flush=True)

def paper_zoom(selection):
    if not re.fullmatch(r'saved:[0-9a-f]{24}', selection or ''): return 100
    try:
        value=json.loads((gallery/(selection[6:]+'.json')).read_text()).get('frameZoom',100)
        return value if type(value) is int and 75<=value<=150 else 100
    except (ValueError,OSError,AttributeError): return 100

def zoom_file(file,width,height,percent):
    from PIL import Image,ImageOps,ImageFilter
    if percent==100: return file
    cache.mkdir(parents=True,exist_ok=True)
    target=cache/f'zoom-{width}x{height}.png'
    with Image.open(file) as src:
        picture=src.convert('RGBA')
        base=Image.new('RGB',picture.size,'#fff6e9')
        base.paste(picture,mask=picture.getchannel('A'))
    scale=min(width/base.width,height/base.height)*percent/100
    size=(max(1,round(base.width*scale)),max(1,round(base.height*scale)))
    scaled=base.resize(size,Image.Resampling.LANCZOS)
    if size[0]<width or size[1]<height:
        small=ImageOps.fit(base,(max(1,width//8),max(1,height//8)))
        frame=small.filter(ImageFilter.GaussianBlur(5)).resize((width,height),Image.Resampling.BICUBIC)
    else:
        frame=Image.new('RGB',(width,height))
    frame.paste(scaled,((width-size[0])//2,(height-size[1])//2))
    with tempfile.TemporaryDirectory(dir=cache) as tmp:
        out=Path(tmp)/'frame.png'
        frame.save(out,compress_level=1)
        os.replace(out,target)
    return target

def set_paper_zoom(action,selection,image,p):
    match=re.fullmatch(r'zoom:([0-9a-f]{24}):([0-9]{2,3})',action)
    if not match or 'saved:'+match[1]!=selection or not image:
        raise ValueError('Select the saved wallpaper again.')
    percent=int(match[2])
    if not 75<=percent<=150: raise ValueError('Zoom must be 75–150%.')
    meta=gallery/(match[1]+'.json')
    original=meta.read_bytes()
    record=json.loads(original)
    stamp=meta.stat().st_mtime_ns
    previous=paper_zoom(selection)
    state=json.loads((root/'palette.json').read_text())
    if state.get('selection')!=selection: raise ValueError('Wallpaper changed. Try again.')
    try:
        display(image,p,percent)
        if rotation(wall)[1]!=selection or meta.read_bytes()!=original:
            raise ValueError('Wallpaper changed. Try again.')
        record['frameZoom']=percent
        write(meta,json.dumps(record).encode())
        os.utime(meta,ns=(stamp,stamp))
        state['frameZoom']=percent
        write(root/'palette.json',json.dumps(state).encode())
    except Exception:
        if meta.read_bytes()==json.dumps(record).encode():
            write(meta,original)
            os.utime(meta,ns=(stamp,stamp))
        if rotation(wall)[1]==selection: display(wall,p,previous)
        raise
    print(json.dumps(state),flush=True)

def adjust_saved(action, selection, image):
    import time
    from PIL import Image
    if not re.fullmatch(r'saved:[0-9a-f]{24}',selection) or not image:
        raise ValueError('Select a saved custom wallpaper first.')
    key=selection[6:]
    png=gallery/(key+'.png')
    meta=gallery/(key+'.json')
    data=json.loads(meta.read_text())
    before=png.read_bytes()
    if before!=image.read_bytes(): raise ValueError('Select the saved wallpaper again.')
    original=gallery/'.framing'/key
    original.mkdir(parents=True,exist_ok=True)
    source=original/'base.png'
    if not source.exists() or data.get('frameHash')!=digest(png):
        write(source,before)
        data['frameX']=0
    offset=0
    if action=='replace-png':
        dialog=subprocess.run(['zenity','--file-selection','--title=Replace '+data['title'],'--file-filter=PNG | *.png *.PNG'],capture_output=True,text=True)
        if dialog.returncode: return
        choice=Path(dialog.stdout.rstrip('\n'))
        with Image.open(choice,formats=['PNG']) as check: check.load()
        after=choice.read_bytes()
        if after==before: return
    elif action=='position-x':
        dialog=subprocess.run(['zenity','--scale','--title=Wallpaper position','--text=Shift as a percentage of image width. Negative moves left. The opposite edge stretches to fill.','--min-value=-25','--max-value=25','--step=1','--value='+str(data.get('frameX',0))],capture_output=True,text=True)
        if dialog.returncode: return
        offset=int(dialog.stdout.strip())
        if not -25<=offset<=25: raise ValueError('Invalid offset')
    if action!='replace-png':
        after=source.read_bytes()
        if offset:
            with Image.open(source) as src: w,h=src.size
            if w<h or w<32: raise ValueError('Position is available for landscape wallpapers.')
            shift=round(w*abs(offset)/100)
            # Stretch only a strip of the background. Keep subjects at original scale.
            a,b=round(w*.65),round(w*.7875)
            flip=['-flop'] if offset>0 else []
            with tempfile.TemporaryDirectory(dir=original) as temp:
                dest=Path(temp)/'result.png'
                args=['magick',str(source)+'[0]',*flip]
                for x,width in [(shift,a-shift),(a,b-a),(b,w-b)]:
                    args.extend(['(','-clone','0','-crop',f'{width}x{h}+{x}+0','+repage'])
                    if x==a: args.extend(['-resize',f'{width+shift}x{h}!'])
                    args.append(')')
                subprocess.run(args+['-delete','0','+append',*flip,str(dest)],check=True)
                after=dest.read_bytes()
    if png.read_bytes()!=before or wall.read_bytes()!=before or rotation(wall)[1]!=selection:
        raise ValueError('Wallpaper changed while editing. Try again.')
    if after==before:
        if action=='reset-x' and paper_zoom(selection)!=100:
            set_paper_zoom('zoom:'+key+':100',selection,image,json.loads(profile.read_text()))
        return
    backup=original/str(time.time_ns())
    backup.mkdir()
    oldmeta=meta.read_bytes()
    oldbase=source.read_bytes()
    write(backup/'previous.png',before)
    write(backup/'theme.json',oldmeta)
    if action=='replace-png': write(backup/'base.png',oldbase)
    if action in ('reset-x','replace-png'): data['frameZoom']=100
    data['frameX']=offset
    data['frameHash']=data['source']=hashlib.sha256(after).hexdigest()
    timestamp=meta.stat().st_mtime_ns
    try:
        if action=='replace-png': write(source,after)
        write(png,after)
        write(wall,after)
        write(meta,json.dumps(data).encode())
        os.utime(meta,ns=(timestamp,timestamp))
        main('restore')
    except BaseException:
        write(png,before)
        write(wall,before)
        write(meta,oldmeta)
        write(source,oldbase)
        raise


def main(action):
    p=json.loads(profile.read_text())
    image=wall if wall.exists() else None
    imported=False
    choices,selection=rotation(image) if action!='init' else ([], '')
    if action.startswith('icon:'): return set_icon(action,selection)
    if action.startswith('zoom:'): return set_paper_zoom(action,selection,image,p)
    if action in ('position-x','reset-x','replace-png'):
        return adjust_saved(action,selection,image)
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
            display(image,p,100 if imported else paper_zoom(selection))
            if imported:
                selection=remember(image,p,image.stem)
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
