import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import QtQuick
import QtCore as Core
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: shell
    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string base: homeDir + "/.local/share/kairo-kokei-alpha1"
    property var book: ({index:0,custom:[]})
    readonly property int chosen:book.index<6 ? book.index : 0
    readonly property var custom:book.custom[book.index-6] || null
    readonly property color ink:custom ? custom.ink : "#fff8eb"
    readonly property color baseColor:custom ? custom.base : "#0b0a09"
    readonly property string number:String(book.index+1).padStart(2,"0")
    FileView {
        id:saved
        path:shell.homeDir+"/.config/kairo-kokei/rolls.json"
        watchChanges:true
        preload:true
        onFileChanged:reload()
        onLoaded:{
            try {
                const d=JSON.parse(text())
                if (d.version===1 && Array.isArray(d.custom) && Number.isInteger(d.index) && d.index>=0 && d.index<6+d.custom.length) shell.book=d
            } catch(e) {console.warn(e)}
        }
    }
    readonly property string inboxScript:shell.base+"/kokei_notify.py"
    property int alertCount:0
    property bool inboxOpen:false
    property bool quietMode:false
    Timer {
        id:syncAlerts; interval:160; running:true
        onTriggered:Quickshell.execDetached(["python3",shell.inboxScript,"sync"])
    }
    onBookChanged:syncAlerts.restart()
    Process {
        id:alertStream
        command:["swaync-client","-s"]
        running:true
        stdout:SplitParser {
            onRead:line=>{
                try {
                    const item=JSON.parse(line)
                    shell.alertCount=Number(item.count)||0
                    shell.inboxOpen=!!item.visible
                    shell.quietMode=!!item.dnd
                } catch(err) {}
            }
        }
        onExited:retryAlerts.restart()
    }
    Timer {id:retryAlerts;interval:1400;onTriggered:alertStream.running=true}
    property var workspacesByOutput: ({})
    readonly property string bridge: shell.base+"/session/kokei_workspaces.py"
    Process {
        id: workspaceFeed
        command: ["python3", "-u", shell.bridge]
        running: true
        stdout: SplitParser {
            onRead: line => { shell.workspacesByOutput = JSON.parse(line) }
        }
        onExited: { retry.start() }
    }
    Timer {
        id: retry
        interval: 1600
        onTriggered: workspaceFeed.running = true
    }
    property var info: ({})
    property var meterEvent:({})
    property string meterScreen:""
    readonly property var speakers:Pipewire.defaultAudioSink
    readonly property var microphone:Pipewire.defaultAudioSource
    PwObjectTracker {objects:[shell.speakers,shell.microphone].filter(x=>!!x)}
    Timer {id:armSound;interval:650;running:true}
    Timer {id:armMic;interval:650;running:true}
    onSpeakersChanged:armSound.restart()
    onMicrophoneChanged:armMic.restart()
    Connections {
        target:shell.speakers?.audio ?? null
        function onVolumeChanged(){if(!armSound.running)audioPulse.restart()}
        function onMutedChanged(){if(!armSound.running)audioPulse.restart()}
    }
    Connections {
        target:shell.microphone?.audio ?? null
        function onMutedChanged(){if(!armMic.running)micPulse.restart()}
    }
    Timer {id:audioPulse;interval:18;onTriggered:shell.showAudio(shell.speakers,"sound")}
    Timer {id:micPulse;interval:18;onTriggered:shell.showAudio(shell.microphone,"mic")}
    function showAudio(node,kind){
        if(node?.audio)sendLevel(kind,Math.round(node.audio.volume*100),node.audio.muted,"")
    }
    function sendLevel(kind,value,muted,screen){
        if(levelWorker.running)levelWorker.write(JSON.stringify({kind,value,muted,screen})+"\n")
    }
    function presentLevel(e){
        const screens=Quickshell.screens.map(s=>s.name)
        if(!screens.length)return
        const panel=screens.find(n=>/^(eDP|LVDS|DSI)-/.test(n))
        if(e.panel && panel){
            const levels=Object.assign({},info.levels||{})
            levels[panel]=e.value
            info=Object.assign({},info,{levels})
            if(shell.panel===panel && !calendarMode && !stereoMode)e.screen=panel
        }
        meterEvent=e
        meterScreen=screens.includes(e.screen) ? e.screen : screens[0]
        holdMeter.restart()
    }
    Timer {id:holdMeter;interval:1350;onTriggered:shell.meterScreen=""}
    Process {
        id:levelWorker;command:["python3","-u","-c","import os,sys,select,json,subprocess,time\nfrom pathlib import Path\ndef focus():\n    try:\n        r=subprocess.run(['niri','msg','-j','focused-output'],capture_output=True,timeout=.45)\n        return json.loads(r.stdout)['name']\n    except Exception:return ''\ndef show(v):\n    if not v.get('screen'):v['screen']=focus()\n    print(json.dumps(v),flush=True)\ndef panel():\n    try:\n        return max(Path('/sys/class/backlight').glob('*'),key=lambda p:int((p/'max_brightness').read_text()))\n    except (ValueError,OSError):return None\ndef level(p):\n    try:return round(100*int((p/'brightness').read_text())/int((p/'max_brightness').read_text()))\n    except (OSError,ValueError,ZeroDivisionError):return None\np=panel()\nold=level(p) if p else None\nbuf=b''\nnextcheck=time.monotonic()+5\nwhile True:\n    if select.select([0],[],[],.12 if p else 2)[0]:\n        chunk=os.read(0,65536)\n        if not chunk:break\n        rows=(buf+chunk).split(b'\\n')\n        buf=rows.pop()\n        if rows:show(json.loads(rows[-1]))\n    if time.monotonic()>=nextcheck:\n        new=panel()\n        if p!=new:p=new;old=None\n        nextcheck=time.monotonic()+5\n    if p:\n        n=level(p)\n        if n is not None and old is not None and old!=n:\n            show(dict(kind='light',value=n,muted=False,panel=True))\n        old=n\n"]
        stdinEnabled:true;running:true
        stdout:SplitParser {onRead:line=>shell.presentLevel(JSON.parse(line))}
        onExited:retryLevel.restart()
    }
    Timer {id:retryLevel;interval:2000;onTriggered:levelWorker.running=true}

    property string panel: ""
    property bool calendarMode:false
    Core.Settings {
        id:journal
        location:"file://"+shell.homeDir+"/.local/state/kairo-kokei/calendar.ini"
        property string dates:"{}"
    }
    readonly property var entriesByDay: {
        try {const m=JSON.parse(journal.dates);return m && typeof m==="object" && !Array.isArray(m) ? m : null}
        catch(e){return null}
    }
    function dayKey(d) {return Qt.formatDate(d,"yyyy-MM-dd")}
    function noteFor(d) {return entriesByDay ? entriesByDay[dayKey(d)] || "" : ""}
    function storeNote(d,text) {
        if(!entriesByDay)return
        const notes=Object.assign({},entriesByDay)
        if(text.trim())notes[dayKey(d)]=text
        else delete notes[dayKey(d)]
        journal.dates=JSON.stringify(notes)
    }

    property string failure: ""
    Core.Settings {
        id:stereoPrefs
        location:"file://"+shell.homeDir+"/.local/state/kairo-kokei/stereo.ini"
    }
    property bool lyricsOnline:false
    Component.onCompleted:lyricsOnline=String(stereoPrefs.value("lyricsOnline",true))==="true"
    function toggleLyricsOnline(){
        lyricsOnline=!lyricsOnline
        stereoPrefs.setValue("lyricsOnline",lyricsOnline)
        stereoPrefs.sync()
    }
    property bool stereoMode:false
    property string chosenSource:""
    readonly property var sources:Mpris.players.values
    readonly property var playing: sources.find(p=>p.dbusName===chosenSource) ||
        sources.find(p=>p.playbackState===MprisPlaybackState.Playing) ||
        sources.find(p=>p.playbackState===MprisPlaybackState.Paused) || sources[0] || null
    readonly property bool spinning:!!playing && playing.playbackState===MprisPlaybackState.Playing
    readonly property string track:playing ? ([playing.trackArtist,playing.trackTitle].filter(Boolean).join(" — ") || playing.identity || "MEDIA") : ""
    function switchSource() {
        if(sources.length<2)return
        chosenSource=sources[(sources.indexOf(playing)+1)%sources.length].dbusName
    }
    function playPause() {if(playing && playing.canTogglePlaying)playing.togglePlaying()}
    function skipTrack(direction) {
        if(!playing)return
        if(direction<0 && playing.canGoPrevious)playing.previous()
        if(direction>0 && playing.canGoNext)playing.next()
    }
    function send(k,v,s) {
        if (devices.running) devices.write(JSON.stringify([k,v,s])+"\n")
    }
    Process {
        id: devices
        command: ["python3","-u",shell.base+"/session/kokei_controls.py"]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                const patch=JSON.parse(line)
                if (patch.error) {shell.failure=patch.error; clearError.restart()}
                shell.info=Object.assign({},shell.info,patch)
            }
        }
        onExited: {shell.info={}; restartDevices.start()}
    }
    Timer { id: restartDevices; interval:2500; onTriggered:devices.running=true }
    Timer { id: clearError; interval:3600; onTriggered:shell.failure="" }
    component Ink: Text {
        font.family: "DotMatrix Mono"; font.pixelSize: 15; color:shell.ink
        textFormat:Text.PlainText; elide:Text.ElideRight; maximumLineCount:1
        verticalAlignment:Text.AlignVCenter
    }
    component Glyph: Canvas {
        property string symbol:""
        property color color:shell.ink
        property int size:18
        implicitWidth:size
        implicitHeight:size
        onSymbolChanged:requestPaint()
        onColorChanged:requestPaint()
        onPaint:{
            const c=getContext("2d")
            c.reset()
            c.clearRect(0,0,width,height)
            c.translate(width/2,height/2)
            c.scale(size/24,size/24)
            c.strokeStyle=color; c.fillStyle=color; c.lineWidth=2
            c.lineJoin="round"; c.lineCap="round"
            function line(a) {
                c.beginPath(); c.moveTo(a[0],a[1])
                for(let j=2;j<a.length;j+=2) c.lineTo(a[j],a[j+1])
                c.stroke()
            }
            function arc(x,y,r,a,b) {c.beginPath(); c.arc(x,y,r,a,b); c.stroke()}
            if(symbol==="wifi" || symbol==="offline"){
                for(let i=5;i<=15;i+=5) arc(0,8,i,3.96,5.46)
                c.fillRect(-1,7,2,2)
            } else if(symbol==="bt" || symbol==="btoff"){
                line([-6,-6,5,5,0,10,0,-10,5,-5,-6,6])
            } else if(symbol==="sound" || symbol==="mute"){
                line([-10,-3,-6,-3,-1,-8,-1,8,-6,3,-10,3,-10,-3])
                if(symbol==="mute"){line([4,-3,10,3]);line([4,3,10,-3])}
                else {arc(0,0,5,-.8,.8);arc(0,0,9,-.8,.8)}
            } else if(symbol==="mic" || symbol==="micOff"){
                arc(0,-6,3,3.14,6.284);line([-3,-6,-3,0]);line([3,-6,3,0]);arc(0,0,3,0,3.14)
                arc(0,0,7,0,3.14);line([0,7,0,10]);line([-4,10,4,10])
                if(symbol==="micOff")line([-10,-10,10,10])
            } else if(symbol==="sun"){
                arc(0,0,4.6,0,6.284)
                c.save()
                for(let j=0;j<8;j++){line([8,0,10,0]);c.rotate(.7854)}
                c.restore()
            } else if(symbol==="moon"){
                c.beginPath(); c.moveTo(-3,-9); c.bezierCurveTo(-15,-4,-6,16,7,7)
                c.lineTo(9,3);c.bezierCurveTo(1,7,-6,-2,-3,-9); c.stroke()
            } else if(symbol==="power"){line([0,-10,0,0]);arc(0,1,8.5,-1.02,4.16)}
            else if(symbol==="battery" || symbol==="charge"){
                c.strokeRect(-10,-6,18,12);line([11,-2,11,2])
                if(symbol==="charge")line([-1,-4,-4,1,2,-1,-1,4])
                else c.fillRect(-8,-4,Math.round(14*(shell.info.bat||0)/100),8)
            } else {
                arc(0,-1,6,3.14,6.29);line([-6,-1,-6,3,-8,6,8,6,6,3,6,-1]);line([-1,9,1,9])
            }
            if(["offline","btoff","quiet"].includes(symbol))line([-9,-9,9,9])
        }
    }
    Variants {
        model: Quickshell.screens
        Scope {
            id: output
            required property var modelData
            PanelWindow {
                screen: output.modelData
                anchors { left: true; right: true; top: true; bottom: true }
                WlrLayershell.layer: WlrLayer.Background
                exclusionMode: ExclusionMode.Ignore
                mask: Region {}
                Kokei {
                    id: photo
                    anchors.fill: parent
                    desktop: true
                    frame: shell.chosen
                    personal:shell.custom
                }
            }
            PanelWindow {
                id: strip
                screen: output.modelData
                anchors { top: true; left: true; right: true }
                implicitHeight: width >= 1700 ? 34 : 30
                color: shell.baseColor
                FontLoader { id: dot; source: "DotMatrixMono-Regular.ttf" }
                Row {
                    id:leftBank
                    anchors.left: parent.left; anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter; spacing: 10
                    Item {
                        id: viewfinderK
                        width: 26; height: strip.height
                        anchors.verticalCenter: parent.verticalCenter
                        Canvas {
                            width: 24; height: 24
                            anchors.centerIn: parent
                            property color ink: photo.accent
                            property real inset: markHit.containsMouse ? -1 : 0
                            Behavior on inset { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            onInsetChanged: requestPaint()
                            onInkChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.clearRect(0,0,24,24)
                                c.fillStyle = ink
                                const d = Math.round(inset)
                                c.fillRect(1+d,1+d,6,2)
                                c.fillRect(1+d,1+d,2,6)
                                c.fillRect(17-d,21-d,6,2)
                                c.fillRect(21-d,17-d,2,6)
                                c.beginPath()
                                c.moveTo(6,5); c.lineTo(9,5); c.lineTo(9,11)
                                c.lineTo(15,5); c.lineTo(19,5); c.lineTo(12,12)
                                c.lineTo(19,19); c.lineTo(15,19); c.lineTo(10,14)
                                c.lineTo(9,15); c.lineTo(9,19); c.lineTo(6,19)
                                c.closePath(); c.fill()
                            }
                        }
                        MouseArea {
                            id: markHit
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["bash",shell.base+"/terminal.sh"])
                        }
                    }
                    ListView {
                        id: film
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property var frames: shell.workspacesByOutput[output.modelData.name] || []
                        readonly property int selected: frames.findIndex(f=>f.active)
                        model: frames.length
                        currentIndex: selected
                        orientation: ListView.Horizontal
                        height: strip.height
                        width: Math.min(contentWidth, Math.max(75,strip.width/2-176))
                        clip: true
                        interactive: false
                        highlightMoveDuration: 150
                        function go(i) {
                            if (i>=0 && i<frames.length)
                                Quickshell.execDetached(["python3",shell.bridge,frames[i].uid])
                        }
                        delegate: Item {
                            id: cell
                            required property int index
                            readonly property var ws: film.frames[index] || ({})
                            width: 26; height: film.height
                            Rectangle {
                                anchors.centerIn: parent
                                width: cell.ws.active ? 22 : hit.containsMouse ? 11 : 8
                                height: cell.ws.active ? 6 : width
                                radius: height/2
                                border.width: 1
                                border.color: (cell.ws.active || cell.ws.urgent || hit.containsMouse) ? photo.accent : cell.ws.occupied ? "#e3ddd4" : "#77736f"
                                color: (cell.ws.active || cell.ws.occupied || hit.containsMouse) ? border.color : "transparent"
                                Behavior on width { NumberAnimation {duration:155; easing.type:Easing.OutCubic} }
                                Behavior on height { NumberAnimation {duration:130; easing.type:Easing.OutCubic} }
                                Behavior on color { ColorAnimation {duration:135} }
                            }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height-6
                                visible: !!cell.ws.urgent
                                width: 6; height: 2; color: photo.accent
                            }
                            MouseArea {
                                id: hit
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: film.go(cell.index)
                                onWheel: e => {
                                    if (e.angleDelta.y && !wheelDelay.running) {
                                        film.go(film.selected+(e.angleDelta.y<0 ? 1 : -1))
                                        wheelDelay.start()
                                    }
                                    e.accepted=true
                                }
                            }
                        }
                        Timer { id: wheelDelay; interval:150 }
                    }

                    Ink {
                        visible: strip.width>=1280 && shell.info.cpu!=null && film.width<strip.width*.24
                        height:strip.height; font.pixelSize:13
                        text:"CPU "+shell.info.cpu+"%   RAM "+shell.info.ram+"%"
                    }
                }
                Item {
                    anchors.centerIn:parent
                    height:strip.height
                    width:Math.max(0,strip.width-2*Math.max(leftBank.width+36,rightBank.width+30))
                    clip:true
                    Row {
                        id:mediaStrip
                        anchors.centerIn:parent; spacing:10
                        Row {
                            visible:shell.track.length>0
                            anchors.verticalCenter:parent.verticalCenter; spacing:2
                            Repeater {
                                model:9
                                Rectangle {
                                    required property int index
                                    width:2; color:photo.accent; height:4; opacity:shell.spinning ? 1 : .55
                                    anchors.verticalCenter:parent.verticalCenter
                                    SequentialAnimation on height {
                                        running:shell.spinning; loops:Animation.Infinite
                                        NumberAnimation {to:18-2*Math.abs(index-4);duration:190+(index*67)%210}
                                        NumberAnimation {to:3;duration:210+(index*91)%170}
                                    }
                                }
                            }
                        }
                        Ink {
                            width:Math.max(0,Math.min(implicitWidth,parent.parent.width-(shell.track ? 45 : 0)))
                            height:strip.height; font.letterSpacing:shell.track ? 0 : 3
                            text:shell.track || "KAIRO  KŌKEI"
                        }
                    }
                    Rectangle {
                        width:Math.min(parent.width,mediaStrip.width+16);height:2
                        anchors.bottom:parent.bottom; anchors.horizontalCenter:parent.horizontalCenter
                        color:photo.accent;visible:mediaHit.containsMouse || (shell.stereoMode && popup.visible)
                    }
                    MouseArea {
                        id:mediaHit;anchors.centerIn:parent;height:parent.height
                        width:Math.min(parent.width,Math.max(150,mediaStrip.width+24))
                        hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                        acceptedButtons:Qt.LeftButton|Qt.RightButton
                        onClicked:e=>{
                            if(e.button===Qt.RightButton){shell.playPause();return}
                            shell.calendarMode=false;shell.stereoMode=true;shell.panel=output.modelData.name
                        }
                    }
                }
                Row {
                    id:rightBank
                    anchors.right:parent.right; anchors.rightMargin:14; spacing:12
                    Item {
                        id:rollButton
                        visible:strip.width>880
                        height:strip.height
                        width:Math.min(rollTitle.implicitWidth+44,strip.width>=1450 ? 215 : 168)
                        Rectangle {
                            anchors.verticalCenter:parent.verticalCenter
                            width:8;height:14;color:photo.accent
                            Rectangle {x:2;y:2;width:4;height:2;color:shell.baseColor}
                            Rectangle {x:2;y:10;width:4;height:2;color:shell.baseColor}
                        }
                        Ink {
                            id:rollTitle
                            x:16;width:parent.width-38;height:parent.height;font.pixelSize:14
                            text:output.stock
                            color:rollHit.containsMouse ? photo.accent : shell.ink
                        }
                        Rectangle {
                            anchors.right:parent.right; anchors.rightMargin:6; anchors.verticalCenter:parent.verticalCenter
                            width:7;height:7;rotation:45;color:"transparent"
                            Rectangle {width:7;height:1; y:6;color:photo.accent}
                            Rectangle {width:1;height:7; x:6;color:photo.accent}
                        }
                        Timer {id:rollDelay;interval:230}
                        MouseArea {
                            id:rollHit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                            acceptedButtons:Qt.LeftButton|Qt.RightButton
                            function cycle(direction) {
                                if(rollDelay.running)return
                                rollDelay.start()
                                Quickshell.execDetached(["python3",shell.base+"/rolls.py",direction])
                            }
                            onClicked:e=>{if(e.button===Qt.RightButton)cycle("next");else output.sheet()}
                            onWheel:e=>{if(e.angleDelta.y)cycle(e.angleDelta.y>0 ? "prev" : "next"); e.accepted=true}
                        }
                    }
                    Item {
                        width:icons.width+16; height:strip.height
                        Rectangle { anchors.fill:parent; opacity:statusHit.containsMouse ? .13 : 0; color:photo.accent }
                        Rectangle { width:parent.width; height:2; anchors.bottom:parent.bottom; color:photo.accent; visible:popup.visible && !shell.calendarMode && !shell.stereoMode }
                        Row {
                            id:icons; anchors.centerIn:parent; spacing:11
                            Glyph {height:strip.height; symbol:shell.info.mute ? "mute" : "sound"; visible:shell.info.volume!=null}
                            Glyph {height:strip.height; symbol:"sun"; visible:output.level!=null}
                            Glyph {height:strip.height; symbol:shell.info.wifi ? "wifi" : "offline"; visible:shell.info.wifi!=null}
                            Glyph {height:strip.height; symbol:shell.info.bt ? "bt" : "btoff"; visible:shell.info.bt!=null}
                            Glyph {height:strip.height; property var bat:shell.info.bat; onBatChanged:requestPaint(); symbol:shell.info.charging ? "charge" : "battery"; visible:shell.info.bat!=null; color:shell.info.bat<16 ? photo.accent : shell.ink}
                            Ink {height:strip.height; visible:shell.info.bat!=null; text:shell.info.bat+"%"; font.pixelSize:14}
                            Ink {height:strip.height; text:Qt.formatTime(photo.now,"HH:mm")}
                        }
                        MouseArea {
                            id:statusHit; anchors.fill:parent; hoverEnabled:true; cursorShape:Qt.PointingHandCursor
                            onClicked:{shell.stereoMode=false;shell.calendarMode=false; shell.panel=output.modelData.name; shell.send("refresh",true,shell.panel)}
                        }
                    }
                    Item {
                        id:dateButton
                        height:strip.height
                        width:dateLabel.visible ? 29+dateLabel.implicitWidth : 24
                        Rectangle {
                            x:2; y:Math.round((parent.height-16)/2);width:18;height:16
                            color:"transparent"
                            border.color:calHit.containsMouse || (popup.visible && shell.calendarMode) ? photo.accent : shell.ink
                            Rectangle {width:16;x:1;y:4;height:1;color:parent.border.color}
                            Rectangle {x:4;y:-2;width:2;height:5;color:parent.border.color}
                            Rectangle {x:12;y:-2;width:2;height:5;color:parent.border.color}
                            Rectangle {x:5;y:8;width:8;height:4;color:photo.accent}
                        }
                        Ink {
                            id:dateLabel
                            visible:strip.width>=1600; x:28;height:strip.height;font.pixelSize:13
                            text:Qt.formatDate(photo.now,"dd MMM").toUpperCase()
                            color:calHit.containsMouse ? photo.accent : shell.ink
                        }
                        Rectangle {width:parent.width; height:2; anchors.bottom:parent.bottom; color:photo.accent; visible:popup.visible && shell.calendarMode}
                        MouseArea {
                            id:calHit; anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                            onClicked:{shell.stereoMode=false;shell.calendarMode=true;shell.panel=output.modelData.name}
                        }
                    }
                    Item {
                        id:inboxButton
                        height:strip.height
                        width:26+(shell.alertCount>0 ? alertLabel.implicitWidth+5 : 0)
                        Glyph {
                            x:3; height:strip.height; symbol:shell.quietMode ? "quiet" : "bell"
                            color:inboxHit.containsMouse || shell.alertCount>0 || shell.quietMode || shell.inboxOpen ? photo.accent : shell.ink
                        }
                        Ink {
                            id:alertLabel; x:26; height:strip.height; font.pixelSize:13
                            text:shell.alertCount>99 ? "99+" : String(shell.alertCount)
                            visible:shell.alertCount>0; color:photo.accent
                        }
                        Rectangle {width:parent.width; height:2; anchors.bottom:parent.bottom; color:photo.accent; visible:shell.inboxOpen}
                        MouseArea {
                            id:inboxHit; anchors.fill:parent; hoverEnabled:true; cursorShape:Qt.PointingHandCursor
                            acceptedButtons:Qt.LeftButton|Qt.RightButton
                            onClicked:e=>{
                                shell.panel=""
                                Quickshell.execDetached(["python3",shell.inboxScript,e.button===Qt.RightButton ? "dnd" : "toggle",output.modelData.name])
                            }
                        }
                    }
                }
            }
            readonly property string stock:shell.number+"  "+(shell.custom ? shell.custom.name : photo.stocks[shell.chosen]).toUpperCase()
            readonly property var level:(shell.info.levels||{})[output.modelData.name]
            function sheet() { shell.panel=""; Quickshell.execDetached(["python3",shell.base+"/choose.py"]) }
            PanelWindow {
                id:osd
                screen:output.modelData
                anchors {bottom:true}
                margins.bottom:output.modelData.height>=900 ? 78 : 50
                implicitWidth:Math.min(364,output.modelData.width-24)
                implicitHeight:94
                WlrLayershell.layer:WlrLayer.Overlay
                WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
                exclusionMode:ExclusionMode.Ignore
                mask:Region {}
                color:"transparent"
                readonly property bool showing:shell.meterScreen===output.modelData.name
                visible:showing || meterFace.opacity>0
                Rectangle {
                    id:meterFace
                    width:parent.width;height:82
                    y:osd.showing ? 0 : 10
                    opacity:osd.showing ? 1 : 0
                    Behavior on opacity {NumberAnimation {duration:osd.showing ? 95 : 185}}
                    Behavior on y {NumberAnimation {duration:165;easing.type:Easing.OutCubic}}
                    color:shell.baseColor;border.color:Qt.alpha(shell.ink,.36)
                    property var event:shell.meterEvent
                    readonly property bool muted:!!event.muted
                    readonly property bool mic:event.kind==="mic"
                    readonly property bool light:event.kind==="light"
                    readonly property int percent:Math.max(0,Math.round(event.value||0))
                    Rectangle {x:1;y:1;width:50;height:3;color:photo.accent}
                    Glyph {
                        x:17;y:16;size:23;color:photo.accent
                        symbol:meterFace.light ? "sun" : meterFace.mic ? (meterFace.muted ? "micOff" : "mic") : meterFace.muted ? "mute" : "sound"
                    }
                    Ink {
                        x:51;y:12;height:30;font.pixelSize:16;font.letterSpacing:1
                        text:meterFace.light ? "BRIGHTNESS" : meterFace.mic ? "MICROPHONE" : "VOLUME"
                    }
                    Ink {
                        anchors.right:parent.right;anchors.rightMargin:17;y:12;height:30
                        text:meterFace.muted ? "MUTED" : meterFace.mic ? "ON" : meterFace.percent+"%"
                        font.pixelSize:18;color:photo.accent
                    }
                    Row {
                        x:18;y:51;width:parent.width-36;spacing:3
                        Repeater {
                            model:32
                            Rectangle {
                                required property int index
                                width:(parent.width-93)/32;height:13
                                color:meterFace.muted ? Qt.alpha(photo.accent,.26) :
                                    index<Math.round(32*meterFace.percent/100) ? photo.accent : Qt.alpha(shell.ink,.18)
                            }
                        }
                    }
                }
            }
            PanelWindow {
                id:popup
                screen:output.modelData
                visible:shell.panel===output.modelData.name
                anchors {top:true; bottom:true; left:true; right:true}
                color:"transparent"
                WlrLayershell.layer:WlrLayer.Overlay
                WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive
                exclusionMode:ExclusionMode.Ignore
                onVisibleChanged: {
                    if (!visible) journal.sync()
                    else if (shell.stereoMode) deck.openDeck()
                    else if (shell.calendarMode) calendarCard.reset()
                    else {card.power=false; card.confirm=""; card.forceActiveFocus(); reveal.restart()}
                }
                MouseArea {anchors.fill:parent; onClicked:shell.panel=""}
                Rectangle {
                    id:deck
                    visible:shell.stereoMode && popup.visible
                    width:cinema ? parent.width : Math.min(lyrics ? 720 : 504,parent.width-28)
                    height:cinema ? parent.height : lyrics ? Math.min(586,parent.height-strip.height-28) : 372
                    anchors.horizontalCenter:parent.horizontalCenter
                    y:cinema ? 0 : strip.height+14
                    color:shell.baseColor;border.color:"#817b72"
                    readonly property var player:shell.playing
                    readonly property real duration:player && player.lengthSupported && player.length>0 ? player.length : 0
                    readonly property bool timed:!!player && player.positionSupported && duration>0
                    readonly property bool seekable:timed && player.canSeek
                    property real scrubbing:-1
                    readonly property real seconds:timed ? (scrubbing>=0 ? scrubbing*duration : Math.min(duration,Math.max(0,player.position))) : 0
                    readonly property string songKey:player ? player.dbusName+"|"+player.uniqueId+"|"+player.trackTitle : ""
                    onSongKeyChanged:scrubbing=-1
                    function stamp(t) {
                        const n=Math.floor(t)
                        const mm=Math.floor(n/60)%60
                        return (n>=3600 ? Math.floor(n/3600)+":"+String(mm).padStart(2,"0") : mm)+":"+String(n%60).padStart(2,"0")
                    }
                    function seekTo(t) {
                        if(seekable)player.position=Math.max(0,Math.min(duration-.05,t))
                    }
                    function openDeck() {cinema=false;scrubbing=-1;forceActiveFocus();deckReveal.restart();if(timed)player.positionChanged()}
                    function repeatMode(){
                        if(!player || !player.loopSupported || !player.canControl)return
                        player.loopState=player.loopState===MprisLoopState.None ? MprisLoopState.Playlist :
                            player.loopState===MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
                    }
                    Timer {
                        interval:160;repeat:true
                        running:deck.visible && deck.player && deck.player.positionSupported && shell.spinning
                        onTriggered:if(deck.player)deck.player.positionChanged()
                    }
                    property bool lyrics:false
                    property bool cinema:false
                    readonly property bool reading:lyrics || cinema
                    property var lines:[]
                    property bool synced:false
                    property string origin:""
                    property bool follow:true
                    readonly property string title:player ? player.trackTitle || "" : ""
                    readonly property string artist:player ? player.trackArtist || "" : ""
                    readonly property var tags:player && player.metadata || ({})
                    readonly property string embedded:String(tags["xesam:asText"] || tags["xesam:lyrics"] || "")
                    readonly property string uri:String(tags["xesam:url"] || "")
                    property string lookupStatus:""
                    readonly property string request:visible && reading && title ? JSON.stringify([songKey,artist,uri,embedded,shell.lyricsOnline,Math.round(duration)]) : ""
                    onRequestChanged:refreshLyrics()
                    function refreshLyrics(){
                        lines=[];synced=false;follow=true;origin="";lookupStatus=""
                        if(reader.running)reader.running=false
                        if(request)delayRead.restart()
                        else delayRead.stop()
                    }
                    Timer {
                        id:delayRead;interval:120
                        onTriggered:{
                            if(reader.running){restart();return}
                            reader.key=deck.request
                            reader.command=["python3","-c","import sys,json\nfrom pathlib import Path\nfrom urllib.parse import urlsplit,unquote\na,t,u,mode,duration=sys.argv[1:]\nroot=Path.home()/'.local/share/kairo-kokei/lyrics'\nnames=[(a+' - '+t).replace('/','_'),t.replace('/','_')]\npaths=[root/(n+ext) for ext in ('.lrc','.txt') for n in names if n]\nif u.startswith('file:///'):\n    try: paths.insert(2,Path(unquote(urlsplit(u).path)).with_suffix('.lrc'))\n    except ValueError: pass\nfor p in paths:\n    try:\n        if p.is_file() and p.stat().st_size<=262144:\n            text=p.read_text(encoding='utf-8-sig').strip()\n            if text:\n                print(json.dumps([\"LOCAL\",text]))\n                sys.exit()\n    except (OSError,ValueError): pass\nimport re,unicodedata,signal\nfrom urllib.parse import urlencode\nfrom urllib.request import Request,urlopen\ndef norm(x):\n    return ''.join(c for c in unicodedata.normalize('NFKC',x).casefold() if c.isalnum())\ndef variants(x):\n    x=unicodedata.normalize('NFKC',x)\n    out=[x,re.sub(r'\\s*\\((?:feat\\.?|ft\\.?)\\s+[^)]*\\)','',x,flags=re.I)]\n    parts=re.split(r'\\s+[-\u2013\u2014]\\s+',x)\n    if len(parts)==2:\n        first=re.sub(r'\\([^)]*\\)','',parts[0]).strip()\n        if norm(first)==norm(parts[1]):out.extend([parts[0],first])\n    return list(dict.fromkeys(w for w in out if norm(w)))\ndef search():\n    dur=float(duration)\n    if not norm(a) or not norm(t):return ['Missing artist or title','']\n    titles=variants(t)\n    names={norm(x) for x in titles}\n    fallback=''\n    for query in dict.fromkeys([t,titles[-1]]):\n        url='https://lrclib.net/api/search?'+urlencode(dict(artist_name=a,track_name=query))\n        with urlopen(Request(url,headers={'User-Agent':'Kairo-Kokei-Stereo/1.0','Accept':'application/json'}),timeout=4) as res:\n            records=json.loads(res.read(3000000))\n        picks=[]\n        for row in records:\n            if norm(row.get('artistName') or '')!=norm(a):continue\n            if not names.intersection(map(norm,variants(row.get('trackName') or ''))):continue\n            delta=abs(float(row.get('duration') or 0)-dur)\n            if dur and delta>4:continue\n            for k in ['syncedLyrics','plainLyrics']:\n                value=(row.get(k) or '').strip()\n                if value and len(value)<262144:picks.append((k!='syncedLyrics',delta,value))\n        if picks:\n            plain,_,value=min(picks)\n            if not plain:return ['LRCLIB',value]\n            fallback=fallback or value\n    return ['LRCLIB',fallback] if fallback else ['No close match on LRCLIB','']\ndef expired(*args):raise TimeoutError()\nif mode=='online':\n    signal.signal(signal.SIGALRM,expired)\n    signal.alarm(10)\n    try: print(json.dumps(search()))\n    except Exception:print(json.dumps(['LRCLIB unavailable \u2022 try Reload','']))\n    sys.exit()\nprint('[\"\",\"\"]')\n",deck.artist.slice(0,512),deck.title.slice(0,512),deck.uri.slice(0,4096),shell.lyricsOnline && !deck.embedded.trim() ? "online" : "local",String(deck.duration)]
                            reader.running=true
                        }
                    }
                    Process {
                        id:reader;property string key:""
                        stdout:StdioCollector {
                            onStreamFinished:{
                                if(reader.key!==deck.request || !deck.request)return
                                let result=["Lookup failed",""]
                                try{result=JSON.parse(text)}catch(e){}
                                deck.lookupStatus=result[1] ? "" : result[0]
                                deck.loadText(result[1] || deck.embedded,result[1] ? result[0] : "PLAYER")
                            }
                        }
                    }
                    function loadText(raw,src){
                        const rows=[],plain=[]
                        const offset=raw.match(/\[offset:\s*([+-]?\d+)\]/i)
                        for(let row of raw.slice(0,262144).split(/\r?\n/)){
                            row=row.trim()
                            if(!row || /^\[[a-z]+:.*\]$/i.test(row))continue
                            const re=/\[(\d+):(\d{1,2})(?:[.:](\d+))?\]/g
                            const words=row.replace(re,"").replace(/<\d+:\d+\.\d+>/g,"").trim()
                            if(!words)continue
                            plain.push({at:-1,words:words})
                            let m
                            while((m=re.exec(row))!==null){
                                rows.push({at:60*Number(m[1])+Number(m[2])+Number("0."+(m[3]||0))-(offset ? Number(offset[1])/1000 : 0),words:words})
                            }
                        }
                        synced=rows.length>0
                        lines=synced ? rows.sort((a,b)=>a.at-b.at) : plain
                        origin=src;follow=true
                        Qt.callLater(()=>{verses.positionViewAtBeginning();deck.centerLine()})
                    }
                    readonly property int activeLine:{
                        if(!synced || !player || !player.positionSupported)return -1
                        const now=timed ? seconds : player.position
                        let lo=0,hi=lines.length
                        while(lo<hi){const mid=(lo+hi)>>1;if(lines[mid].at<=now)lo=mid+1;else hi=mid}
                        return lo-1
                    }
                    function centerLine(){
                        if(follow && synced && lines.length)verses.currentIndex=Math.max(0,activeLine)
                    }
                    onActiveLineChanged:centerLine()
                    onCinemaChanged:Qt.callLater(()=>{if(follow && synced)verses.positionViewAtIndex(Math.max(0,activeLine),ListView.Center)})
                    Image {
                        visible:deck.reading;anchors.fill:parent;anchors.margins:1
                        source:visible ? (cover.status===Image.Ready ? cover.source : photo.currentImage) : ""
                        sourceSize:Qt.size(24,16);smooth:true;fillMode:Image.PreserveAspectCrop;opacity:.16
                    }
                    ParallelAnimation {
                        id:deckReveal
                        NumberAnimation {target:deck;property:"opacity";from:0;to:1;duration:145}
                        NumberAnimation {target:deck;property:"scale";from:.98;to:1;duration:180;easing.type:Easing.OutCubic}
                    }
                    Keys.onPressed:e=>{
                        if(e.key===Qt.Key_Escape){if(cinema)cinema=false;else shell.panel=""}
                        else if(e.key===Qt.Key_F)cinema=!cinema
                        else if(e.key===Qt.Key_L){cinema=false;lyrics=!lyrics}
                        else if(e.key===Qt.Key_Space)shell.playPause()
                        else if(e.key===Qt.Key_Tab)shell.switchSource()
                        else if(e.key===Qt.Key_Left || e.key===Qt.Key_Right){
                            const direction=e.key===Qt.Key_Left ? -1 : 1
                            if(e.modifiers & Qt.ShiftModifier)shell.skipTrack(direction)
                            else seekTo(seconds+direction*5)
                        } else return
                        e.accepted=true
                    }
                    MouseArea {anchors.fill:parent}
                    component DeckClick: MouseArea {
                        anchors.fill:parent;cursorShape:Qt.PointingHandCursor;hoverEnabled:true
                        Rectangle {anchors.fill:parent;color:photo.accent;opacity:parent.containsMouse ? .13 : 0}
                    }
                    component DeckButton: Rectangle {
                        id:keycap
                        required property string kind
                        property bool lit:false
                        property bool primary:false
                        signal push()
                        width:primary ? 94 : 62;height:42
                        color:primary ? photo.accent : keyHit.containsMouse ? Qt.alpha(photo.accent,.13) : "transparent"
                        border.color:primary || lit || keyHit.containsMouse ? photo.accent : "#59554e"
                        opacity:enabled ? 1 : .34
                        Canvas {
                            anchors.centerIn:parent;width:32;height:26
                            property string icon:keycap.kind
                            property color paintColor:keycap.primary ? shell.baseColor : keycap.lit ? photo.accent : shell.ink
                            onIconChanged:requestPaint()
                            onPaintColorChanged:requestPaint()
                            onPaint:{
                                const c=getContext("2d");c.reset();c.clearRect(0,0,width,height)
                                c.fillStyle=paintColor;c.strokeStyle=paintColor;c.lineWidth=1.8;c.lineJoin="round"
                                function path(a,fill) {
                                    c.beginPath();c.moveTo(a[0],a[1])
                                    for(let i=2;i<a.length;i+=2)c.lineTo(a[i],a[i+1])
                                    if(fill){c.closePath();c.fill()}else c.stroke()
                                }
                                if(icon==="pause"){c.fillRect(10,5,4,16);c.fillRect(18,5,4,16)}
                                else if(icon==="play")path([10,4,25,13,10,22],true)
                                else if(icon==="next" || icon==="prev"){
                                    if(icon==="prev"){c.translate(32,0);c.scale(-1,1)}
                                    path([8,6,20,13,8,20],true);c.fillRect(21,6,3,14)
                                }else if(icon==="mix"){
                                    path([5,7,10,7,21,19,27,19]);path([23,15,27,19,23,23])
                                    path([5,19,10,19,13,16]);path([19,10,22,7,27,7]);path([23,3,27,7,23,11])
                                }else{
                                    path([6,15,6,10,9,7,25,7]);path([21,3,25,7,21,11])
                                    path([26,11,26,16,23,19,7,19]);path([11,15,7,19,11,23])
                                    if(icon==="one"){c.fillRect(15,10,2,6);c.fillRect(13,11,2,1)}
                                }
                            }
                        }
                        MouseArea {id:keyHit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:keycap.push()}
                    }
                    Item {
                        x:19;y:10;width:parent.width-38;height:32
                        Row {
                            y:9;spacing:3
                            Repeater {model:3;Rectangle {width:4;height:13;rotation:18;color:photo.accent}}
                        }
                        Ink {x:31;height:parent.height;text:deck.cinema ? "KŌKEI  /  CINEMA" : "KŌKEI  /  STEREO";font.letterSpacing:1}
                        Ink {
                            anchors.right:expandDeck.left;anchors.rightMargin:9
                            width:parent.width-265;height:parent.height;horizontalAlignment:Text.AlignRight
                            text:deck.player ? deck.player.identity.toUpperCase()+(shell.sources.length>1 ? "  >" : "") : "STANDBY"
                            color:photo.accent;font.pixelSize:13
                            DeckClick {enabled:shell.sources.length>1;onClicked:shell.switchSource()}
                        }
                        Ink {
                            id:expandDeck;anchors.right:closePlayer.left;width:36;height:parent.height
                            text:deck.cinema ? "−" : "⛶";font.family:"DejaVu Sans";font.pixelSize:19;horizontalAlignment:Text.AlignHCenter
                            DeckClick {onClicked:deck.cinema=!deck.cinema}
                        }
                        Ink {
                            id:closePlayer;anchors.right:parent.right;width:28;height:parent.height
                            text:"×";horizontalAlignment:Text.AlignHCenter;font.pixelSize:20
                            DeckClick {onClicked:shell.panel=""}
                        }
                    }
                    Rectangle {x:19;y:49;width:parent.width-38;height:1;color:"#58544e"}
                    Row {
                        visible:!deck.cinema;x:19;y:50
                        Repeater {
                            model:["01  PLAYER","02  LYRICS"]
                            Item {
                                required property int index
                                required property string modelData
                                property bool selected:deck.lyrics===(index===1)
                                width:120;height:37
                                Ink {anchors.centerIn:parent;text:modelData;color:parent.selected ? photo.accent : shell.ink}
                                Rectangle {visible:parent.selected;anchors.bottom:parent.bottom;width:parent.width;height:2;color:photo.accent}
                                DeckClick {onClicked:deck.lyrics=parent.index===1}
                            }
                        }
                    }
                    Item {
                        visible:deck.reading
                        x:deck.cinema ? deck.width*.065 : 19
                        y:deck.cinema ? (deck.height-70-width-80)/2 : 100
                        width:deck.cinema ? Math.min(deck.width*.31,deck.height*.49) : deck.width-38
                        height:deck.cinema ? width+90 : 70
                        Image {
                            id:sleeve;width:deck.cinema ? parent.width : 70;height:width
                            source:parent.visible ? (cover.status===Image.Ready ? cover.source : photo.currentImage) : ""
                            sourceSize.width:720;fillMode:Image.PreserveAspectCrop
                            Rectangle {anchors.fill:parent;color:"transparent";border.color:"#66ffffff"}
                        }
                        Ink {
                            x:deck.cinema ? 0 : 84;y:deck.cinema ? sleeve.height+14 : 7
                            width:parent.width-x;text:deck.title || "Ready to play";font.pixelSize:deck.cinema ? 28 : 18
                        }
                        Ink {
                            x:deck.cinema ? 0 : 84;y:deck.cinema ? sleeve.height+53 : 40
                            width:parent.width-x;text:deck.artist;color:photo.accent;font.pixelSize:deck.cinema ? 22 : 15
                        }
                    }
                    Item {
                        visible:deck.reading;x:deck.cinema ? deck.width*.42 : 19;y:deck.cinema ? 80 : 182
                        width:deck.width-x-(deck.cinema ? deck.width*.045 : 19);height:deck.height-y-150
                        ListView {
                            id:verses;anchors.fill:parent;clip:true;model:deck.lines
                            preferredHighlightBegin:height/2-(deck.cinema ? 42 : 23)
                            preferredHighlightEnd:height/2+(deck.cinema ? 42 : 23)
                            highlightRangeMode:deck.synced && deck.follow ? ListView.StrictlyEnforceRange : ListView.NoHighlightRange
                            highlightMoveDuration:260;highlightMoveVelocity:-1
                            onMovementStarted:deck.follow=false
                            delegate:Item {
                                required property var modelData
                                required property int index
                                readonly property bool current:index===deck.activeLine
                                width:verses.width;height:Math.max(deck.cinema ? 84 : 46,words.implicitHeight+16)
                                Ink {
                                    id:words;anchors.centerIn:parent;width:parent.width-16
                                    text:parent.modelData.words;wrapMode:Text.Wrap;maximumLineCount:12
                                    horizontalAlignment:deck.cinema ? Text.AlignLeft : Text.AlignHCenter
                                    font.pixelSize:deck.cinema ? Math.min(38,deck.width/46) : 19
                                    color:parent.current || lineHit.containsMouse ? photo.accent : shell.ink
                                    opacity:parent.current || lineHit.containsMouse ? 1 : deck.activeLine<0 || Math.abs(parent.index-deck.activeLine)===1 ? .78 : .42
                                    Behavior on opacity {NumberAnimation {duration:170}}
                                }
                                MouseArea {
                                    id:lineHit;anchors.fill:parent;enabled:deck.synced && deck.seekable
                                    hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                                    onClicked:{deck.seekTo(parent.modelData.at);deck.follow=true;deck.centerLine()}
                                }
                            }
                        }
                        Ink {
                            visible:!deck.lines.length;anchors.centerIn:parent;width:parent.width-14
                            horizontalAlignment:Text.AlignHCenter;maximumLineCount:5;wrapMode:Text.Wrap
                            text:!deck.title ? "Start playback in an app" : reader.running || delayRead.running ? "READING…" :
                                (deck.lookupStatus || "Enable LRCLIB below or add lyrics") + "\n~/.local/share/kairo-kokei/lyrics/\n\n"+deck.title.replace(/\//g,"_")+".lrc"
                        }
                        Ink {
                            y:parent.height+5;height:22;text:deck.lines.length ? deck.origin+(deck.synced && deck.player?.positionSupported ? "  /  SYNC" : "  /  SCROLL") : "LRC  /  TXT"
                            opacity:.68;font.pixelSize:13
                        }
                        Ink {
                            anchors.horizontalCenter:parent.horizontalCenter;y:parent.height+5;height:22;color:photo.accent;font.pixelSize:13
                            text:shell.lyricsOnline ? "[ LRCLIB ON ]" : "[ LRCLIB OFF ]"
                            DeckClick {onClicked:shell.toggleLyricsOnline()}
                        }
                        Ink {
                            anchors.right:parent.right;y:parent.height+5;height:22;color:photo.accent;font.pixelSize:13
                            text:deck.synced && !deck.follow ? "[ FOLLOW ]" : "[ RELOAD ]"
                            DeckClick {onClicked:{if(deck.synced && !deck.follow){deck.follow=true;deck.centerLine();verses.positionViewAtIndex(Math.max(0,deck.activeLine),ListView.Center)}else deck.refreshLyrics()}}
                        }
                    }
                    Item {
                        visible:!deck.reading;x:19;y:103;width:136;height:136;clip:true
                        Image {
                            anchors.fill:parent;source:photo.currentImage;sourceSize.width:500
                            fillMode:Image.PreserveAspectCrop;visible:cover.status!==Image.Ready
                        }
                        Image {
                            id:cover;anchors.fill:parent;asynchronous:true;cache:false
                            source:deck.visible && deck.player ? deck.player.trackArtUrl || "" : ""
                            sourceSize:Qt.size(360,360);fillMode:Image.PreserveAspectCrop
                            visible:status===Image.Ready
                        }
                        Rectangle {anchors.fill:parent;color:"transparent";border.color:"#55fff8eb"}
                        Rectangle {
                            visible:cover.status!==Image.Ready;x:8;y:106;width:54;height:21;color:photo.accent
                            Ink {anchors.centerIn:parent;text:"F / "+shell.number;color:shell.baseColor;font.pixelSize:12}
                        }
                    }
                    Item {
                        visible:!deck.reading;x:174;y:103;width:parent.width-193;height:136
                        Row {
                            spacing:8
                            Rectangle {y:4;width:8;height:8;color:photo.accent}
                            Ink {
                                text:!deck.player ? "NO SOURCE" : shell.spinning ? "PLAYING" :
                                    deck.player.playbackState===MprisPlaybackState.Paused ? "PAUSED" : "STOPPED"
                                color:photo.accent;font.pixelSize:13;font.letterSpacing:1
                            }
                        }
                        Ink {
                            y:24;width:parent.width;maximumLineCount:2;wrapMode:Text.Wrap
                            text:deck.player ? deck.player.trackTitle || deck.player.identity : "Ready to play"
                            font.pixelSize:21
                        }
                        Ink {
                            y:83;width:parent.width;font.pixelSize:16;color:photo.accent
                            text:deck.player ? deck.player.trackArtist || deck.player.identity : "Start playback in an app"
                        }
                        Ink {
                            y:111;width:parent.width;opacity:.74;font.pixelSize:14
                            text:deck.player ? deck.player.trackAlbum || "" : "MPRIS  /  AUTO"
                        }
                    }
                    Item {
                        x:19;y:deck.height-121;width:parent.width-38;height:47
                        Row {
                            width:parent.width;spacing:2;y:6
                            Repeater {
                                model:48
                                Rectangle {
                                    required property int index
                                    width:(parent.width-94)/48;height:10
                                    color:deck.timed && index<Math.round(deck.seconds*48/deck.duration) ? photo.accent : Qt.alpha(shell.ink,.19)
                                }
                            }
                        }
                        Ink {y:22;text:deck.timed ? deck.stamp(deck.seconds) : "--:--";font.pixelSize:13}
                        Ink {y:22;anchors.right:parent.right;text:deck.timed ? deck.stamp(deck.duration) : "--:--";font.pixelSize:13}
                        Ink {
                            anchors.horizontalCenter:parent.horizontalCenter;y:22;font.pixelSize:12;opacity:.7
                            text:shell.sources.length>1 ? "SOURCE "+(shell.sources.indexOf(deck.player)+1)+" / "+shell.sources.length+"   [ TAB ]" :
                                deck.player && !deck.timed ? "NO TIMELINE" : ""
                        }
                        MouseArea {
                            id:seekHit;width:parent.width;height:24;enabled:deck.seekable
                            cursorShape:Qt.PointingHandCursor
                            onPressed:e=>deck.scrubbing=Math.max(0,Math.min(1,e.x/width))
                            onPositionChanged:e=>{if(pressed && deck.scrubbing>=0)deck.scrubbing=Math.max(0,Math.min(1,e.x/width))}
                            onReleased:{if(deck.scrubbing>=0)deck.seekTo(deck.scrubbing*deck.duration);deck.scrubbing=-1}
                            onCanceled:deck.scrubbing=-1
                        }
                    }
                    Row {
                        y:deck.height-63;anchors.horizontalCenter:parent.horizontalCenter;spacing:9
                        DeckButton {
                            kind:"mix";enabled:!!deck.player && deck.player.shuffleSupported && deck.player.canControl
                            lit:enabled && deck.player.shuffle
                            onPush:deck.player.shuffle=!deck.player.shuffle
                        }
                        DeckButton {kind:"prev";enabled:!!deck.player && deck.player.canGoPrevious;onPush:shell.skipTrack(-1)}
                        DeckButton {kind:shell.spinning ? "pause" : "play";primary:true;enabled:!!deck.player && deck.player.canTogglePlaying;onPush:shell.playPause()}
                        DeckButton {kind:"next";enabled:!!deck.player && deck.player.canGoNext;onPush:shell.skipTrack(1)}
                        DeckButton {
                            kind:enabled && deck.player.loopState===MprisLoopState.Track ? "one" : "repeat"
                            enabled:!!deck.player && deck.player.loopSupported && deck.player.canControl
                            lit:enabled && deck.player.loopState!==MprisLoopState.None
                            onPush:deck.repeatMode()
                        }
                    }
                }
                Rectangle {
                    id:calendarCard
                    visible:shell.calendarMode && popup.visible
                    width:Math.min(404,parent.width-28)
                    height:calendarBody.height+28
                    x:parent.width-width-14; y:strip.height+14
                    color:shell.baseColor; border.color:"#80796f"
                    property date selected:new Date()
                    readonly property int year:selected.getFullYear()
                    readonly property int month:selected.getMonth()
                    readonly property int offset:(new Date(year,month,1,12).getDay()+6)%7
                    readonly property string todayKey:shell.dayKey(photo.now)
                    readonly property int stepHeight:popup.height<720 ? 32 : 39
                    onTodayKeyChanged:if(visible && !note.activeFocus && shell.dayKey(selected)===lastToday)pick(photo.now)
                    property string lastToday:""
                    function pick(d) {
                        if(d.getFullYear()<1000 || d.getFullYear()>9999)return
                        selected=new Date(d.getFullYear(),d.getMonth(),d.getDate(),12)
                        lastToday=todayKey
                        note.text=shell.noteFor(selected)
                        note.cursorPosition=0
                        forceActiveFocus()
                    }
                    function jumpMonth(n) {
                        const day=Math.min(selected.getDate(),new Date(year,month+n+1,0,12).getDate())
                        pick(new Date(year,month+n,day,12))
                    }
                    function reset() {pick(new Date()); calendarReveal.restart()}
                    Keys.onPressed:e=>{
                        if(e.key===Qt.Key_Escape)shell.panel=""
                        else if(e.key===Qt.Key_Home || e.key===Qt.Key_T)pick(new Date())
                        else if(e.key===Qt.Key_PageUp)jumpMonth(-1)
                        else if(e.key===Qt.Key_PageDown)jumpMonth(1)
                        else if(e.key===Qt.Key_Return || e.key===Qt.Key_Enter){note.forceActiveFocus();note.cursorPosition=note.length}
                        else {
                            const delta=e.key===Qt.Key_Left ? -1 : e.key===Qt.Key_Right ? 1 : e.key===Qt.Key_Down ? 7 : e.key===Qt.Key_Up ? -7 : 0
                            if(!delta)return
                            pick(new Date(year,month,selected.getDate()+delta,12))
                        }
                        e.accepted=true
                    }
                    ParallelAnimation {
                        id:calendarReveal
                        NumberAnimation {target:calendarCard; property:"opacity"; from:0; to:1; duration:145}
                        NumberAnimation {target:calendarCard; property:"y"; from:strip.height; to:strip.height+14; duration:180; easing.type:Easing.OutCubic}
                    }
                    MouseArea {
                        anchors.fill:parent
                        onClicked:calendarCard.forceActiveFocus()
                        onWheel:e=>{
                            if(e.angleDelta.y && !pageDelay.running) {
                                calendarCard.jumpMonth(e.angleDelta.y>0 ? -1 : 1)
                                pageDelay.start()
                            }
                            e.accepted=true
                        }
                    }
                    Timer {id:pageDelay;interval:180}
                    component CalButton: Rectangle {
                        id:nav
                        property string caption
                        signal tapped()
                        width:32; height:30
                        color:tap.containsMouse ? photo.accent : "transparent"
                        border.color:tap.containsMouse ? photo.accent : "#554f48"
                        Ink {
                            anchors.centerIn:parent; font.pixelSize:nav.caption.length>1 ? 13 : 18
                            text:nav.caption; color:tap.containsMouse ? shell.baseColor : shell.ink
                        }
                        MouseArea {id:tap;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:nav.tapped()}
                    }
                    Column {
                        id:calendarBody
                        x:15;y:14;width:parent.width-30
                        Item {
                            width:parent.width;height:36
                            Rectangle {width:11;height:11;y:7;color:photo.accent}
                            Ink {x:23; height:25;text:"KŌKEI  /  CALENDAR";font.pixelSize:15;font.letterSpacing:1}
                            Ink {anchors.right:closeDate.left;anchors.rightMargin:12;height:25;color:photo.accent;font.pixelSize:13;text:shell.number}
                            CalButton {id:closeDate;caption:"×";width:26;height:25;anchors.right:parent.right;onTapped:shell.panel=""}
                        }
                        Item {
                            width:parent.width;height:popup.height<720 ? 80 : 108
                            clip:true
                            Image {
                                anchors.fill:parent; source:photo.currentImage; sourceSize.width:900
                                fillMode:Image.PreserveAspectCrop;asynchronous:true
                            }
                            Rectangle {anchors.fill:parent;color:"#52000000"}
                            Rectangle {
                                width:197;height:parent.height;color:"#aa060606"
                                Ink {x:14; anchors.verticalCenter:parent.verticalCenter; text:Qt.formatDate(calendarCard.selected,"dd");font.pixelSize:49;color:"#fff8eb"}
                                Column {
                                    x:86;anchors.verticalCenter:parent.verticalCenter;spacing:5
                                    Ink {text:Qt.formatDate(calendarCard.selected,"dddd").toUpperCase();font.pixelSize:15;color:"#fff8eb"}
                                    Ink {text:Qt.formatDate(calendarCard.selected,"MMM yyyy").toUpperCase();font.pixelSize:13;color:photo.accent}
                                }
                            }
                            Rectangle {
                                anchors.right:parent.right; anchors.rightMargin:10; anchors.bottom:parent.bottom; anchors.bottomMargin:11
                                width:Math.min(155,stockTag.implicitWidth+18); height:24;color:photo.accent
                                Ink {
                                    id:stockTag;anchors.centerIn:parent;width:Math.min(137,implicitWidth)
                                    text:(shell.custom ? shell.custom.name : photo.stocks[shell.chosen]).toUpperCase()
                                    color:shell.baseColor;font.pixelSize:13
                                }
                            }
                        }
                        Item {
                            width:parent.width;height:55
                            Ink {
                                anchors.verticalCenter:parent.verticalCenter
                                text:Qt.formatDate(calendarCard.selected,"MMMM yyyy").toUpperCase()
                                font.pixelSize:19
                            }
                            Row {
                                anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;spacing:6
                                CalButton {caption:"<";onTapped:calendarCard.jumpMonth(-1)}
                                CalButton {caption:"TODAY";width:67;onTapped:calendarCard.pick(new Date())}
                                CalButton {caption:">";onTapped:calendarCard.jumpMonth(1)}
                            }
                        }
                        Rectangle {width:parent.width;height:1;color:"#534d47"}
                        Row {
                            width:parent.width
                            Repeater {
                                model:["MO","TU","WE","TH","FR","SA","SU"]
                                Ink {
                                    required property string modelData
                                    required property int index
                                    width:calendarBody.width/7;height:32;text:modelData
                                    horizontalAlignment:Text.AlignHCenter; font.pixelSize:13
                                    color:index>=5 ? photo.accent : shell.ink
                                }
                            }
                        }
                        Grid {
                            columns:7;spacing:0
                            Repeater {
                                model:42
                                Item {
                                    id:day
                                    required property int index
                                    width:calendarBody.width/7;height:calendarCard.stepHeight
                                    readonly property date dateValue:new Date(calendarCard.year,calendarCard.month,1-calendarCard.offset+index,12)
                                    readonly property bool picked:shell.dayKey(dateValue)===shell.dayKey(calendarCard.selected)
                                    readonly property bool today:shell.dayKey(dateValue)===calendarCard.todayKey
                                    readonly property bool localMonth:dateValue.getMonth()===calendarCard.month
                                    Rectangle {
                                        anchors.centerIn:parent;width:parent.width-5;height:parent.height-4
                                        color:day.picked ? photo.accent : dayHit.containsMouse ? Qt.alpha(photo.accent,.18) : "transparent"
                                        border.width:day.today && !day.picked ? 1 : 0;border.color:photo.accent
                                        Ink {
                                            anchors.centerIn:parent;text:String(day.dateValue.getDate()); font.pixelSize:16
                                            color:day.picked ? shell.baseColor : shell.ink
                                            opacity:day.localMonth || dayHit.containsMouse ? 1 : .37
                                        }
                                        Rectangle {
                                            visible:shell.noteFor(day.dateValue).length>0
                                            width:5;height:5;x:parent.width-8;y:3
                                            color:day.picked ? shell.baseColor : photo.accent
                                        }
                                    }
                                    MouseArea {id:dayHit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:calendarCard.pick(day.dateValue)}
                                }
                            }
                        }
                        Item {width:1;height:9}
                        Rectangle {width:parent.width;height:1;color:"#534d47"}
                        Item {
                            width:parent.width;height:34
                            Ink {height:parent.height; text:"DAY NOTE";font.pixelSize:13; color:photo.accent}
                            Ink {height:parent.height;anchors.right:parent.right;font.pixelSize:12;opacity:.72;text:shell.entriesByDay ? (note.activeFocus ? note.length+" / 160" : shell.dayKey(calendarCard.selected)) : "NOTES UNAVAILABLE"}
                        }
                        Rectangle {
                            width:parent.width;height:37;color:"transparent";border.color:note.activeFocus ? photo.accent : "#534d47"
                            Ink {x:10;height:parent.height;visible:!note.text && !note.activeFocus;opacity:.56;text:"Add a note for this date…";font.pixelSize:14}
                            TextInput {
                                id:note
                                anchors.fill:parent;anchors.leftMargin:10;anchors.rightMargin:10;clip:true
                                maximumLength:160;enabled:!!shell.entriesByDay
                                verticalAlignment:TextInput.AlignVCenter;color:shell.ink
                                font.family:dot.name;font.pixelSize:15;selectionColor:photo.accent;selectedTextColor:shell.baseColor
                                onTextEdited:shell.storeNote(calendarCard.selected,text)
                                onAccepted:calendarCard.forceActiveFocus()
                                Keys.onEscapePressed:e=>{calendarCard.forceActiveFocus();e.accepted=true}
                            }
                        }
                    }
                }
                Rectangle {
                    id:card
                    visible:!shell.calendarMode && !shell.stereoMode
                    property bool power:false
                    property string confirm:""
                    width:Math.min(380,parent.width-28); height:body.height+24
                    x:parent.width-width-14; y:strip.height+14
                    color:shell.baseColor; border.color:"#998f81"; focus:true
                    ParallelAnimation {
                        id:reveal
                        NumberAnimation {target:card; property:"opacity"; from:0; to:1; duration:140}
                        NumberAnimation {target:card; property:"y"; from:strip.height; to:strip.height+14; duration:180; easing.type:Easing.OutCubic}
                    }
                    Keys.onEscapePressed: {
                        if (confirm) confirm=""
                        else if (power) power=false
                        else shell.panel=""
                    }
                    MouseArea { anchors.fill:parent }
                    component Rule: Rectangle {width:body.width; height:1; color:"#645f56"}
                    component Click: MouseArea {
                        anchors.fill:parent; hoverEnabled:true; cursorShape:Qt.PointingHandCursor
                        Rectangle {anchors.fill:parent; color:photo.accent; opacity:parent.containsMouse ? .11 : 0}
                    }
                    component SwitchLine: Item {
                        id:sw
                        required property string title
                        required property string symbol
                        required property string code
                        readonly property var stateValue:shell.info[code]
                        width:body.width; height:48; enabled:stateValue!=null; opacity:enabled ? 1 : .48
                        Glyph {width:32; height:parent.height; symbol:sw.symbol; size:25}
                        Ink {x:49; height:parent.height; text:sw.title; font.pixelSize:17}
                        Rectangle {
                            anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter
                            width:50; height:19; color:sw.stateValue ? photo.accent : "#494642"; visible:sw.enabled
                            Rectangle {width:16;height:15;y:2;x:sw.stateValue ? 32 : 2;color:sw.stateValue ? "#151311" : "#eee7db"; Behavior on x { NumberAnimation {duration:130} }}
                        }
                        Ink {anchors.right:parent.right; height:parent.height; visible:!sw.enabled; text:"N/A"}
                        Click {onClicked:shell.send(sw.code,!sw.stateValue,output.modelData.name)}
                    }
                    component Meter: Item {
                        id:m
                        required property string code
                        required property string title
                        required property string symbol
                        required property var value
                        property int preview:-1
                        readonly property int shown:preview>=0 ? preview : (value||0)
                        width:body.width; height:68; enabled:value!=null; opacity:enabled ? 1 : .48
                        function put(n) {
                            preview=Math.max(code==="light" ? 5 : 0,Math.min(100,Math.round(n)))
                            shell.send(code,preview,output.modelData.name)
                            if(code==="light")shell.sendLevel("light",preview,false,output.modelData.name)
                            settle.restart()
                        }
                        Timer {id:settle; interval:m.code==="light" ? 1300 : 500; onTriggered:m.preview=-1}
                        Glyph {
                            width:32; height:parent.height; symbol:m.symbol; size:26
                            Click {enabled:m.code==="volume"; onClicked:shell.send("mute",true,output.modelData.name)}
                        }
                        Ink {x:49; y:10; text:m.title; font.pixelSize:17}
                        Ink {anchors.right:parent.right; y:10; text:m.enabled ? m.shown+"%" : "N/A"}
                        Row {
                            x:49; y:40; width:parent.width-x; spacing:3
                            Repeater {
                                model:20
                                Rectangle {
                                    required property int index
                                    width:(parent.width-57)/20; height:10
                                    color:index<Math.round(m.shown/5) ? photo.accent : "#423e38"
                                }
                            }
                        }
                        MouseArea {
                            x:49; y:26; width:parent.width-x; height:40
                            cursorShape:Qt.PointingHandCursor
                            onPressed:e=>m.preview=Math.round(100*e.x/width)
                            onPositionChanged:e=>{if(pressed)m.preview=Math.max(0,Math.min(100,Math.round(100*e.x/width)))}
                            onReleased:e=>m.put(100*e.x/width)
                            onCanceled:m.preview=-1
                            onWheel:e=>m.put(m.shown+(e.angleDelta.y>0 ? 5 : -5))
                        }
                    }
                    Column {
                        id:body; x:18; y:12; width:parent.width-36
                        Item {
                            height:41; width:parent.width
                            Rectangle {width:12; height:12; y:13; color:photo.accent}
                            Ink {x:26; height:38; text:card.power ? "POWER" : "QUICK SETTINGS"; font.letterSpacing:1; font.pixelSize:17}
                            Ink {
                                width:36; height:38; horizontalAlignment:Text.AlignHCenter
                                anchors.right:parent.right; text:card.power ? "<" : "×"; font.pixelSize:22
                                Click {onClicked:{if(card.power){card.power=false;card.confirm=""} else shell.panel=""}}
                            }
                        }
                        Rule {}
                        Column {
                            width:parent.width; visible:!card.power
                            SwitchLine {title:"Wi-Fi"; symbol:"wifi"; code:"wifi"}
                            SwitchLine {title:"Bluetooth"; symbol:"bt"; code:"bt"}
                            Rule {}
                            Meter {title:shell.info.mute ? "Volume  /  MUTED" : "Volume"; symbol:shell.info.mute ? "mute" : "sound"; code:"volume"; value:shell.info.volume}
                            Meter {title:"Brightness"; symbol:"sun"; code:"light"; value:output.level}
                            Rule {}
                            SwitchLine {title:"Do not disturb"; symbol:"moon"; code:"dnd"}
                            Rule {}
                            Item {
                                width:parent.width; height:56
                                Item {
                                    y:6; width:parent.width-64; height:50
                                    Image {source:photo.currentImage; sourceSize.width:128; width:66; height:38; y:6; fillMode:Image.PreserveAspectCrop}
                                    Ink {x:80; width:parent.width-82; height:parent.height; text:output.stock+"  >"}
                                    Click {onClicked:output.sheet()}
                                }
                                Rectangle {x:parent.width-58; y:14; width:1; height:34; color:"#645f56"}
                                Glyph {width:48; anchors.right:parent.right; y:6; height:50; symbol:"power"; size:27
                                    Click {onClicked:card.power=true}
                                }
                            }
                        }
                        Repeater {
                            model:card.power ? ["Suspend","Log out","Restart","Power off"] : []
                            Ink {
                                required property string modelData
                                width:body.width; height:48
                                text:card.confirm===modelData ? "Confirm  /  "+modelData+"  ?" : modelData
                                color:card.confirm===modelData ? photo.accent : shell.ink
                                Click {onClicked:{
                                    const name=parent.modelData
                                    if(card.confirm!==name) card.confirm=name
                                    else {card.confirm="";shell.send("power",name,output.modelData.name)}
                                }}
                            }
                        }
                        Ink {visible:shell.failure!==""; text:shell.failure; color:photo.accent; height:28}
                    }
                }
            }
        }
    }
}
