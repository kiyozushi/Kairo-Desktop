import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io

PanelWindow {
    id: bar
    required property var allWorkspaces
    signal launcherRequested()
    signal settingsRequested()
    signal calendarRequested()
    readonly property var workspaces: allWorkspaces.filter(w => w.output === bar.screen.name).sort((a,b) => a.idx-b.idx)
    readonly property string styleName: "fins"
    readonly property string indicatorStyle: Theme.current.workspaceIcon ? "fins" : styleName
    readonly property string motif: Theme.current.workspaceIcon === "Fins" ? "" : (Theme.current.workspaceIcon || Theme.current.design || "")
    readonly property string customImage: (Theme.current.userIcons || []).find(item => item.id === Theme.current.workspaceIcon)?.image || ""
    readonly property var marks: Theme.workspaceMarks
    readonly property bool showStats: true
    readonly property bool showBattery: true
    readonly property bool showSlider: false
    readonly property int lift: 9
    readonly property int depth: 42
    readonly property string mono: "monospace"
    readonly property int current: workspaces.findIndex(w => w.is_active)
    anchors { top: true; left: true; right: true }
    margins { top: 14; left: 24; right: 24 }
    color: "transparent"
    implicitHeight: depth + lift
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Notifications { id: notifications }
    Brightness { id: light; outputName: bar.screen.name }
    property real lastTotal: 0
    property real lastIdle: 0
    property string ram: "–"
    property string cpu: "–"
    Process {
        id: stats
        command: ["awk", "/^cpu / { printf \"%.0f %.0f\\n\", $2+$3+$4+$5+$6+$7+$8+$9, $5+$6 } /^MemTotal:/ {m=$2} /^MemAvailable:/ {print int(100-100*$2/m)}", "/proc/stat", "/proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const a = text.trim().split(/\s+/).map(Number)
                if (a.length !== 3 || !a.every(Number.isFinite)) return
                if (bar.lastTotal && a[0] > bar.lastTotal)
                    bar.cpu = Math.round(100*(1-(a[1]-bar.lastIdle)/(a[0]-bar.lastTotal))) + "%"
                bar.lastTotal = a[0]
                bar.lastIdle = a[1]
                bar.ram = a[2] + "%"
            }
        }
    }
    Timer {
        running: bar.showStats
        repeat: true; triggeredOnStart: true; interval: 3000
        onTriggered: if (!stats.running) stats.running = true
    }
    Rectangle {
        x: bar.lift; y: bar.lift
        width: paper.width; height: paper.height
        color: Theme.shadow; radius: paper.radius
    }
    Rectangle {
        id: paper
        width: parent.width - bar.lift
        height: bar.depth
        color: Theme.surface; border.color: Theme.line; border.width: 2
        radius: 0
        Row {
            id: start
            anchors.left: parent.left; anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 18
            KairoMark {
                width: 19; height: 19
                anchors.verticalCenter: parent.verticalCenter
                MouseArea {
                    anchors.fill: parent; anchors.margins: -5
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => mouse.button === Qt.RightButton ? Theme.nextTheme() : bar.launcherRequested()
                }
            }
            Text {
                visible: bar.showStats && paper.width > 660
                anchors.verticalCenter: parent.verticalCenter
                text: bar.ram + " RAM   " + bar.cpu + " CPU"
                color: Theme.text; font.family: bar.mono; font.pixelSize: 13
            }
        }
        Item {
            id: band
            anchors.centerIn: parent
            width: Math.max(0, paper.width - 2 * (Math.max(start.width, endRow.width) + 24))
            height: parent.height
            clip: true
            readonly property int slots: Math.max(1, Math.floor(width/27))
            readonly property int first: Math.max(0, Math.min(bar.workspaces.length - slots, bar.current - Math.floor(slots/2)))
            Row {
                anchors.centerIn: parent
                Repeater {
                    model: Math.min(bar.workspaces.length, band.slots)
                    Item {
                        id: badge
                        required property int index
                        readonly property bool selected: index + band.first === bar.current
                        width: 27; height: 22
                        readonly property color pigment: selected ? Theme.accent : Theme.muted
                        opacity: selected ? 1 : 0.58
                        scale: selected ? 1.14 : 0.92
                        Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        Image {
                            id: customBadge
                            anchors.centerIn: parent
                            width: 19; height: 19
                            fillMode: Image.PreserveAspectFit
                            mipmap: true
                            source: bar.customImage
                            visible: status === Image.Ready
                        }
                        Shape {
                            visible: bar.indicatorStyle === "fins" && !!bar.marks[bar.motif]
                            anchors.centerIn: parent
                            width: 20; height: 20
                            ShapePath {
                                fillColor: badge.pigment; strokeColor: "transparent"
                                fillRule: ShapePath.OddEvenFill
                                PathSvg { path: bar.marks[bar.motif] || "M0 0" }
                            }
                        }
                        Shape {
                            visible: bar.indicatorStyle === "fins" && !bar.marks[bar.motif] && !customBadge.visible
                            x: 4; y: 2; width: 19; height: 18
                            ShapePath {
                                fillColor: badge.pigment; strokeColor: "transparent"
                                PathSvg { path: "M2 12 Q5 8 4 2 Q12 3 16 12 Q13 11 10 12 Q8 13 6 12 Q4 11 2 12Z" }
                            }
                            ShapePath {
                                strokeColor: badge.pigment; fillColor: "transparent"; strokeWidth: 1.4
                                PathSvg { path: "M1 15 Q3 13 6 15 T11 15 T17 15" }
                            }
                        }
                        Rectangle {
                            visible: bar.indicatorStyle === "dots" || bar.indicatorStyle === "bars"
                            anchors.centerIn: parent
                            width: bar.indicatorStyle === "dots" ? 9 : (badge.selected ? 20 : 12)
                            height: bar.indicatorStyle === "dots" ? 9 : 5
                            radius: 5; color: badge.pigment
                        }
                        Text {
                            visible: bar.indicatorStyle === "numbers"
                            anchors.centerIn: parent; color: badge.pigment; font.family: bar.mono
                            text: bar.workspaces[badge.index + band.first]?.idx ?? ""
                        }
                    }
                }
            }
        }
        Row {
            id: endRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right; anchors.rightMargin: 14
            spacing: 15
            SliderControl {
                anchors.verticalCenter: parent.verticalCenter
                visible: bar.showSlider && paper.width > 1000
                enabled: !!Sound.audio; clickable: true
                onLabelClicked: Sound.toggleMute()
                glyph: Sound.muted ? "\uf026" : "\uf028"; glyphSize: 19
                value: Sound.muted ? 0 : Sound.volume
                onMoved: newValue => Sound.setVolume(newValue)
            }
            Text {
                visible: !bar.showSlider || paper.width <= 1000
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.text; font.family: bar.mono; font.pixelSize: 13
                text: Sound.muted ? "MUTE" : Math.round(Sound.volume * 100) + "% ♪"
                MouseArea {
                    anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                    onClicked: Sound.toggleMute()
                    onWheel: event => Sound.setVolume(Sound.volume + Math.sign(event.angleDelta.y)*0.03)
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: light.ready && paper.width > 840
                color: Theme.text; font.family: bar.mono; font.pixelSize: 13
                text: Math.round(light.level*100) + "% ☼"
                MouseArea {
                    anchors.fill: parent; anchors.margins: -4
                    onWheel: event => light.setLevel(light.level + Math.sign(event.angleDelta.y)*0.03)
                }
            }
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: status.implicitWidth; height: 26
                StatusIndicators { id: status; anchors.centerIn: parent; batteryVisible: bar.showBattery && paper.width > 595 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bar.settingsRequested() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.text; font.family: bar.mono; font.pixelSize: 14
                text: Qt.formatDateTime(clock.date, "HH:mm")
                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: bar.calendarRequested() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: notifications.dnd ? "\uf1f6" : "\uf0f3"
                color: notifications.count ? Theme.accent : Theme.muted
                font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 19
                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: notifications.toggle() }
            }
        }
    }
}
