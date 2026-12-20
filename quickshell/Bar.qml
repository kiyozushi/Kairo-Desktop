import Quickshell
import QtQuick


PanelWindow {
    id: bar
    signal launcherRequested()
    signal settingsRequested()
    signal calendarRequested()

    required property var allWorkspaces

    readonly property var workspaces: allWorkspaces
        .filter(w => w.output === bar.screen.name)
        .sort((a, b) => a.idx - b.idx)    
    

    readonly property int iconSize: 28
    
    Brightness {
        id: brightnessControl
        outputName: bar.screen.name
    }
    
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    
    Notifications {
        id: notifications
    }

    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: 8
        left: 16
        right: 16
    }
    implicitHeight: 38
    color: "transparent"

    Island {
        id: logoIsland
        anchors.left: parent.left
        width: 40

        KairoMark {
            anchors.centerIn: parent
            width: 24
            height: 24
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor

            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    Theme.nextTheme()
                else
                    bar.launcherRequested()
            }
        }
    }


    Island {
        id: workspaceIsland
        anchors.left: logoIsland.right
        anchors.leftMargin: 6

        readonly property int count: bar.workspaces.length
        readonly property int activeIndex: bar.workspaces.findIndex(w => w.is_active)
        readonly property int inset: 9
        readonly property int smallWidth: 33
        readonly property int activeWidth: 58
        readonly property int step: smallWidth + 6
        readonly property int glideMs: 240

        visible: count > 0
        clip: true
        width: 2 * inset + activeWidth + Math.max(0, count - 1) * step

        // Keep the moving highlight alive across Niri's workspace updates.
        property real activePosition: Math.max(0, activeIndex)
        Behavior on activePosition {
            NumberAnimation {
                duration: workspaceIsland.glideMs
                easing.type: Easing.OutCubic
            }
        }

        Behavior on width {
            NumberAnimation {
                duration: workspaceIsland.glideMs
                easing.type: Easing.OutCubic
            }
        }

        Repeater {
            model: workspaceIsland.count

            Rectangle {
                required property int index
                readonly property real distance: index - workspaceIsland.activePosition
                // Slide neighbouring bars aside as the highlight passes.
                readonly property real offset: (workspaceIsland.activeWidth - width)
                    * Math.max(0, Math.min(1, distance))

                anchors.verticalCenter: parent.verticalCenter
                x: workspaceIsland.inset + index * workspaceIsland.step + offset
                width: workspaceIsland.smallWidth
                height: 26
                radius: 7
                color: Theme.accent
                opacity: 0.4 * Math.min(1, Math.abs(distance))
            }
        }

        Rectangle {
            id: workspaceHighlight
            anchors.verticalCenter: parent.verticalCenter
            x: workspaceIsland.inset + workspaceIsland.activePosition * workspaceIsland.step
            width: workspaceIsland.activeWidth
            height: 26
            radius: 7
            color: Theme.accent
            visible: workspaceIsland.activeIndex >= 0
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        height: parent.height
        spacing: 12

        Island {
            width: 80

            Text {
                anchors.centerIn: parent
                text: Qt.formatDateTime(clock.date, "HH:mm")
                color: Theme.accent
                font.pixelSize: 14
                font.bold: true
            }
            
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: bar.calendarRequested()
            }
        }

        Island {
            width: 340

            Row {
                anchors.centerIn: parent
                spacing: 24

                SliderControl {
                    enabled: Sound.audio !== null
                    clickable: true

                    onLabelClicked: Sound.toggleMute()
                    onMoved: newValue => Sound.setVolume(newValue)

                    glyph: Sound.muted ? "\uf026" : "\uf025"
                    value: Sound.muted ? 0 : Sound.volume

                    fillColor: Theme.accent
                    trackColor: Theme.line
                    glyphSize: iconSize
                }

                SliderControl {
                    enabled: brightnessControl.ready
                    visible: brightnessControl.ready
                    opacity: enabled ? 1.0 : 0.4

                    onMoved: newValue => brightnessControl.setLevel(newValue)

                    glyph: "\uf185"
                    value: brightnessControl.level

                    fillColor: Theme.accent
                    trackColor: Theme.line
                    glyphSize: iconSize
                }
            }
        }
    }

    Island {
        id: statusIsland
        anchors.right: bellIsland.left
        anchors.rightMargin: 6
        width: Math.max(130, statusIcons.implicitWidth + 24)

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: bar.settingsRequested()
        }

        StatusIndicators {
            id: statusIcons
            anchors.centerIn: parent
        }
    }

    Island {
        id: bellIsland
        anchors.right: parent.right
        width: 40

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: notifications.toggle()
        }

        Text {
            anchors.centerIn: parent
            text: "\uf0f3"
            color: Theme.accent
            opacity: notifications.dnd ? 0.4 : 1.0
            font.family: "JetBrainsMono Nerd Font Mono"
            font.pixelSize: iconSize
        }

        Rectangle {
            visible: notifications.count > 0 && !notifications.dnd
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 8
            anchors.rightMargin: 9
            width: 8
            height: 8
            radius: 4
            color: "#fb7185"
        }
    }
}
