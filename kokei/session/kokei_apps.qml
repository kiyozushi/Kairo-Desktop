import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: app
    readonly property int roll:Number(Quickshell.env("KOKEI_FRAME") || 1)-1
    readonly property string stock:Quickshell.env("KOKEI_STOCK") || "Signal"
    readonly property color accent:"#"+(Quickshell.env("KOKEI_ACCENT") || "ff4937")
    readonly property color ink:Quickshell.env("KOKEI_INK") || "#fff8eb"
    readonly property color surface:Quickshell.env("KOKEI_BASE") || "#101012"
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
            color:app.ink; font.family: dot.name; font.pixelSize:15
            textFormat:Text.PlainText; elide:Text.ElideRight; maximumLineCount:1
        }
        MouseArea {anchors.fill:parent; onClicked:Qt.quit()}
        Rectangle {
            id: card
            anchors.centerIn:parent
            width: Math.min(620,parent.width-36)
            height: 156+44*Math.max(1,Math.min(8,Math.floor((parent.height-208)/44)))
            color:app.surface; border.color:"#605b55"
            MouseArea { anchors.fill:parent }
            Rectangle {width:54;height:3;color:app.accent;x:1;y:1}
            Ink {x:22;y:17;text:"KŌKEI   /   APPLICATIONS"; font.letterSpacing:1.5; font.pixelSize:14}
            Ink {anchors.right:parent.right; anchors.rightMargin:22;y:17;color:app.accent;text:String(app.roll+1).padStart(2,"0")+"  "+app.stock.toUpperCase()}
            Ink {x:20;y:54;text:"›";color:app.accent;font.pixelSize:28}
            TextInput {
                id: query
                x:50;y:53;width:parent.width-76;height:36;clip:true;focus:true
                color:app.ink;selectionColor:app.accent;selectedTextColor:app.surface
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
                    Ink {visible:logo.status!==Image.Ready;anchors.centerIn:logo;text:row.modelData.name.charAt(0);color:row.picked?app.surface:app.accent}
                    Ink {x:50;anchors.verticalCenter:parent.verticalCenter;width:parent.width*0.64-52;text:row.modelData.name;font.pixelSize:18;color:row.picked?app.surface:app.ink}
                    Ink {anchors.right:parent.right;anchors.rightMargin:14;anchors.verticalCenter:parent.verticalCenter;width:parent.width*0.32;horizontalAlignment:Text.AlignRight;font.pixelSize:13;color:row.picked?app.surface:"#bab4ae";text:row.modelData.detail}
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
