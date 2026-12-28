#!/usr/bin/env python3
"""Kōkei Studio for Alpha 1. Install with python3, --preview, --check, --open or --undo."""
import argparse,os,re,json,subprocess,tempfile,sys,shutil,time,platform,datetime,fcntl
from pathlib import Path
from contextlib import contextmanager
from PySide6.QtCore import QObject,Slot,QUrl,Qt,QSettings,QTimer,QLockFile
from PySide6.QtGui import QFontDatabase,QColor
from PySide6.QtWidgets import QApplication,QMessageBox,QColorDialog
from PySide6.QtQuick import QQuickView
home=Path.home()
live=home/'.local/share/kairo-kokei-alpha1'
project=home/'Projects/Kairo-Kokei-Alpha1'
cfg=live/'session/config.kdl'
state=home/'.local/state/kairo-kokei'
prefs=home/'.config/kairo-kokei/studio.json'
stereo=state/'stereo.ini'
appfile=live/'session/kokei_studio.py'
intro=home/'.local/share/kairo-kokei-intro/start.py'
sys.path.insert(0,str(live))
if not (live/'rolls.py').is_file():sys.exit('Install Kōkei Film Studio first.')
import rolls
bind=r'    Mod+I repeat=false hotkey-overlay-title="Kōkei Studio" { spawn "sh" "-c" "exec python3 \"$HOME/.local/share/kairo-kokei-alpha1/session/kokei_studio.py\" --open"; }'
defaults=dict(font='DotMatrix Mono',size=15,opacity=100)
def run(*args):
    a=subprocess.run(args,capture_output=True,text=True,timeout=8)
    if a.returncode:raise ValueError((a.stderr or a.stdout or 'Command failed')[-550:])
    return a.stdout
def read(p):return p.read_bytes() if p.exists() else None
def write(p,b):
    if p.is_symlink():raise ValueError('Refusing to replace symlink '+str(p))
    if b is None:p.unlink(missing_ok=True);return
    p.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=p.parent,delete=False) as f:f.write(b)
    if p.exists():os.chmod(f.name,p.stat().st_mode & 0o777)
    os.replace(f.name,p)
@contextmanager
def transaction(changes):
    old={}
    try:
        for p,b in changes.items():
            prev=read(p)
            if b==prev:continue
            old[p]=prev
            write(p,b)
        yield
    except BaseException:
        for p,b in reversed(old.items()):write(p,b)
        raise
def validate(p,b):
    with tempfile.NamedTemporaryFile(dir=p.parent,suffix=p.suffix) as f:
        f.write(b);f.flush()
        if p.suffix=='.kdl':run('niri','validate','-c',f.name)
        else:
            from PySide6.QtCore import QLibraryInfo
            exe=Path(QLibraryInfo.path(QLibraryInfo.BinariesPath))/'qmlformat'
            if not exe.exists():exe=shutil.which('pyside6-qmlformat') or '/usr/lib/qt6/bin/qmlformat'
            run(str(exe),f.name)
rule='\n// Kokei Studio window\nwindow-rule {\n    match app-id=r#"^kokei-studio$"#\n    open-floating true\n}\n'
def applications():
    out={}
    roots=[Path(os.environ.get("XDG_DATA_HOME",home/".local/share"))]+[Path(x) for x in os.environ.get("XDG_DATA_DIRS","/usr/local/share:/usr/share").split(':') if x]
    for folder in roots:
        for f in (folder/'applications').glob('*.desktop'):
            if not re.fullmatch(r'[\w.+-]+\.desktop',f.name):continue
            try:
                text=f.read_text(errors='replace')
                if not re.search('(?m)^Type=Application$',text) or re.search('(?mi)^(?:Hidden|NoDisplay)=true$',text):continue
                name=re.search('(?m)^Name=(.+)$',text)
                if name:out.setdefault(name[1]+' / '+f.stem,str(f))
            except OSError:pass
    return dict(sorted(out.items(),key=lambda x:x[0].lower()))
def startup(s):
    return [json.loads(x) for x in re.findall(r'(?m)^spawn-at-startup "gio" "launch" (".*") // Studio app$',s)]
def binding(s,undo):
    s=s.replace(rule,'')
    if not undo:s+=rule
    if bind in s:s=s.replace(bind+'\n','')
    s=s.replace('    // studio-previous: ','')
    if undo:return s
    matches=list(re.finditer(r'(?im)^[ \t]*(?:Mod|Super|Mod4)\+I(?=\s|\{).*$',s))
    if matches:
        if len(matches)>1 or not matches[0][0].rstrip().endswith('}'):
            raise ValueError('Multi-line or duplicate Super+I. Keep the binding and run --open manually.')
        m=matches[0]
        print('Preserving existing shortcut as a comment:',m[0])
        return s[:m.start()]+bind+'\n    // studio-previous: '+m[0]+s[m.end():]
    m=re.search(r'(?m)^[ \t]*binds[ \t]*\{[ \t]*\n',s)
    if not m:raise ValueError('No binds block found')
    return s[:m.end()]+bind+'\n'+s[m.end():]
def install(mode):
    undo=mode=='undo'
    changes={}
    if not cfg.is_file():raise ValueError('Missing '+str(cfg))
    for root in dict.fromkeys([live.resolve(),project.resolve()]):
        k=root/'session/config.kdl'
        if not k.exists():continue
        p=k.parent/appfile.name
        if p.exists() and read(p)!=read(Path(__file__)):raise ValueError('Different Studio already installed at '+str(p))
        s=k.read_text()
        b=binding(s,undo).encode()
        validate(k,b)
        if not undo:
            backup=k.with_name('config.kdl.before-studio')
            if not backup.exists():changes[backup]=read(k)
            changes[p]=read(Path(__file__))
        changes[k]=b
        if undo:changes[p]=None
    validate(live/'Studio.qml',UI.encode())
    if mode=='check':print('Studio QML and session configs valid.');return
    if undo and appfile.exists():changes[prefs]=None
    if undo and appfile.exists():
        q=live/'shell.qml'
        if q.exists() and '// studio-ink' in q.read_text():
            changes[q]=patch(q.read_text(),True).encode()
            validate(q,changes[q])
    with transaction(changes):pass
    print('Studio removed. Saved settings retained.' if undo else 'Kōkei Studio installed. Press Super+I.')
    if os.getenv('NIRI_SOCKET') and os.getenv('NIRI_CONFIG')==str(cfg):
        try:run('niri','msg','action','load-config-file')
        except Exception as e:print('Use next login for the shortcut.',e)
def patch(s,undo=False,values=None):
    # Preserve exact original declarations, including spacing.
    if undo:
        if '// studio-ink' in s and s.count('// studio-ink')!=2:raise ValueError('Studio markers changed. Check shell.qml.')
        s=re.sub(r'(?m)^([ \t]*)// studio-ink (.+)\n.*$',lambda m:m[1]+m[2],s)
        return s
    if '// studio-ink' in s:return s
    start=re.search(r'component\s+Ink\s*:\s*Text\s*\{',s)
    bar=re.search(r'id:\s*strip\b',s)
    if not start or not bar:raise ValueError('Unknown shell layout. Font and opacity were left unchanged.')
    edits=[]
    for off,pat,kind in [(start.end(),r'font\.family:\s*"DotMatrix Mono".*font\.pixelSize:\s*15\b','font'),(bar.end(),r'color:\s*(?:shell\.baseColor|"#0b0a09")\s*$','alpha')]:
        m=re.search(r'(?m)^([ \t]*)('+pat.rstrip('$').removesuffix(r'\s*')+r'.*)$',s[off:off+500])
        if not m:raise ValueError('Unrecognised '+kind+' declaration. No changes made.')
        a,b=m.span()
        indent,line=m.groups()
        if kind=='font':
            new=re.sub(r'font\.family:\s*"DotMatrix Mono"','font.family: '+json.dumps(values['font']),line)
            new=re.sub(r'font\.pixelSize:\s*15\b','font.pixelSize: '+str(values['size']),new)
        else:
            if not re.fullmatch(r'color:\s*(?:shell\.baseColor|"#0b0a09")\s*;?\s*',line):raise ValueError('Unexpected bar colour.')
            c=line.split(':',1)[1].strip().rstrip(';')
            new=f'color: Qt.rgba(shell.baseColor.r,shell.baseColor.g,shell.baseColor.b, {values["opacity"]/100:.2f})'
        edits.append((off+a,off+b,indent+'// studio-ink '+line+'\n'+indent+new))
    for a,b,t in sorted(edits,reverse=True):s=s[:a]+t+s[b:]
    return s
def block(s,name):
    # Only touch the familiar, multi-line Kōkei blocks.
    pat=r'(?m)^([ \t]*)'+re.escape(name)+r'[ \t]*\{[ \t]*(?://.*)?\n'
    m=re.search(pat,s)
    if not m:return None
    end=re.search(r'(?m)^'+m[1]+r'\}',s[m.end():])
    if not end:raise ValueError('Cannot locate end of '+name)
    return m.end(),m.end()+end.start(),m[1]+'    '
def option(s,path,key,v=None,put=False):
    if path:
        pos=block(s,path[0])
        if not pos:
            if not put:return None
            if re.search(r'(?m)^\s*'+re.escape(path[0])+r'\s*\{',s):raise ValueError('Expand the '+path[0]+' block first.')
            if len(path)>1:raise ValueError('Missing '+path[0]+' block.')
            return s+'\n'+path[0]+' {\n    '+key+v+'\n}\n' if v is not None else s
        a,b,indent=pos
        if len(path)>1:
            if put and not block(s[a:b],path[1]) and v is not None:
                return s[:a]+indent+path[1]+' {\n'+indent+'    '+key+v+'\n'+indent+'}\n'+s[a:]
            result=option(s[a:b],path[1:],key,v,put)
            return s[:a]+result+s[b:] if put else result
        body=s[a:b]
        m=re.search(r'(?m)^([ \t]*)'+re.escape(key)+r'(?=[ \t;\n]|$)([^\n]*)\n',body)
        if not put:return None if m is None else m[2].split('//')[0].strip().rstrip(';')
        if m:
            a+=m.start();b=a+len(m[0]);indent=m[1]
        else:b=a
        return s[:a]+('' if v is None else indent+key+v+'\n')+s[b:]
spec={
 'repeatRate':(['input','keyboard'],'repeat-rate',25),
 'repeatDelay':(['input','keyboard'],'repeat-delay',600),
 'hover':(['input'],'focus-follows-mouse',False),
 'tap':(['input','touchpad'],'tap',False),
 'natural':(['input','touchpad'],'natural-scroll',False),
 'speed':(['input','mouse'],'accel-speed',0.0),
 'cursor':(['cursor'],'xcursor-size',24),
 'gaps':(['layout'],'gaps',16),
 'ring':(['layout','focus-ring'],'width',2),
 'slow':(['animations'],'slowdown',1.0)}
def settings(s):
    out={"apps":startup(s)}
    for k,(path,key,d) in spec.items():
        raw=option(s,path,key)
        out[k]=raw is not None if type(d)==bool else float(raw or d)
    out['intro']=bool(re.search(r'(?m)^\s*spawn-at-startup .*kairo-kokei-intro/start.py',s))
    out['lyrics']=QSettings(str(stereo),QSettings.IniFormat).value('lyricsOnline',True,type=bool)
    out.update(defaults)
    if prefs.exists():out.update(json.loads(prefs.read_text()))
    return out
def edit(s,old,new):
    for k,(path,key,d) in spec.items():
        if old[k]==new[k]:continue
        v=('' if new[k] else None) if type(d)==bool else ' '+format(float(new[k]),'.4g')
        s=option(s,path,key,v,True)
    if old['apps']!=new['apps']:
        allowed=set(applications().values())|set(old['apps'])
        if not shutil.which('gio') or not set(new['apps'])<=allowed:raise ValueError('App unavailable or gio missing.')
        s=re.sub(r'(?m)^spawn-at-startup "gio" "launch" ".*" // Studio app$\n?', '',s)
        s=s.rstrip()+'\n'+''.join('spawn-at-startup "gio" "launch" '+json.dumps(f,ensure_ascii=False)+' // Studio app\n' for f in new['apps'])
    if old['intro']!=new['intro']:
        s,n=re.subn(r'(?m)^(?:// studio-off )?(spawn-at-startup .*kairo-kokei-intro/start.py.*)$',lambda m:('' if new['intro'] else '// studio-off ')+m[1],s)
        if n!=1:raise ValueError('Frame Zero hook missing. Install Frame Zero first.')
    return s
def outputs():
    try:raw=json.loads(run('niri','msg','-j','outputs'))
    except Exception:return []
    items=[]
    for k,d in raw.items():
        area=d.get('logical')
        if not area or d['current_mode'] is None or not re.fullmatch('[a-zA-Z0-9_.-]+',k):continue
        modes=[f"{m['width']}x{m['height']}@{m['refresh_rate']/1000:g}" for m in d['modes']]
        items.append(dict(name=k,modes=modes,mode=modes[d['current_mode']],scale=area['scale'],x=area['x'],y=area['y']))
    return items
def trial(old,new):
    # The child survives Studio closing. Restore only the exact trial configuration.
    with tempfile.TemporaryDirectory() as temp:
        ack=Path(temp)/'ok'
        validate(cfg,new)
        backup=cfg.with_name('config.kdl.before-display-test')
        write(backup,old)
        proc=subprocess.Popen([sys.executable,'-c',"""import sys,time,os,hashlib,tempfile
from pathlib import Path
p,b,ack=map(Path,sys.argv[1:4])
original=b.read_bytes()
print('ready',flush=True)
for i in range(200):
 if ack.is_file():sys.exit()
 time.sleep(.1)
if hashlib.sha256(p.read_bytes()).hexdigest()==sys.argv[4]:
 with tempfile.NamedTemporaryFile(dir=p.parent,delete=False) as f:f.write(original)
 os.replace(f.name,p)
""",str(cfg),str(backup),str(ack),__import__('hashlib').sha256(new).hexdigest()],stdout=subprocess.PIPE,start_new_session=True)
        if proc.stdout.readline()!=b'ready\n':raise ValueError('Cannot start rollback timer')
        write(cfg,new)
        box=QMessageBox(QMessageBox.Question,'Kōkei Studio','Keep this display layout? Reverting in 15 seconds.',QMessageBox.Yes|QMessageBox.No)
        box.setDefaultButton(QMessageBox.No)
        QTimer.singleShot(15000,box.reject)
        ok=box.exec()==QMessageBox.Yes and read(cfg)==new and proc.poll() is None
        if not ok and read(cfg)==new:write(cfg,old)
        ack.touch();proc.wait(timeout=2)
        return ok and read(cfg)==new
def about():
    def info(args):
        try:return run(*args).strip()
        except Exception:return 'Unavailable'
    cpu=next((s.split(':')[-1].strip() for s in Path('/proc/cpuinfo').read_text().splitlines() if s.startswith('model name')),platform.machine())
    mem=int(Path('/proc/meminfo').read_text().split()[1])/1048576
    return [platform.freedesktop_os_release().get('PRETTY_NAME','Linux'),platform.release(),cpu,f'{mem:.1f} GiB',info(['niri','--version']),platform.python_version()]
class Bridge(QObject):
    def __init__(self,preview):
        super().__init__()
        self.preview=preview
        self.raw=cfg.read_text()
        self.old=settings(self.raw)
        self.book=rolls.load()
        self.frames=rolls.frames(self.book)
        self.mon=outputs()
    @Slot(str,result=str)
    def colour(self,initial):
        c=QColorDialog.getColor(QColor(initial),None,'Roll accent')
        return c.name() if c.isValid() else initial
    @Slot(str,result=str)
    def action(self,key):
        try:
            if self.preview and key!='intro':return 'Preview only. No changes made.'
            cmds={'sheet':[live/'choose.py'],'intro':[intro,'--preview'],'lock':[live/'session/darkroom.py','--lock'],'dark':[live/'session/darkroom.py','--preview']}
            if key=='folder':
                folder=home/'.local/share/kairo-kokei/lyrics'
                folder.mkdir(exist_ok=True,parents=True)
                subprocess.Popen(['xdg-open',str(folder)])
            elif key in cmds:
                if not cmds[key][0].is_file():raise ValueError('Component missing')
                subprocess.Popen([sys.executable,*cmds[key]],cwd=live)
                if key=='sheet':QTimer.singleShot(0,QApplication.quit)
            else:run('playerctl',key)
            return ''
        except Exception as e:return str(e)
    @Slot(str,result=str)
    def display(self,payload):
        if self.preview:return 'Preview only. Layout unchanged.'
        try:
            if os.getenv('NIRI_CONFIG') and Path(os.environ['NIRI_CONFIG']).resolve()!=cfg.resolve():raise ValueError('Use Displays from the Kōkei session.')
            if cfg.read_text()!=self.raw:raise ValueError('Config changed. Reopen Studio.')
            s=self.raw
            for d,base in zip(json.loads(payload),self.mon,strict=True):
                if d==base:continue
                name=base['name']
                if d['mode'] not in base['modes']:raise ValueError('Unknown mode')
                # One owned block per connector. Never replace manual output rules.
                tag='// Studio display '+name+'\n'
                s=re.sub(re.escape(tag)+r'output "[^"]+" \{[^{}]*\}\n','',s)
                if re.search(r'(?m)^\s*output\s+"?'+re.escape(name)+r'["\s]',s):raise ValueError('Existing manual output rule for '+name+' left intact.')
                s+=f'\n{tag}output "{name}" {{\n    mode "{d["mode"]}"\n    scale {float(d["scale"]):g}\n    position x={int(d["x"])} y={int(d["y"])}\n}}\n'
            if s==self.raw:return 'No display changes.'
            if trial(self.raw.encode(),s.encode()):
                self.raw=s;self.mon=json.loads(payload)
                return 'Layout saved.'
            return 'Layout reverted. Reopen Studio to refresh.'
        except Exception as e:return str(e)
    @Slot(str,int,str,result=str)
    def apply(self,payload,i,accent):
        try:
            new=json.loads(payload)
            if cfg.read_text()!=self.raw or settings(self.raw)!=self.old:raise ValueError('Settings changed externally. Reopen Studio.')
            if rolls.load()!=self.book:raise ValueError('Roll changed. Reopen Studio.')
            if not 0<=i<len(self.frames):raise ValueError('Unknown frame')
            t=self.frames[i]
            copy=accent.lower()!=t['accent'].lower()
            if copy:
                t=rolls.valid(dict(t,accent=accent))
                names={r['name'].lower() for r in self.frames}
                for num in range(1,10000):
                    name=t['name'][:10]+' '+str(num)
                    if name.lower() not in names:break
                t['name']=name
            if not isinstance(new['font'],str) or len(new['font'])>180:raise ValueError('Unknown font.')
            s=edit(self.raw,self.old,new)
            changes={}
            if s!=self.raw:
                validate(cfg,s.encode())
                changes[cfg]=s.encode()
            if any(new[k]!=self.old[k] for k in defaults):
                q=live/'shell.qml'
                original=patch(q.read_text(),True)
                updated=patch(original,values=new)
                validate(q,updated.encode())
                backup=q.with_name('shell.qml.before-studio')
                if not backup.exists():changes[backup]=read(q)
                changes[prefs]=json.dumps({k:new[k] for k in defaults}).encode()
                changes[q]=updated.encode()
            if new['lyrics']!=self.old['lyrics']:
                with tempfile.TemporaryDirectory() as td:
                    p=Path(td)/'stereo.ini'
                    if stereo.exists():shutil.copyfile(stereo,p)
                    st=QSettings(str(p),QSettings.IniFormat)
                    st.setValue('lyricsOnline',new['lyrics']);st.sync()
                    changes[stereo]=p.read_bytes()
            if self.preview:return 'Preview validated. No changes written.'
            if changes:
                backup=cfg.with_name('config.kdl.before-studio-settings')
                if not backup.exists():changes[backup]=read(cfg)
            with transaction(changes):
                if copy or i!=self.book['index']:
                    with rolls.change() as d:
                        if d!=self.book:raise ValueError('Roll changed. Reopen Studio.')
                        if copy:d['custom'].append(t)
                        d['index']=len(self.frames) if copy else i
            self.raw=s;self.old=settings(s);self.book=rolls.load()
            self.frames=rolls.frames(self.book)
            if copy:
                QMessageBox.information(None,'Kōkei Studio','Saved personal frame '+t['name']+'. Reopen Studio to see the updated roll.')
                QTimer.singleShot(0,QApplication.quit)
                return ''
            return 'Saved. Stereo preferences load on shell restart.' if stereo in changes else 'Settings saved.'
        except Exception as e:return str(e)

UI=r'''import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
Item {
 id:root
 focus:true
 Keys.onEscapePressed: Qt.quit()
 Rectangle{
 id:page;width:1260;height:740;anchors.centerIn:parent;scale:Math.min(root.width/1260,root.height/740);color:frame.base
 property var catalog:JSON.parse(initial)
 property int tab:0
 property var options:catalog.options
 property var displays:catalog.displays
 property int monitor:0
 property var screens:displays[monitor] || {}
 property int idx:catalog.index
 property var frame:catalog.frames[idx]
 property string path:catalog.path
 property color red:frame.accent;onIdxChanged:red=frame.accent
 property color ink:frame.ink
 property color dim:"#aaa8a3"
 property string message:""
 property var names:["Appearance","Displays","Input","Motion","Stereo","Session","About"]
 property date now:new Date()
 Timer{interval:1000;running:true;repeat:true;onTriggered:page.now=new Date()}
 function pad(n){return ("0"+n).slice(-2)}
 function change(k,v){options=Object.assign({},options,{[k]:v})}
 function screenChange(k,v){let a=displays.slice();a[monitor]=Object.assign({},screens,{[k]:v});displays=a}
 function report(s){message=s;if(s.length>75)warn.open();else clear.restart()}
 Timer{id:clear;interval:4800;onTriggered:page.message=""}
 Dialog{id:warn;anchors.centerIn:parent;width:620;modal:true;standardButtons:Dialog.Ok;contentItem:Text{wrapMode:Text.Wrap;text:page.message;color:"white";font.pixelSize:16;textFormat:Text.PlainText}background:Rectangle{color:"#151517";border.color:page.red}}
 component Hit:MouseArea{anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor}
 FontLoader{id:dot;source:page.path+"DotMatrixMono-Regular.ttf"}
 component T:Text{font.family:dot.name;font.pixelSize:16;color:page.ink;verticalAlignment:Text.AlignVCenter}
 component L:Rectangle{color:"#39393b";height:1;width:parent.width}
 component Btn:Rectangle{ signal go();opacity:enabled?1:0.45;Hit{id:hit;onClicked:parent.go()}
 property string title;property bool hot:false
 height:36;width:130;color:hot?page.red:hit.containsMouse?"#343436":"#171719";border.color:hot?page.red:"#515153"
 T{anchors.centerIn:parent;text:parent.title;font.pixelSize:15;color:parent.hot?"#090909":page.ink}
 }
 Rectangle{width:parent.width;height:58;color:"#0b0b0c"}
 Row{x:24;y:21;spacing:4;Repeater{model:3;Rectangle{width:4;height:16;rotation:20;color:page.red}}}
 T{x:64;y:0;height:58;text:"KŌKEI   /   STUDIO";font.pixelSize:19;font.letterSpacing:1}
 T{x:700;width:485;horizontalAlignment:Text.AlignRight;height:58;text:(page.catalog.preview?"PREVIEW    /    ":"")+"ROLL "+page.pad(1+Math.floor(page.idx/6))+"   /   "+page.pad(page.idx+1)+"  "+page.frame.name.toUpperCase();color:page.red}
 T{x:1217;height:58;Hit{onClicked:Qt.quit()}text:"×";font.pixelSize:26}
 L{y:57}
 Rectangle{y:58;width:236;height:682;color:"#141416"}
 L{x:235;y:58;width:1;height:682}
 T{x:22;y:88;text:"PREFERENCES";font.letterSpacing:2;font.pixelSize:14;color:page.dim}
 Column{x:14;y:126;spacing:6
 Repeater{model:["Appearance","Displays","Input","Motion","Stereo","Session","About"]
 Rectangle{required property int index;required property string modelData
 Hit{onClicked:{page.tab=parent.index;page.message=""}}width:207;height:46;color:index===page.tab?page.red:"transparent"
 T{x:14;height:46;text:"0"+(parent.index+1);color:parent.index===page.tab?"#101012":page.dim;font.pixelSize:14}
 T{x:50;height:46;text:parent.modelData;color:parent.index===page.tab?"#101012":page.ink;font.pixelSize:18}
 }}}
 Item{x:24;y:613
 Repeater{model:64;Rectangle{required property int index;property int c:index%8;property real d:Math.abs(Math.floor(index/8)-3.5);visible:c<2 || c>=d+1.5 && c<=d+3.5;x:c*6;y:Math.floor(index/8)*6;width:5;height:5;color:page.red}}
 T{y:65;text:"KAIRO  KŌKEI";font.letterSpacing:2}
 T{y:88;text:"ALPHA  01";color:page.dim;font.pixelSize:13}
 }
 Item{x:268;y:58;width:960;height:682
 T{y:22;text:page.names[page.tab];font.pixelSize:32}
 Item{visible:page.tab===0;width:960;height:607
 Btn{x:774;y:22;width:186;title:"CONTACT SHEET  >";onGo:page.report(bridge.action("sheet"))}
 Btn{x:550;y:22;width:42;title:"<";enabled:page.idx>=6;onGo:page.idx=(Math.floor(page.idx/6)-1)*6}
 T{x:610;y:22;height:36;text:"ROLL "+page.pad(1+Math.floor(page.idx/6))}
 Btn{x:712;y:22;width:42;title:">";enabled:(Math.floor(page.idx/6)+1)*6<page.catalog.frames.length;onGo:page.idx=(Math.floor(page.idx/6)+1)*6}
 Rectangle{y:76;width:960;height:246;color:"black";border.color:"#4a4745"
 Image{x:1;y:1;width:958;height:244;source:page.frame.image;sourceSize.width:1280;fillMode:Image.PreserveAspectCrop;clip:true}
 Rectangle{x:1;y:1;width:958;height:244;gradient:Gradient{orientation:Gradient.Horizontal;GradientStop{position:0;color:"#cc000000"}GradientStop{position:0.55;color:"transparent"}GradientStop{position:1;color:"#65000000"}}}
 Repeater{model:2
 Column{x:index===0?9:941;required property int index;y:10;spacing:9
 Repeater{model:14;Rectangle{width:10;height:7;color:"#817c75"}}}}
 T{x:44;y:28;text:"[  DESKTOP PREVIEW  ]";color:page.dim;font.pixelSize:14}
 Row{x:39;y:93
 Repeater{model:[page.pad(page.now.getHours()),":",page.pad(page.now.getMinutes())];T{text:modelData;font.pixelSize:82;color:index===1?page.red:page.ink}}}
 T{x:44;y:190;text:Qt.formatDate(page.now,"ddd  dd  MMM  yyyy").toUpperCase();font.family:page.options.font;font.pixelSize:page.options.size;font.letterSpacing:2}
 T{x:445;y:184;height:32;width:290;horizontalAlignment:Text.AlignRight;text:page.frame.place.toUpperCase()}
 Rectangle{x:750;y:184;width:174;height:32;color:page.red;T{anchors.centerIn:parent;text:page.frame.name.toUpperCase();color:"black";font.pixelSize:15}}
 }
 Row{y:338;spacing:12
 Repeater{model:page.catalog.frames.slice(Math.floor(page.idx/6)*6,Math.floor(page.idx/6)*6+6)
 Rectangle{required property int index;required property var modelData;property int num:Math.floor(page.idx/6)*6+index
 width:150;height:100;color:"#1a1a1c"
 Image{x:2;y:2;width:146;height:66;fillMode:Image.PreserveAspectCrop;clip:true;source:parent.modelData.image;sourceSize.width:300}
 T{x:10;y:68;height:30;width:131;elide:Text.ElideRight;font.pixelSize:14;text:page.pad(parent.num+1)+"  "+parent.modelData.name.toUpperCase();color:parent.modelData.accent}
 Rectangle{anchors.fill:parent;color:"transparent";border.width:parent.num===page.idx?2:1;border.color:parent.num===page.idx?page.red:th.containsMouse?"white":"#383838"}
 Hit{id:th;onClicked:{page.idx=parent.num;page.red=page.frame.accent}}
 }}}
 T{y:461;text:"Panel font";font.pixelSize:18}
 Pick{y:493;width:300;items:page.catalog.fonts;val:page.options.font;onPicked:v=>page.change("font",v)}
 T{x:332;y:461;text:"Text size";font.pixelSize:18}
 Step{x:332;y:493;val:page.options.size;low:12;high:18;onPicked:v=>page.change("size",v)}
 T{x:522;y:461;text:"Accent  /  edits save a new frame";font.pixelSize:16}
 Row{x:522;y:495;spacing:10
 Repeater{model:page.catalog.frames.slice(0,6)
 Rectangle{height:32;width:32;color:modelData.accent;Rectangle{visible:parent.color===page.red;anchors.centerIn:parent;width:8;height:14;rotation:45;color:"transparent";Rectangle{anchors.right:parent.right;width:2;height:14;color:"black"}Rectangle{y:12;width:8;height:2;color:"black"}}Hit{onClicked:page.red=parent.color}}}
 Btn{width:122;height:32;title:String(page.red).toUpperCase();onGo:page.red=bridge.colour(String(page.red))}}
 T{y:552;height:34;text:"Bar opacity";font.pixelSize:18}
 Slider{x:174;y:551;width:696;from:35;to:100;stepSize:1;value:page.options.opacity;onMoved:page.change("opacity",Math.round(value))
 background:Rectangle{x:parent.leftPadding;y:parent.height/2-2;width:parent.availableWidth;height:4;color:"#424244";Rectangle{width:parent.parent.visualPosition*parent.width;height:4;color:page.red}}
 handle:Rectangle{x:parent.leftPadding+parent.visualPosition*(parent.availableWidth-width);y:parent.height/2-8;width:12;height:16;color:page.ink}}
 T{x:910;y:552;height:34;text:page.options.opacity+"%"}
 }
 component Pick:Btn{
 property var items:[];property var val;signal picked(var v)
 title:String(val).slice(0,Math.floor(width/10)-4)+"   v";onGo:menu.open()
 Popup{id:menu;width:parent.width;height:Math.min(225,items.length*36+8);padding:4;y:parent.mapToItem(page,0,0).y>460?-height:parent.height;closePolicy:Popup.CloseOnEscape|Popup.CloseOnPressOutside
 background:Rectangle{color:"#19191b";border.color:"#666"}
 contentItem:ListView{clip:true;model:items;delegate:Btn{width:ListView.view.width;title:String(modelData).slice(0,Math.floor(width/10));hot:modelData===val;onGo:{picked(modelData);menu.close()}} ScrollBar.vertical:ScrollBar{}}
 }}
 component Step:Item{
 property real val:0;property real low:0;property real high:100;property real inc:1;signal picked(real v)
 width:154;height:36
 Btn{width:36;title:"-";enabled:parent.val>parent.low;onGo:parent.picked(Math.max(parent.low,Math.round((parent.val-parent.inc)*100)/100))}
 T{x:36;width:82;height:36;horizontalAlignment:Text.AlignHCenter;text:parent.val}
 Btn{x:118;width:36;title:"+";enabled:parent.val<parent.high;onGo:parent.picked(Math.min(parent.high,Math.round((parent.val+parent.inc)*100)/100))}
 }
 component Line:Item{
 width:960;height:71;property string label;property string help:"";property string key:""
 T{y:9;text:parent.label;font.pixelSize:20}
 T{y:37;text:parent.help;color:page.dim;font.pixelSize:14}
 L{y:65}
 }
 component Toggle:Line{
 Btn{x:805;y:12;width:154;hot:!!page.options[parent.key];title:hot?"ON":"OFF";onGo:page.change(parent.key,!hot)}
 }
 component Numeric:Line{
 property real low;property real high;property real inc:1
 Step{x:805;y:12;low:parent.low;high:parent.high;inc:parent.inc;val:page.options[parent.key];onPicked:v=>page.change(parent.key,v)}
 }
 Column{y:85;visible:page.tab===1
 T{visible:!page.displays.length;text:"No active Niri outputs detected.";color:page.dim}
 Repeater{model:page.displays.length?1:0
 Column{
 Line{label:"Output";help:"Changes are tested separately. Confirm within 15 seconds."
 Pick{x:610;y:10;width:350;items:page.displays.map(d=>d.name);val:page.screens.name;onPicked:v=>page.monitor=items.indexOf(v)}}
 Line{label:"Resolution / refresh rate";help:"Width × height at Hz"
 Pick{x:610;y:10;width:350;items:page.screens.modes;val:page.screens.mode;onPicked:v=>page.screenChange("mode",v)}}
 Line{label:"Scale";help:"Logical display scale"
 Step{x:805;y:10;val:page.screens.scale;low:0.75;high:3;inc:0.05;onPicked:v=>page.screenChange("scale",v)}}
 Repeater{model:["x","y"];Line{label:index?"Vertical position":"Horizontal position";help:"Logical pixels"
 TextField{x:805;y:10;width:154;height:36;text:String(page.screens[modelData]);validator:IntValidator{bottom:-32768;top:32768} onTextEdited:if(acceptableInput)page.screenChange(modelData,Number(text))}}}
 T{height:60;text:page.displays.map(d=>d.name+"  ("+d.x+", "+d.y+")").join("      /      ");color:page.red}
 Btn{title:"TEST LAYOUT";hot:true;width:180;onGo:page.report(bridge.display(JSON.stringify(page.displays)))}
 }}}
 Column{y:85;visible:page.tab===2
 Toggle{label:"Focus follows mouse";key:"hover";help:"Activate the window under the pointer."}
 Toggle{label:"Tap to click";key:"tap";help:"Touchpad"}
 Toggle{label:"Natural scrolling";key:"natural";help:"Touchpad"}
 Numeric{label:"Mouse acceleration";key:"speed";low:-1;high:1;inc:0.1;help:"−1 to +1"}
 Numeric{label:"Keyboard repeat rate";key:"repeatRate";low:1;high:80;help:"Characters per second"}
 Numeric{label:"Keyboard delay";key:"repeatDelay";low:100;high:1200;inc:25;help:"Milliseconds before repeating"}
 Numeric{label:"Cursor size";key:"cursor";low:12;high:80;inc:2;help:"Keep the current cursor theme."}
 }
 Column{y:85;visible:page.tab===3
 Numeric{label:"Window gaps";key:"gaps";high:64;help:"Logical pixels between tiles"}
 Numeric{label:"Focus ring";key:"ring";low:1;high:10;help:"Border width in pixels"}
 Numeric{label:"Animation duration multiplier";key:"slow";low:0.1;high:3;inc:0.1;help:"1 is normal speed. Lower values shorten motion."}
 Rectangle{width:960;height:210;color:"#18181b";clip:true
 Row{anchors.centerIn:parent;spacing:page.options.gaps
 Repeater{model:3;Rectangle{width:175;height:120;color:"#101012";border.color:index===1?page.red:"#444";border.width:page.options.ring
 T{anchors.centerIn:parent;text:"0"+(index+1)}
 Behavior on width{NumberAnimation{duration:200*page.options.slow}}}}}
 Rectangle{y:191;color:page.red;height:2;width:120;SequentialAnimation on x{running:page.tab===3;loops:Animation.Infinite;NumberAnimation{to:840;duration:1200*page.options.slow;easing.type:Easing.InOutCubic}NumberAnimation{to:0;duration:1200*page.options.slow;easing.type:Easing.InOutCubic}}}}
 }
 Column{y:85;visible:page.tab===4
 Toggle{key:"lyrics";label:"LRCLIB lookup";help:"Send track details for online lyrics. Takes effect on shell restart."}
 Line{label:"Local lyrics";help:"LRC and TXT files";Btn{x:770;y:12;width:190;title:"OPEN FOLDER";onGo:page.report(bridge.action("folder"))}}
 Line{label:"Playback";help:"Default player via playerctl"}
 Row{spacing:12;Repeater{model:["previous","play-pause","next"];Btn{title:modelData.toUpperCase();hot:index===1;onGo:page.report(bridge.action(modelData))}}}
 }
 Column{y:85;visible:page.tab===5
 Toggle{key:"intro";enabled:page.catalog.intro;opacity:enabled?1:0.5;label:"Frame Zero";help:enabled?"Play the opening sequence after login.":"Run the Frame Zero installer first."}
 Row{height:76;spacing:12
 Btn{width:210;title:"PREVIEW INTRO";enabled:page.catalog.intro;onGo:page.report(bridge.action("intro"))}
 Btn{width:210;title:"PREVIEW DARKROOM";onGo:page.report(bridge.action("dark"))}
 Btn{width:180;title:"LOCK NOW";onGo:page.report(bridge.action("lock"))}}
 Line{label:"Kōkei Power";help:"Super + Shift + Q     /     Lock, suspend, log out, restart or shut down"}
 Line{label:"Startup apps";help:"Only apps added in Studio. Changes take effect at login."}
 Row{spacing:15
 Pick{id:apps;width:680;items:Object.keys(page.catalog.apps);val:items[0] || "No applications";onPicked:v=>val=v}
 Btn{title:"+ ADD";enabled:!!page.catalog.apps[apps.val];onGo:{let p=page.catalog.apps[apps.val];if(!page.options.apps.includes(p))page.change("apps",page.options.apps.concat([p]))}}}
 ListView{width:960;height:160;clip:true;model:page.options.apps;spacing:4;delegate:Item{width:940;height:44;T{height:44;text:modelData.split("/").pop()}Btn{x:740;title:"REMOVE";onGo:page.change("apps",page.options.apps.filter(x=>x!==modelData))}} ScrollBar.vertical:ScrollBar{}}

 }
 Column{y:85;visible:page.tab===6
 T{height:60;text:"///   KAIRO   KŌKEI    /    ALPHA  01";color:page.red;font.pixelSize:25}
 Repeater{model:["System","Kernel","Processor","Memory","Compositor","Python"];Line{label:modelData;help:page.catalog.info[index]}}
 }
 L{y:610}
 Btn{visible:page.tab===0 && !page.message;y:628;width:256;title:"RESET TO ROLL DEFAULTS";onGo:{page.red=page.frame.accent;page.options=Object.assign({},page.options,page.catalog.defaults)}}
 T{y:628;height:36;width:640;text:page.message || (page.tab===0?"":page.catalog.preview?"PREVIEW   /   NO WRITES":"KŌKEI   /   SESSION SETTINGS");color:page.dim;font.pixelSize:14;wrapMode:Text.Wrap}
 Btn{x:664;y:628;title:"CANCEL";onGo:Qt.quit()}
 Btn{x:806;y:628;width:154;title:page.catalog.preview?"CHECK CHANGES":"APPLY CHANGES";hot:true;visible:page.tab!==1;onGo:page.report(bridge.apply(JSON.stringify(page.options),page.idx,String(page.red)))}
 }
 }
}
'''
def launch(preview):
    app=QApplication(['Kōkei Studio'])
    app.setDesktopFileName('kokei-studio')
    if not preview:
        lock=QLockFile(str(Path(os.environ.get('XDG_RUNTIME_DIR',str(home)))/'kokei-studio.lock'))
        lock.setStaleLockTime(0)
        if not lock.tryLock(0):return 0
    bridge=Bridge(preview)
    fonts=list(dict.fromkeys(['DotMatrix Mono','monospace']+[f for f in QFontDatabase.families() if QFontDatabase.isFixedPitch(f) and 'Emoji' not in f]))
    apps=applications()
    for path in bridge.old['apps']:
        if path not in apps.values():apps[Path(path).stem+' / missing']=path
    obj=dict(apps=apps,options=bridge.old,frames=bridge.frames,index=bridge.book['index'],path=live.as_uri()+'/',info=about(),intro=intro.is_file() and 'kairo-kokei-intro/start.py' in bridge.raw,defaults=defaults,fonts=fonts,displays=bridge.mon,preview=preview)
    v=QQuickView()
    v.setTitle('Kōkei Studio'+('  /  Preview' if preview else ''))
    v.setColor(QColor('#101012'))
    v.setResizeMode(QQuickView.SizeRootObjectToView)
    v.rootContext().setContextProperty('initial',json.dumps(obj))
    v.rootContext().setContextProperty('bridge',bridge)
    v.engine().quit.connect(app.quit)
    area=app.primaryScreen().availableGeometry()
    scale=min(1,(area.width()-48)/1260,(area.height()-96)/740)
    v.resize(round(1260*scale),round(740*scale))
    with tempfile.TemporaryDirectory() as td:
        q=Path(td)/'Studio.qml';q.write_text(UI)
        v.setSource(QUrl.fromLocalFile(str(q)))
        if not v.rootObject():raise RuntimeError(str(v.errors()))
        v.show()
        return app.exec()
def main():
    if os.geteuid()==0:sys.exit('Run without sudo.')
    a=argparse.ArgumentParser()
    modes=a.add_mutually_exclusive_group()
    for m in ('preview','open','undo','check'):modes.add_argument('--'+m,action='store_true')
    args=a.parse_args()
    if args.preview or args.open:return launch(args.preview)
    install('undo' if args.undo else 'check' if args.check else 'install')
if __name__=='__main__':sys.exit(main())
