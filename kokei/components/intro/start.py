#!/usr/bin/env python3
"""Kairo Kōkei Alpha 1 — Frame Zero. Run with python3, optionally --check or --undo."""
import os, sys, shutil, subprocess, tempfile
from pathlib import Path

home=Path.home()
live=home/'.local/share/kairo-kokei-alpha1'
project=home/'Projects/Kairo-Kokei-Alpha1'


def put(path,data):
    if data is None:
        path.unlink(missing_ok=True)
        return
    with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as f:
        f.write(data)
    os.replace(f.name,path)

def find_formatter():
    import PySide6
    from PySide6.QtCore import QLibraryInfo
    candidates=[
        Path(QLibraryInfo.path(QLibraryInfo.BinariesPath))/'qmlformat',
        Path('/usr/lib/qt6/bin/qmlformat'),
        Path(PySide6.__file__).parent/'qmlformat',
        shutil.which('qmlformat6'),shutil.which('qmlformat-qt6'),
        shutil.which('pyside6-qmlformat'),shutil.which('qmlformat')]
    with tempfile.TemporaryDirectory() as td:
        probe=Path(td)/'Probe.qml'
        probe.write_text('import QtQuick\nItem { function dismiss(): void { Qt.quit() } }\n')
        for exe in candidates:
            if not exe or not os.access(exe,os.X_OK):continue
            try:
                version=subprocess.run([exe,'--version'],capture_output=True,text=True,timeout=6)
                if '6.' not in (version.stdout+version.stderr):continue
                result=subprocess.run([exe,str(probe)],capture_output=True,timeout=6)
                if result.returncode==0:
                    print('QML check:',exe,(version.stdout+version.stderr).strip())
                    return str(exe)
            except (OSError,subprocess.TimeoutExpired):continue
    raise SystemExit('No compatible Qt 6 qmlformat found. Install qt6-declarative and retry. No files changed.')

def validate_qml(exe,path,data):
    with tempfile.TemporaryDirectory() as td:
        test=Path(td)/path.name
        test.write_bytes(data)
        result=subprocess.run([exe,str(test)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE,text=True)
        if result.returncode:
            raise SystemExit('QML check failed for '+str(path)+'\n'+result.stderr+'\nNo files changed.')


ui=r'''import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
    id:film
    readonly property string label:Quickshell.env("KK_LABEL") || "SIGNAL"
    readonly property string city:Quickshell.env("KK_CITY") || "TOKYO"
    readonly property string number:Quickshell.env("KK_NUMBER") || "01"
    readonly property string roll:Quickshell.env("KK_ROLL") || "01"
    readonly property color accent:Quickshell.env("KK_ACCENT") || "#ff4937"
    readonly property color ink:Quickshell.env("KK_INK") || "#fff8eb"
    readonly property color base:Quickshell.env("KK_BASE") || "#101012"
    readonly property string photo:Quickshell.env("KK_PHOTO")
    FontLoader {id:dot;source:Quickshell.env("KK_FONT")}
    property real ms:0
    NumberAnimation {id:playhead;target:film;property:"ms";from:0;to:2320;duration:2320;running:true;onFinished:Qt.quit()}
    Timer {running:true;interval:3400;onTriggered:Qt.quit()}
    function phase(a,b){return Math.min(1,Math.max(0,(ms-a)/(b-a)))}
    function ease(a,b){const t=phase(a,b);return t*t*(3-2*t)}
    Variants {
        model:Quickshell.screens
        PanelWindow {
            required property var modelData
            screen:modelData
            visible:true
            anchors {left:true;right:true;top:true;bottom:true}
            WlrLayershell.layer:WlrLayer.Overlay
            WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive
            exclusionMode:ExclusionMode.Ignore
            color:"transparent"
            Item {
                id:shot
                anchors.fill:parent
                focus:true
                Keys.onPressed:e=>{if(e.key===Qt.Key_Escape || e.key===Qt.Key_Space)Qt.quit()}
                MouseArea {anchors.fill:parent;onClicked:Qt.quit();cursorShape:Qt.BlankCursor}
                readonly property real u:Math.min(width/1366,height/768)
                readonly property real iris:film.ease(1320,2120)
                readonly property real fade:1-film.ease(1940,2320)
                readonly property real marks:film.ease(60,360)*(1-film.ease(1650,2060))
                readonly property real spread:film.ease(460,910)
                readonly property real cx:width/2
                readonly property real cy:height/2
                component Type:Text {
                    property real px:15
                    font.family:dot.name;font.pixelSize:Math.max(10,Math.round(px*shot.u))
                    color:film.ink;textFormat:Text.PlainText;verticalAlignment:Text.AlignVCenter
                }
                Rectangle {anchors.fill:parent;color:film.base;opacity:shot.fade}
                Item {
                    width:parent.width
                    height:parent.height*(.26*film.ease(160,680)+.74*shot.iris)
                    anchors.centerIn:parent;clip:true;opacity:shot.fade
                    Image {
                        anchors.centerIn:parent;width:shot.width;height:shot.height
                        source:film.photo;sourceSize.width:Math.min(1920,shot.width);asynchronous:true
                        fillMode:Image.PreserveAspectCrop;cache:false
                        opacity:film.ease(240,1000)*(.28+.72*shot.iris)
                    }
                }
                Item {
                    anchors.fill:parent;opacity:shot.marks
                    Repeater {
                        model:2
                        Item {
                            required property int index
                            x:index ? shot.width-width : 0
                            width:44*shot.u;height:shot.height;clip:true
                            Rectangle {width:1;height:parent.height;x:parent.index?0:parent.width-1;color:film.ink;opacity:.24}
                            Column {
                                x:12*shot.u;spacing:17*shot.u
                                y:(-32-(1-film.ease(0,750))*160-film.ease(1390,2080)*224)*shot.u
                                Repeater {
                                    model:Math.ceil(shot.height/(32*shot.u))+18
                                    Rectangle {width:20*shot.u;height:15*shot.u;radius:2*shot.u;color:film.ink;opacity:.44}
                                }
                            }
                        }
                    }
                    Type {x:72*shot.u;y:36*shot.u;text:"KAIRO   /   KŌKEI";font.letterSpacing:2*shot.u}
                    Type {anchors.right:parent.right;anchors.rightMargin:72*shot.u;y:36*shot.u;color:film.accent;text:"ROLL "+film.roll+"    /    "+film.number+"  "+film.label}
                    Row {
                        x:72*shot.u;y:shot.height-54*shot.u;spacing:5*shot.u
                        Repeater {model:24;Rectangle {required property int index;width:9*shot.u;height:13*shot.u;color:index<24*film.phase(140,1480)?film.accent:film.ink;opacity:index<24*film.phase(140,1480)?1:.2}}
                    }
                    Type {anchors.right:parent.right;anchors.rightMargin:72*shot.u;y:shot.height-57*shot.u;text:film.city+"    +    35 MM"}
                    Repeater {
                        model:2
                        Rectangle {
                            required property int index
                            width:shot.width-88*shot.u;height:1
                            x:44*shot.u;y:shot.cy+(index?1:-1)*shot.height*(.13+.37*shot.iris)
                            color:film.ink;opacity:.23
                        }
                    }
                }
                Item {
                    anchors.centerIn:parent
                    width:shot.u*(108+460*shot.spread)+(shot.width-568*shot.u)*shot.iris
                    height:shot.u*(108+46*shot.spread)+(shot.height-154*shot.u)*shot.iris
                    opacity:film.ease(0,170)*(1-film.ease(1610,2100))
                    Repeater {
                        model:4
                        Item {
                            required property int index
                            width:20*shot.u;height:width
                            x:index%2 ? parent.width-width : 0
                            y:index>=2 ? parent.height-height : 0
                            rotation:[0,90,270,180][index]
                            Rectangle {width:parent.width;height:3*shot.u;color:film.accent}
                            Rectangle {width:3*shot.u;height:parent.height;color:film.accent}
                        }
                    }
                }
                Item {
                    anchors.centerIn:parent;width:520*shot.u;height:100*shot.u
                    opacity:1-film.ease(1350,1720)
                    Item {
                        width:64*shot.u;height:width
                        x:(228-200*shot.spread)*shot.u;y:18*shot.u
                        Repeater {
                            model:64
                            Rectangle {
                                required property int index
                                readonly property int col:index%8
                                readonly property int row:Math.floor(index/8)
                                visible:col<2 || Math.abs(row-3.5)+1.5<=col && col<=Math.abs(row-3.5)+3.5
                                x:col*8*shot.u;y:row*8*shot.u
                                width:6.6*shot.u;height:width;color:film.accent
                                opacity:film.ease(70+row*30+col*12,180+row*30+col*12)
                            }
                        }
                    }
                    Item {
                        x:114*shot.u;width:406*shot.u*film.ease(580,1020);height:parent.height;clip:true
                        Type {y:3*shot.u;text:"KAIRO  KŌKEI";px:48;font.letterSpacing:3*shot.u}
                        Type {y:69*shot.u;text:"F R A M E   0 0     /     "+film.label;px:14;color:film.accent}
                    }
                }
            }
        }
    }
}
'''
import argparse
root=home/'.local/share/kairo-kokei-intro'
helper=root/'start.py'
hook=r'spawn-at-startup "sh" "-c" "exec python3 \"$HOME/.local/share/kairo-kokei-intro/start.py\" --play"'+'\n'

def theme():
    sys.path.insert(0,str(live))
    import rolls
    d=rolls.load()
    i=d['index']
    t=rolls.valid(rolls.frames(d)[i])
    return dict(os.environ,KK_LABEL=t['name'].upper(),KK_CITY=t['place'].upper(),
        KK_NUMBER=f'{i+1:02d}',KK_ROLL=f'{i//6+1:02d}',KK_ACCENT=t['accent'],
        KK_INK=t['ink'],KK_BASE=t['base'],KK_PHOTO=t['image'],
        KK_FONT=(live/'DotMatrixMono-Regular.ttf').as_uri())

def play(qs,env):
    with tempfile.TemporaryDirectory(prefix='kokei-frame-') as td:
        path=Path(td)/'shell.qml'
        path.write_text(ui)
        try:
            subprocess.run([qs,'-p',str(path)],env=env,timeout=5,check=True)
        except subprocess.TimeoutExpired:
            raise SystemExit('Frame Zero exceeded five seconds and was stopped.')

def main():
    parser=argparse.ArgumentParser(description='Kōkei Frame Zero. Install with no arguments.')
    group=parser.add_mutually_exclusive_group()
    for option in ['preview','check','undo','play']:
        group.add_argument('--'+option,action='store_true')
    args=parser.parse_args()
    if os.geteuid()==0:raise SystemExit('Run as your desktop user without sudo.')
    if not args.undo:
        qs=shutil.which('qs') or shutil.which('quickshell')
        if not qs or not (live/'rolls.py').is_file():raise SystemExit('Requires Quickshell and Kōkei Film Studio.')
        env=theme()
        if args.preview or args.play:
            return play(qs,env)
        validate_qml(find_formatter(),Path('shell.qml'),ui.encode())
    configs=[live/'session/config.kdl',project/'session/config.kdl']
    if not configs[0].is_file():raise SystemExit('Missing installed Kōkei session.')
    if root.is_symlink() or helper.is_symlink():raise SystemExit('Unexpected symlink in intro folder.')
    data=Path(__file__).read_bytes()
    if helper.exists() and helper.read_bytes()!=data:
        raise SystemExit('Existing start.py differs. Check '+str(helper))
    changes={}
    if not args.undo:changes[helper]=data
    for cfg in configs:
        if not cfg.exists():continue
        if cfg.is_symlink():raise SystemExit('Refusing to replace symlink '+str(cfg))
        old=cfg.read_bytes()
        lines=old.splitlines(keepends=True)
        if any(b'kairo-kokei-intro/start.py' in x and x!=hook.encode() for x in lines):
            raise SystemExit('Custom intro hook found in '+str(cfg))
        new=(b'' if args.undo else hook.encode())+b''.join(x for x in lines if x!=hook.encode())
        with tempfile.NamedTemporaryFile(dir=cfg.parent,suffix='.kdl') as f:
            f.write(new)
            f.flush()
            subprocess.run(['niri','validate','-c',f.name],check=True)
        if old!=new:
            backup=cfg.with_name('config.kdl.before-frame-zero')
            if not args.undo and not os.path.lexists(backup):changes[backup]=old
            changes[cfg]=new
    if args.check:
        print('Frame Zero checks passed for',env['KK_LABEL'])
        return
    if args.undo and helper.exists():changes[helper]=None
    if not args.undo:root.mkdir(parents=True,exist_ok=True)
    saved={}
    try:
        for path,value in changes.items():
            saved[path]=path.read_bytes() if path.exists() else None
            put(path,value)
    except BaseException:
        for path,value in reversed(list(saved.items())):put(path,value)
        raise
    print('Frame Zero removed. Backups retained.' if args.undo else 'Frame Zero installed for your next Kōkei login.')
if __name__=='__main__':main()
