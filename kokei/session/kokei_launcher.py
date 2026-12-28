#!/usr/bin/env python3
"""Kōkei Alpha 1 launcher. Run inside Kōkei as a normal user."""
import json, os, re, shutil, subprocess as sp, sys, tempfile
from pathlib import Path
home=Path.home()
live=home/'.local/share/kairo-kokei-alpha1'
project=home/'Projects/Kairo-Kokei-Alpha1'
state=home/'.local/state/kairo-kokei'
source=Path(__file__).resolve()
qml=r'''import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: app
    readonly property int roll: Math.max(0,Math.min(5,Number(Quickshell.env("KOKEI_FRAME") || 1)-1))
    readonly property string stock: ["Signal","Phosphor","Amber","Carbon","Blueprint","Thermal"][roll]
    readonly property color accent: ["#ff4937","#76edaf","#ffb345","#dedede","#78caff","#ffeccc"][roll]
    readonly property string base: Quickshell.env("HOME")+"/.local/share/kairo-kokei-alpha1"
    readonly property var entries: {
        let list = [{name:"Kōkei Terminal", icon:"utilities-terminal", detail:"Kitty · Fish", words:"kitty fish terminal shell", action:"terminal"},
                    {name:"Contact Sheet",icon:"preferences-desktop-wallpaper",detail:"Roll 01",words:"wallpaper photo background theme",action:"photos"}]
        for (let entry of DesktopEntries.applications.values) {
            if (!entry.name || entry.noDisplay) continue
            list.push({name:entry.name, icon:entry.icon, detail:entry.genericName || "",
                words:[entry.genericName,entry.id, ...(entry.keywords || [])].join(" "),entry:entry})
        }
        return list
    }
    function norm(x) {return x.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g,"")}
    function findApps(input) {
        let q=norm(input.trim()), terms=q.split(/\s+/), result=[]
        for (let a of entries) {
            const name=norm(a.name), all=name+" "+norm(a.words)
            if (!terms.every(t=>all.includes(t))) continue
            let score=!q ? (a.action ? 0 : 1) : name===q ? 0 : name.startsWith(q) ? 1 : name.includes(q) ? 2 : 3
            result.push({item:a, score:score})
        }
        result.sort((a,b)=>a.score-b.score || a.item.name.localeCompare(b.item.name))
        return result.map(r=>r.item)
    }
    function openApp(a) {
        if (!a) return
        if (a.action==="terminal") Quickshell.execDetached(["bash",base+"/terminal.sh"])
        else if (a.action==="photos") Quickshell.execDetached(["python3",base+"/choose.py"])
        else a.entry.execute()
        Qt.quit()
    }
    IpcHandler {target:"kokeiLauncher"; function dismiss(): void { Qt.quit() }}
    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s=>s.name===Quickshell.env("KOKEI_OUTPUT")) || Quickshell.screens[0]
        anchors {top:true; bottom:true; right:true; left:true}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        color: "#57000000"
        FontLoader { id: dot; source: "file://"+app.base+"/DotMatrixMono-Regular.ttf" }
        component Ink: Text {
            color:"#fff8eb"; font.family: dot.name; font.pixelSize:15
            textFormat:Text.PlainText; elide:Text.ElideRight; maximumLineCount:1
        }
        MouseArea {anchors.fill:parent; onClicked:Qt.quit()}
        Rectangle {
            id: card
            anchors.centerIn:parent
            width: Math.min(620,parent.width-36)
            height: 156+44*Math.max(1,Math.min(8,Math.floor((parent.height-208)/44)))
            color:"#111112"; border.color:"#605b55"
            MouseArea { anchors.fill:parent }
            Rectangle {width:54;height:3;color:app.accent;x:1;y:1}
            Ink {x:22;y:17;text:"KŌKEI   /   APPLICATIONS"; font.letterSpacing:1.5; font.pixelSize:14}
            Ink {anchors.right:parent.right; anchors.rightMargin:22;y:17;color:app.accent;text:"0"+(app.roll+1)+"  "+app.stock.toUpperCase()}
            Ink {x:20;y:54;text:"›";color:app.accent;font.pixelSize:28}
            TextInput {
                id: query
                x:50;y:53;width:parent.width-76;height:36;clip:true;focus:true
                color:"#fff8eb";selectionColor:app.accent;selectedTextColor:"#111112"
                font.family:dot.name;font.pixelSize:23
                verticalAlignment:TextInput.AlignVCenter
                Component.onCompleted: forceActiveFocus()
                Ink {visible:!query.text&&!query.preeditText; anchors.verticalCenter:parent.verticalCenter;x:3;text:"Search applications";font.pixelSize:22;color:"#98938e"}
                onTextChanged: Qt.callLater(()=>{results.currentIndex=results.count ? 0 : -1;results.positionViewAtBeginning()})
                Keys.onPressed: event=>{
                    if (event.key===Qt.Key_Escape) Qt.quit()
                    else if (event.key===Qt.Key_Return || event.key===Qt.Key_Enter) app.openApp(results.model[Math.max(0,results.currentIndex)])
                    else if (event.key===Qt.Key_Up || event.key===Qt.Key_Down) {
                        if (results.count) results.currentIndex=(results.currentIndex+(event.key===Qt.Key_Down?1:-1)+results.count)%results.count
                    } else return
                    event.accepted=true
                }
            }
            Rectangle {x:20;y:99;height:1;width:parent.width-40;color:"#494642"}
            ListView {
                id: results
                x:12;y:110;width:parent.width-24;height:parent.height-156
                model:app.findApps(query.text)
                clip:true;boundsBehavior:Flickable.StopAtBounds
                currentIndex:0;highlightMoveDuration:0;highlightResizeDuration:0
                delegate: Rectangle {
                    id: row
                    required property int index
                    required property var modelData
                    readonly property bool picked: ListView.isCurrentItem
                    width:results.width;height:44
                    color:picked ? app.accent : "transparent"
                    Image {
                        id: logo;x:12;anchors.verticalCenter:parent.verticalCenter;width:24;height:24
                        sourceSize.width:32;sourceSize.height:32
                        source: !row.modelData.icon ? "" : row.modelData.icon.startsWith("/") ? "file://"+row.modelData.icon : Quickshell.iconPath(row.modelData.icon,true)
                    }
                    Ink {visible:logo.status!==Image.Ready;anchors.centerIn:logo;text:row.modelData.name.charAt(0);color:row.picked?"#101010":app.accent}
                    Ink {x:50;anchors.verticalCenter:parent.verticalCenter;width:parent.width*0.64-52;text:row.modelData.name;font.pixelSize:18;color:row.picked?"#101010":"#fff8eb"}
                    Ink {anchors.right:parent.right;anchors.rightMargin:14;anchors.verticalCenter:parent.verticalCenter;width:parent.width*0.32;horizontalAlignment:Text.AlignRight;font.pixelSize:13;color:row.picked?"#101010":"#bab4ae";text:row.modelData.detail}
                    MouseArea {
                        anchors.fill:parent;hoverEnabled:true
                        onPositionChanged: mouse=>{if(containsMouse) results.currentIndex=row.index}
                        onClicked:app.openApp(row.modelData)
                    }
                }
                Ink {visible:!results.count;text:"No matches. Try a shorter name.";anchors.centerIn:parent}
            }
            Ink {x:22;y:parent.height-30;font.pixelSize:13;text:"↑ ↓  SELECT     ENTER  OPEN     ESC  CLOSE";color:"#bcb5aa"}
            Ink {anchors.right:parent.right;anchors.rightMargin:22;y:parent.height-30;font.pixelSize:13;text:String(results.count)+" APPS";color:app.accent}
        }
    }
}
'''
command='exec python3 "$HOME/.local/share/kairo-kokei-alpha1/session/kokei_launcher.py" --open'
key='    Mod+R repeat=false hotkey-overlay-title="Kōkei applications" { spawn "sh" "-c" '+json.dumps(command,ensure_ascii=False)+'; }'
runner=shutil.which('qs') or shutil.which('quickshell')

def launch(path):
    env=os.environ.copy()
    sys.path.insert(0,str(live))
    from rolls import environment
    env.update(environment())
    result=sp.run(['niri','msg','-j','focused-output'],capture_output=True,text=True)
    try: env['KOKEI_OUTPUT']=(json.loads(result.stdout) or {}).get('name') or ''
    except ValueError: env['KOKEI_OUTPUT']=''
    if not sp.run([runner,'ipc','-p',str(path),'call','kokeiLauncher','dismiss'],capture_output=True).returncode:
        return
    state.mkdir(parents=True,exist_ok=True)
    with (state/'launcher.log').open('a') as log:
        result=sp.run([runner,'-n','-p',str(path)],env=env,stdout=log,stderr=sp.STDOUT)
    if result.returncode:
        print('Launcher error. See',state/'launcher.log',file=sys.stderr)
        if mode=='--open': os.execlp('fuzzel','fuzzel')
        raise SystemExit(1)

def edit(text,undo):
    lines=text.splitlines(keepends=True)
    def hits(mods):
        return [i for i,line in enumerate(lines) if line.strip().split(' ',1)[0].lower() in mods]
    r=hits(['mod+r','super+r'])
    f=hits(['mod+ctrl+r','ctrl+mod+r','super+ctrl+r','ctrl+super+r'])
    if len(r)!=1: raise SystemExit('Expected exactly one Super+R line.')
    i=r[0]
    if undo:
        if lines[i].rstrip()!=key or f!=[i+1] or 'fuzzel' not in lines[i+1]:
            raise SystemExit('Launcher keys changed. Left them alone.')
        lines[i:i+2]=[lines[i+1].replace('Mod+Ctrl+R','Mod+R',1)]
    else:
        if f or 'spawn "fuzzel"' not in lines[i] or not lines[i].lstrip().startswith('Mod+R '):
            raise SystemExit('Super+R or Super+Ctrl+R already customised. No changes made.')
        lines[i:i+1]=[key+'\n',lines[i].replace('Mod+R','Mod+Ctrl+R',1)]
    return ''.join(lines)

def write(path,data):
    if data is None:
        path.unlink(missing_ok=True)
        return
    with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as tmp:
        tmp.write(data)
    os.replace(tmp.name,path)

def install(undo):
    if not os.environ.get('NIRI_SOCKET'): raise SystemExit('Run from your Kōkei session.')
    changes={}
    for base in (project,live):
        c=base/'session/config.kdl'
        if not c.is_file(): raise SystemExit('Missing '+str(c))
        raw=c.read_bytes()
        data=edit(raw.decode(),undo).encode()
        with tempfile.NamedTemporaryFile(dir=c.parent,suffix='.kdl') as test:
            test.write(data)
            test.flush()
            sp.run(['niri','validate','-c',test.name],check=True)
        if not undo:
            for path,content in [(c.parent/'kokei_launcher.py',source.read_bytes()),(c.parent/'kokei_apps.qml',qml.encode()),(c.parent/'config.kdl.before-launcher',raw)]:
                if path.exists():
                    if path.name=='config.kdl.before-launcher': continue
                    if path.read_bytes()!=content: raise SystemExit('Existing file differs: '+str(path))
                changes[path]=content
        changes[c]=data
    if any(p.is_symlink() for p in changes): raise SystemExit('Refusing to overwrite a symlink.')
    before={p:p.read_bytes() if p.exists() else None for p in changes}
    reload=['niri','msg','action','load-config-file']
    try:
        for path,data in changes.items(): write(path,data)
        sp.run(reload,check=True)
    except BaseException:
        for path,data in reversed(list(before.items())): write(path,data)
        sp.run(reload,check=False)
        raise
    print('Fuzzel restored. Launcher files retained.' if undo else 'Kōkei launcher installed. Super+R opens it. Super+Ctrl+R opens Fuzzel.')

if __name__=='__main__':
    mode=sys.argv[1] if len(sys.argv)>1 else '--install'
    if not runner and mode!='--undo': raise SystemExit('Quickshell missing')
    if mode=='--preview':
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'shell.qml'
            path.write_text(qml)
            launch(path)
    elif mode=='--open': launch(live/'session/kokei_apps.qml')
    elif mode in ['--install','--undo']: install(mode=='--undo')
    else: raise SystemExit('Options: --preview, --install, --undo')
