import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
ShellRoot {
    id:shell
    property string panel:""
    property var book:({index:0,custom:[]})
    readonly property var custom:book.custom[book.index-6] || null
    readonly property int chosen:custom ? 0 : book.index
    readonly property color ink:custom ? custom.ink : "#fff8eb"
    readonly property color baseColor:custom ? custom.base : "#101012"
    FileView {
        path:Quickshell.env("HOME")+"/.config/kairo-kokei/rolls.json"
        watchChanges:true;preload:true
        onFileChanged:reload()
        onLoaded:{
            try {
                const b=JSON.parse(text())
                if(Array.isArray(b.custom) && Number.isInteger(b.index) && b.index>=0 && b.index<6+b.custom.length)shell.book=b
            } catch(e){console.warn(e)}
        }
    }
    Scope {
        id:app
        property bool demo:false
        property string mode:""
        property string wanted:""
        property string monitor:""
        readonly property int roll:shell.book.index
        readonly property string stock:shell.custom ? shell.custom.name : ["Signal","Phosphor","Amber","Carbon","Blueprint","Thermal"][shell.chosen]
        readonly property color accent:shell.custom ? shell.custom.accent : ["#ff4937","#76edaf","#ffb345","#dedede","#78caff","#ffeccc"][shell.chosen]
        readonly property color ink:shell.ink
        readonly property color surface:shell.baseColor
        readonly property var targetScreen:Quickshell.screens.find(s=>s.name===monitor) || Quickshell.screens[0]
        function closeMenu(){mode="";wanted="";if(demo)Qt.quit()}
        function showMenu(which,outputName){
            shell.panel=""
            monitor=outputName
            query.clear()
            results.currentIndex=0
            results.positionViewAtBeginning()
            powerUI.reset()
            mode=which
            Qt.callLater(()=>{if(mode==="apps")query.forceActiveFocus();else if(mode==="power")powerUI.forceActiveFocus()})
        }
        function toggle(which){
            if(mode===which || wanted===which){closeMenu();return}
            mode=""
            wanted=which
            if(!locate.running)locate.running=true
        }
        Process {
            id:locate; command:["niri","msg","-j","focused-output"]
            stdout:StdioCollector {
                onStreamFinished:{
                    let name=""
                    try{name=JSON.parse(text).name}catch(e){}
                    const pending=app.wanted
                    app.wanted=""
                    if(pending)app.showMenu(pending,name)
                }
            }
        }
        IpcHandler {
            target:"kokeiHub"
            function ping(): string { return "ready" }
            function applications(): void {app.toggle("apps")}
            function power(): void {app.toggle("power")}
        }
    readonly property string base: Quickshell.env("HOME")+"/.local/share/kairo-kokei-alpha1"
    readonly property var entries: {
        let list = [{name:"Kōkei Terminal", icon:"utilities-terminal", detail:"Kitty · Fish", words:"kitty fish terminal shell", action:"terminal"},
                    {name:"Contact Sheet",icon:"preferences-desktop-wallpaper",detail:"Film Studio",words:"wallpaper photo background theme",action:"photos"}]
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
        app.closeMenu()
    }
    PanelWindow {
        id: win
        screen: app.targetScreen
        visible: app.mode==="apps"
        anchors {top:true; bottom:true; right:true; left:true}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        color: "#57000000"
        FontLoader { id: dot; source: "file://"+app.base+"/DotMatrixMono-Regular.ttf" }
        component LaunchInk: Text {
            color:app.ink; font.family: dot.name; font.pixelSize:15
            textFormat:Text.PlainText; elide:Text.ElideRight; maximumLineCount:1
        }
        MouseArea {anchors.fill:parent; onClicked:app.closeMenu()}
        Rectangle {
            id: card
            anchors.centerIn:parent
            width: Math.min(620,parent.width-36)
            height: 156+44*Math.max(1,Math.min(8,Math.floor((parent.height-208)/44)))
            color:app.surface; border.color:"#605b55"
            MouseArea { anchors.fill:parent }
            Rectangle {width:54;height:3;color:app.accent;x:1;y:1}
            LaunchInk {x:22;y:17;text:"KŌKEI   /   APPLICATIONS"; font.letterSpacing:1.5; font.pixelSize:14}
            LaunchInk {anchors.right:parent.right; anchors.rightMargin:22;y:17;color:app.accent;text:String(app.roll+1).padStart(2,"0")+"  "+app.stock.toUpperCase()}
            LaunchInk {x:20;y:54;text:"›";color:app.accent;font.pixelSize:28}
            TextInput {
                id: query
                x:50;y:53;width:parent.width-76;height:36;clip:true;focus:true
                color:app.ink;selectionColor:app.accent;selectedTextColor:app.surface
                font.family:dot.name;font.pixelSize:23
                verticalAlignment:TextInput.AlignVCenter
                Component.onCompleted: if(win.visible)forceActiveFocus()
                LaunchInk {visible:!query.text&&!query.preeditText; anchors.verticalCenter:parent.verticalCenter;x:3;text:"Search applications";font.pixelSize:22;color:"#98938e"}
                onTextChanged: Qt.callLater(()=>{results.currentIndex=results.count ? 0 : -1;results.positionViewAtBeginning()})
                Keys.onPressed: event=>{
                    if (event.key===Qt.Key_Escape) app.closeMenu()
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
                        asynchronous:true;sourceSize.width:32;sourceSize.height:32
                        source: !row.modelData.icon ? "" : row.modelData.icon.startsWith("/") ? "file://"+row.modelData.icon : Quickshell.iconPath(row.modelData.icon,true)
                    }
                    LaunchInk {visible:logo.status!==Image.Ready;anchors.centerIn:logo;text:row.modelData.name.charAt(0);color:row.picked?app.surface:app.accent}
                    LaunchInk {x:50;anchors.verticalCenter:parent.verticalCenter;width:parent.width*0.64-52;text:row.modelData.name;font.pixelSize:18;color:row.picked?app.surface:app.ink}
                    LaunchInk {anchors.right:parent.right;anchors.rightMargin:14;anchors.verticalCenter:parent.verticalCenter;width:parent.width*0.32;horizontalAlignment:Text.AlignRight;font.pixelSize:13;color:row.picked?app.surface:"#bab4ae";text:row.modelData.detail}
                    MouseArea {
                        anchors.fill:parent;hoverEnabled:true
                        onPositionChanged: mouse=>{if(containsMouse) results.currentIndex=row.index}
                        onClicked:app.openApp(row.modelData)
                    }
                }
                LaunchInk {visible:!results.count;text:"No matches. Try a shorter name.";anchors.centerIn:parent}
            }
            LaunchInk {x:22;y:parent.height-30;font.pixelSize:13;text:"↑ ↓  SELECT     ENTER  OPEN     ESC  CLOSE";color:"#bcb5aa"}
            LaunchInk {anchors.right:parent.right;anchors.rightMargin:22;y:parent.height-30;font.pixelSize:13;text:String(results.count)+" APPS";color:app.accent}
        }
    }
        PanelWindow {
            id:powerWin
            screen:app.targetScreen
            visible:app.mode==="power"
            anchors {top:true;bottom:true;left:true;right:true}
            WlrLayershell.layer:WlrLayer.Overlay
            WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive
            exclusionMode:ExclusionMode.Ignore
            color:app.surface
            Item {
                id:powerUI
                anchors.fill:parent
                focus:true
                readonly property real u:Math.min(width/1366,height/768,1.25)
                property int selected:0
                property bool confirm:false
                property string hint:""
                readonly property var names:["LOCK","SUSPEND","LOG OUT","RESTART","SHUTDOWN"]
                readonly property var descriptions:["Darkroom   /   Lock this session","Sleep only   /   Use Lock first for privacy","End this session   /   Save your work","Restart computer   /   Save your work","Power off   /   Save your work"]
                property string clock:""
                property string today:""
                function tick(){
                    const d=new Date()
                    clock=Qt.formatTime(d,"HH:mm")
                    today=Qt.formatDate(d,"ddd   dd   MMM   yyyy").toUpperCase()
                }
                Timer {interval:1000;running:powerWin.visible;repeat:true;onTriggered:powerUI.tick()}
                function reset(){selected=0;confirm=false;hint="";tick()}
                function cancel(){if(confirm){confirm=false;hint=""}else app.closeMenu()}
                function selectItem(i){selected=i;hint="";confirm=false}
                function choose(i){
                    if(confirm)return
                    selectItem(i)
                    if(i===0)execute()
                    else confirm=true
                }
                function execute(){
                    const i=selected
                    if(i!==0 && !confirm)return
                    if(app.demo){hint="PREVIEW   /   "+names[i]+"   /   NO ACTION TAKEN";confirm=false;return}
                    const args=[["python3",app.base+"/session/darkroom.py","--lock"],["systemctl","suspend"],["niri","msg","action","quit","--skip-confirmation"],["systemctl","reboot"],["systemctl","poweroff"]]
                    confirm=false
                    app.closeMenu()
                    Quickshell.execDetached(args[i])
                }
                Keys.onPressed:e=>{
                    if(e.isAutoRepeat){e.accepted=true;return}
                    if(e.key===Qt.Key_Escape)cancel()
                    else if(e.key===Qt.Key_Enter || e.key===Qt.Key_Return){if(confirm)execute();else choose(selected)}
                    else if(!confirm && (e.key===Qt.Key_Right || e.key===Qt.Key_Down))selectItem((selected+1)%5)
                    else if(!confirm && (e.key===Qt.Key_Left || e.key===Qt.Key_Up))selectItem((selected+4)%5)
                    else if(!confirm && e.key>=Qt.Key_1 && e.key<=Qt.Key_5)selectItem(e.key-Qt.Key_1)
                    else return
                    e.accepted=true
                }
                Image {
                    id:backdrop;anchors.fill:parent;asynchronous:true
                    source:powerWin.visible ? (shell.custom ? shell.custom.image : "file://"+app.base+"/wallpapers/"+(app.roll+1)+".jpg") : ""
                    sourceSize.width:GraphicsInfo.api===GraphicsInfo.Software ? 210 : 1050;fillMode:Image.PreserveAspectCrop
                    layer.enabled:powerWin.visible && GraphicsInfo.api!==GraphicsInfo.Software
                    layer.effect:MultiEffect {blurEnabled:true;blur:.65;blurMax:28}
                }
                Rectangle {anchors.fill:parent;color:app.surface;opacity:.68}
                component PowerText:Text {
                    property real px:16
                    font.family:dot.name;font.pixelSize:Math.round(px*powerUI.u)
                    color:app.ink;textFormat:Text.PlainText;verticalAlignment:Text.AlignVCenter
                }
                PowerText {x:42*powerUI.u;y:35*powerUI.u;color:app.accent;text:"///   KŌKEI   /   POWER";px:19}
                PowerText {anchors.right:parent.right;anchors.rightMargin:42*powerUI.u;y:35*powerUI.u;text:(app.demo?"PREVIEW    /    ":"")+"ROLL "+String(Math.floor(app.roll/6)+1).padStart(2,"0")+"   /   "+String(app.roll+1).padStart(2,"0")+"   "+app.stock.toUpperCase()}
                Rectangle {x:42*powerUI.u;y:73*powerUI.u;width:parent.width-2*x;height:1;color:Qt.alpha(app.ink,.35)}
                PowerText {anchors.horizontalCenter:parent.horizontalCenter;anchors.verticalCenter:parent.verticalCenter;anchors.verticalCenterOffset:-182*powerUI.u;text:powerUI.clock;px:114}
                PowerText {anchors.horizontalCenter:parent.horizontalCenter;anchors.verticalCenter:parent.verticalCenter;anchors.verticalCenterOffset:-92*powerUI.u;text:powerUI.today;px:19}
                Row {
                    anchors.centerIn:parent;anchors.verticalCenterOffset:46*powerUI.u
                    spacing:14*powerUI.u
                    Repeater {
                        model:powerUI.names
                        Rectangle {
                            id:tile
                            required property int index
                            required property string modelData
                            readonly property bool picked:powerUI.selected===index
                            readonly property color fg:picked ? app.surface : app.ink
                            width:156*powerUI.u;height:146*powerUI.u
                            color:picked ? app.accent : Qt.alpha(app.surface,.87)
                            border.color:picked ? app.accent : Qt.alpha(app.ink,.4)
                            opacity:powerUI.confirm && !picked ? .32 : 1
                            PowerText {x:12*powerUI.u;y:10*powerUI.u;text:"0"+(tile.index+1);color:tile.picked?tile.fg:app.accent;px:13}
                            Canvas {
                                width:46*powerUI.u;height:width;anchors.centerIn:parent;anchors.verticalCenterOffset:-9*powerUI.u
                                property color stroke:tile.fg
                                onStrokeChanged:requestPaint()
                                onPaint:{
                                    const c=getContext("2d");c.reset();c.clearRect(0,0,width,height)
                                    c.scale(width/48,height/48);c.lineWidth=2.7;c.lineJoin="round";c.lineCap="round";c.strokeStyle=stroke
                                    function line(...a){c.beginPath();c.moveTo(a[0],a[1]);for(let j=2;j<a.length;j+=2)c.lineTo(a[j],a[j+1]);c.stroke()}
                                    function arc(x,y,r,a,b){c.beginPath();c.arc(x,y,r,a,b);c.stroke()}
                                    switch(tile.index){
                                    case 0: c.strokeRect(10,20,28,21);arc(24,15,9,Math.PI,2*Math.PI);line(15,15,15,20);line(33,15,33,20);line(24,28,24,33);break
                                    case 1: c.beginPath();c.moveTo(22,6);c.bezierCurveTo(0,9,2,42,25,42);c.bezierCurveTo(34,42,40,36,42,29);c.bezierCurveTo(26,34,15,19,22,6);c.stroke();break
                                    case 2: line(23,7,7,7,7,41,23,41);line(17,24,42,24);line(33,15,42,24,33,33);break
                                    case 3: arc(24,24,17,-.55,5.2);line(30,3,33,10,25,13);break
                                    case 4: arc(24,25,17,-1,4.15);line(24,4,24,23);break
                                    }
                                }
                            }
                            PowerText {anchors.horizontalCenter:parent.horizontalCenter;y:108*powerUI.u;text:tile.modelData;color:tile.fg;px:17}
                            MouseArea {anchors.fill:parent;enabled:!powerUI.confirm;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                                onPositionChanged:if(containsMouse && !tile.picked)powerUI.selectItem(tile.index)
                                onClicked:powerUI.choose(tile.index)}
                        }
                    }
                }
                PowerText {anchors.centerIn:parent;anchors.verticalCenterOffset:167*powerUI.u;px:18
                    text:powerUI.hint || powerUI.descriptions[powerUI.selected]}
                Row {
                    anchors.centerIn:parent;anchors.verticalCenterOffset:228*powerUI.u;spacing:14*powerUI.u
                    visible:powerUI.confirm
                    Repeater {
                        model:["CANCEL","CONFIRM"]
                        Rectangle {
                            required property int index
                            required property string modelData
                            width:168*powerUI.u;height:44*powerUI.u
                            color:buttonHit.containsMouse ? app.accent : app.surface
                            border.color:index ? app.accent : app.ink
                            PowerText {anchors.centerIn:parent;text:parent.modelData;color:buttonHit.containsMouse ? app.surface : app.ink}
                            MouseArea {id:buttonHit;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                                onClicked:parent.index ? powerUI.execute() : powerUI.cancel()}
                        }
                    }
                }
                PowerText {x:42*powerUI.u;anchors.bottom:parent.bottom;anchors.bottomMargin:34*powerUI.u
                    text:powerUI.confirm ? "ENTER   CONFIRM      ESC   BACK" : "←  →   SELECT       ENTER   OPEN       ESC   CLOSE";px:15}
                PowerText {anchors.right:parent.right;anchors.rightMargin:42*powerUI.u;anchors.bottom:parent.bottom;anchors.bottomMargin:34*powerUI.u;text:"[  CLOSE  ]";color:app.accent
                    MouseArea {anchors.fill:parent;cursorShape:Qt.PointingHandCursor;onClicked:app.closeMenu()}}
            }
        }
    }
}
