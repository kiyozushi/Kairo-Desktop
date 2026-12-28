import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
ShellRoot {
    id:root
    readonly property bool demo:false
    readonly property string home:Quickshell.env("HOME")
    property var book:({index:0,custom:[]})
    readonly property int roll:book.index
    readonly property var custom:book.custom[roll-6] || null
    readonly property string stock:custom ? custom.name : ["Signal","Phosphor","Amber","Carbon","Blueprint","Thermal"][roll]
    readonly property color accent:custom ? custom.accent : ["#ff4937","#76edaf","#ffb345","#dedede","#78caff","#ffeccc"][roll]
    readonly property color ink:custom ? custom.ink : "#fff8eb"
    readonly property color paper:custom ? custom.base : "#101012"
    FileView {
        path:root.home+"/.config/kairo-kokei/rolls.json";preload:true;watchChanges:true
        onFileChanged:reload()
        onLoaded:{try{const b=JSON.parse(text());if(b.index>=0 && b.index<6+b.custom.length)root.book=b}catch(e){}}
    }
    FontLoader {id:dot;source:"file://"+root.home+"/.local/share/kairo-kokei-alpha1/DotMatrixMono-Regular.ttf"}
    property var entries:[]
    property bool paused:false
    property string issue:""
    property string note:""
    property string monitor:""
    property bool shown:false
    property bool ready:demo
    property bool confirm:false
    property bool onlyPins:false
    readonly property var filtered:{
        const q=search.text.trim().toLowerCase()
        return entries.filter(x=>(!onlyPins || x.pinned) && (x.title+" "+x.kind+" "+x.detail).toLowerCase().includes(q))
    }
    function hide(){shown=false;if(demo)Qt.quit()}
    function showMenu(n){monitor=n;confirm=false;onlyPins=false;search.clear();list.currentIndex=0;list.positionViewAtBeginning();shown=true;Qt.callLater(()=>search.forceActiveFocus())}
    function action(op,id){
        if(op==="clear" && !confirm){confirm=true;expiry.restart();return}
        confirm=false
        if(demo){
            if(op==="copy"){note="PREVIEW ONLY";expiry.restart();return}
            if(op==="pause")paused=!paused
            if(op==="clear")entries=entries.filter(x=>x.pinned)
            if(op==="pin")entries=entries.map(x=>x.uid===id ? Object.assign({},x,{pinned:!x.pinned}) : x)
            if(op==="remove")entries=entries.filter(x=>x.uid!==id)
            return
        }
        if(worker.running)worker.write(JSON.stringify([op,id||""])+"\n")
    }
    Timer {id:expiry;interval:2800;onTriggered:{root.note="";root.confirm=false}}
    Process {
        id:worker;command:["python3","-u",root.home+"/.local/share/kairo-kokei-archive/store.py"]
        stdinEnabled:true;running:!root.demo
        stdout:SplitParser {
            onRead:line=>{
                const x=JSON.parse(line)
                const old=list.currentIndex
                const key=old>0 && root.filtered[old] ? root.filtered[old].uid : ""
                root.entries=x.rows;root.paused=x.paused;root.issue=x.issue;root.ready=true
                list.currentIndex=Math.max(0,key ? root.filtered.findIndex(z=>z.uid===key) : 0)
                if(x.message){root.note=x.message;expiry.restart()}
                if(x.copied)root.hide()
            }
        }
        onExited:{root.ready=false;root.issue="WATCHER STOPPED"}
    }
    Process {
        id:locate;command:["niri","msg","-j","focused-output"]
        stdout:StdioCollector {onStreamFinished:{let name="";try{name=JSON.parse(text).name}catch(e){};root.showMenu(name)}}
    }
    IpcHandler {
        target:"archive"
        function ping(): string {return root.ready && !root.issue ? "ready" : "waiting"}
        function toggle(): void {if(root.shown)root.hide();else if(!locate.running)locate.running=true}
    }
    component Ink:Text {
        color:root.ink;font.family:dot.name;font.pixelSize:15;textFormat:Text.PlainText
        elide:Text.ElideRight;maximumLineCount:1;verticalAlignment:Text.AlignVCenter
    }
    component Key:Rectangle {
        id:k
        property string label:""
        property bool lit:false
        signal hit()
        height:28;width:caption.implicitWidth+20
        color:hover.containsMouse || lit ? root.accent : "transparent"
        border.color:lit ? root.accent : Qt.alpha(root.ink,.3)
        Ink {id:caption;anchors.centerIn:parent;font.pixelSize:13;text:k.label;color:hover.containsMouse || k.lit ? root.paper : root.ink}
        MouseArea {id:hover;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:k.hit()}
    }
    PanelWindow {
        id:win
        visible:root.shown
        screen:Quickshell.screens.find(s=>s.name===root.monitor) || Quickshell.screens[0]
        anchors {top:true;bottom:true;left:true;right:true}
        exclusionMode:ExclusionMode.Ignore
        WlrLayershell.layer:WlrLayer.Overlay
        WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive
        color:"#74000000"
        MouseArea {anchors.fill:parent;onClicked:root.hide()}
        Rectangle {
            id:card
            anchors.centerIn:parent
            width:Math.min(740,parent.width-36)
            height:Math.min(652,parent.height-46)
            color:root.paper;border.color:Qt.alpha(root.ink,.42)
            MouseArea {anchors.fill:parent}
            Rectangle {x:1;y:1;width:68;height:3;color:root.accent}
            Ink {x:21;y:18;text:"///   KŌKEI   /   ARCHIVE";font.letterSpacing:1}
            Ink {anchors.right:parent.right;anchors.rightMargin:22;y:18;color:root.accent;text:(root.demo ? "PREVIEW    /    " : "")+String(root.roll+1).padStart(2,"0")+"  "+root.stock.toUpperCase()}
            Ink {x:21;y:59;text:"›";font.pixelSize:26;color:root.accent}
            TextInput {
                id:search;x:46;y:53;width:parent.width-390;height:39;clip:true;focus:true
                color:root.ink;font.family:dot.name;font.pixelSize:20;verticalAlignment:TextInput.AlignVCenter
                selectionColor:root.accent;selectedTextColor:root.paper
                Ink {visible:!search.text&&!search.preeditText;text:"Search clipboard";anchors.verticalCenter:parent.verticalCenter;font.pixelSize:20;opacity:.48}
                onTextChanged:{list.currentIndex=0;list.positionViewAtBeginning();root.confirm=false}
                Keys.onPressed:e=>{
                    const item=root.filtered[list.currentIndex]
                    if(e.key===Qt.Key_Escape){if(root.confirm)root.confirm=false;else root.hide()}
                    else if(e.key===Qt.Key_Up || e.key===Qt.Key_Down){if(list.count)list.currentIndex=(list.currentIndex+(e.key===Qt.Key_Up?-1:1)+list.count)%list.count}
                    else if(e.key===Qt.Key_Return || e.key===Qt.Key_Enter){if(item&&!e.isAutoRepeat)root.action("copy",item.uid)}
                    else if((e.modifiers & Qt.ControlModifier) && e.key===Qt.Key_P){if(item&&!e.isAutoRepeat)root.action("pin",item.uid)}
                    else if(e.key===Qt.Key_Delete && !text){if(item&&!e.isAutoRepeat)root.action("remove",item.uid)}
                    else return
                    e.accepted=true
                }
            }
            Row {
                anchors.right:parent.right;anchors.rightMargin:20;y:58;spacing:8
                Key {label:"PINS";lit:root.onlyPins;onHit:{root.onlyPins=!root.onlyPins;list.currentIndex=0}}
                Key {label:root.paused?"RESUME":"PAUSE";lit:root.paused;onHit:root.action("pause","")}
                Key {label:root.confirm?"CONFIRM CLEAR":"CLEAR UNPINNED";lit:root.confirm;onHit:root.action("clear","")}
            }
            Rectangle {x:20;y:102;width:parent.width-40;height:1;color:Qt.alpha(root.ink,.25)}
            ListView {
                id:list;x:13;y:113;width:parent.width-26;height:parent.height-174;clip:true
                model:root.filtered;currentIndex:0;spacing:3;boundsBehavior:Flickable.StopAtBounds
                highlightMoveDuration:75
                delegate:Rectangle {
                    id:row
                    required property var modelData
                    required property int index
                    readonly property bool chosen:ListView.isCurrentItem
                    readonly property color fg:chosen?root.paper:root.ink
                    width:list.width;height:65;color:chosen ? root.accent : Qt.alpha(root.ink,.035)
                    MouseArea {
                        anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                        onPositionChanged:if(containsMouse)list.currentIndex=row.index
                        onClicked:root.action("copy",row.modelData.uid)
                    }
                    Ink {x:12;height:parent.height;text:String(row.index+1).padStart(2,"0");color:row.fg;opacity:.68;font.pixelSize:13}
                    Rectangle {
                        x:42;y:8;width:77;height:49;color:root.paper;border.color:Qt.alpha(root.ink,.26)
                        Repeater {model:7;Rectangle {required property int index;x:5+index*10;y:3;width:5;height:3;color:Qt.alpha(root.ink,.55)}}
                        Repeater {model:7;Rectangle {required property int index;x:5+index*10;y:43;width:5;height:3;color:Qt.alpha(root.ink,.55)}}
                        Rectangle {x:4;y:8;width:69;height:33;color:row.modelData.swatch||"transparent";clip:true
                            Image {anchors.fill:parent;source:row.modelData.icon||"";fillMode:Image.PreserveAspectCrop;sourceSize.width:160}
                            Ink {visible:!row.modelData.icon&&!row.modelData.swatch;anchors.centerIn:parent;color:root.accent;text:row.modelData.kind==="LINK"?"://":"Aa";font.pixelSize:19}
                        }
                    }
                    Ink {x:136;y:11;width:parent.width-276;text:row.modelData.title;color:row.fg;font.pixelSize:17}
                    Ink {x:136;y:37;width:parent.width-276;text:row.modelData.kind+"   /   "+row.modelData.detail;color:row.chosen?root.paper:root.accent;font.pixelSize:13}
                    Row {anchors.right:parent.right;anchors.rightMargin:12;y:18;spacing:6
                        Key {color:root.paper;label:row.modelData.pinned?"UNPIN":"PIN";onHit:root.action("pin",row.modelData.uid)}
                        Key {color:root.paper;label:"×";onHit:root.action("remove",row.modelData.uid)}
                    }
                }
            }
            Ink {visible:!list.count;anchors.centerIn:list;text:search.text?"NO MATCHES":root.onlyPins?"NO PINNED CLIPS":"COPY TEXT OR AN IMAGE TO BEGIN";opacity:.65}
            Ink {x:21;y:parent.height-39;font.pixelSize:13;opacity:.78;text:"↑ ↓  SELECT    ENTER  COPY    CTRL+P  PIN    ESC  CLOSE"}
            Ink {anchors.right:parent.right;anchors.rightMargin:22;y:parent.height-39;font.pixelSize:13;color:root.accent;text:root.issue||root.note||(root.paused?"PAUSED":list.count+" CLIPS")}
        }
    }
}
