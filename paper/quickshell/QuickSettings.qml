import QtQuick
import QtQuick.Shapes
import QtQuick.Controls.Basic as PaperControls
import Quickshell.Io
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

PanelWindow {
    id: panel
    visible: false
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    margins.top: 46

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var sourceNode: Pipewire.defaultAudioSource
    readonly property var mic: sourceNode && sourceNode.ready ? sourceNode.audio : null
    PwObjectTracker { objects: panel.sourceNode ? [panel.sourceNode] : [] }

    function toggleOn(output) {
        if (!output) return
        const close = visible && screen === output
        visible = false
        if (close) return
        choosing = false
        screen = output
        visible = true
        card.forceActiveFocus()
        focusProbe.running = true
    }

    function cyclePower() {
        const profile = PowerProfiles.profile
        if (profile === PowerProfile.PowerSaver)
            PowerProfiles.profile = PowerProfile.Balanced
        else if (profile === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile)
            PowerProfiles.profile = PowerProfile.Performance
        else
            PowerProfiles.profile = PowerProfile.PowerSaver
    }

    property bool choosing: false
    property string feedback: ""
    property string focusBackend: ""
    property bool quiet: false
    readonly property color highlight: Theme.accent

    function hint(message) {
        feedback = message
        clearFeedback.restart()
    }
    Timer { id: clearFeedback; interval: 2600; onTriggered: panel.feedback = "" }

    // Only control the colour-temperature process started by Kairo.
    Process {
        id: night
        command: ["gammastep", "-m", "wayland", "-l", "0:0", "-t", "4000:4000", "-r"]
        onExited: (code, status) => {
            if (code !== 0 && code !== 15) panel.hint("Night light unavailable")
        }
    }

    // The notification centre and Quick Settings share the same device state.
    IpcHandler {
        target: "kairoControls"

        function state(action: string): bool {
            switch (action) {
            case "wifi": return Networking.wifiEnabled
            case "bluetooth": return !!panel.adapter && panel.adapter.enabled
            case "night": return night.running
            case "sound": return Sound.muted
            case "mic": return !!panel.mic && panel.mic.muted
            default: return false
            }
        }

        function activate(action: string): void {
            switch (action) {
            case "wifi":
                if (Networking.wifiHardwareEnabled) Networking.wifiEnabled = !Networking.wifiEnabled
                break
            case "bluetooth":
                if (panel.adapter) panel.adapter.enabled = !panel.adapter.enabled
                break
            case "night": night.running = !night.running; break
            case "sound": Sound.toggleMute(); break
            case "mic":
                if (panel.mic) panel.mic.muted = !panel.mic.muted
                break
            case "theme": Theme.nextTheme(); break
            }
        }
    }

    Process {
        id: focusProbe
        command: ["timeout", "2", "swaync-client", "-D", "-sw"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = text.trim()
                panel.focusBackend = ["true", "false"].includes(value) ? "swaync" : ""
                if (panel.focusBackend) panel.quiet = value === "true"
            }
        }
    }
    Process {
        id: focusToggle
        command: ["timeout", "2", "swaync-client", "-d", "-sw"]
        onExited: (code, status) => {
            if (code !== 0) panel.hint("Focus unavailable")
            else focusProbe.running = true
        }
    }

    MouseArea { anchors.fill: parent; onClicked: panel.visible = false }

    Rectangle {
        id: card
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: 8
        width: panel.choosing ? 270 : Math.round(Math.max(236, Math.min(254, parent.width * 0.16)))
        height: panel.choosing ? Math.min(parent.height - 28, 626) : 153
        radius: 16
        color: Theme.surface
        border.color: Theme.line
        focus: true
        Keys.onEscapePressed: {
            if (panel.choosing) panel.choosing = false
            else panel.visible = false
        }
        MouseArea { anchors.fill: parent }

        Grid {
            id: grid
            visible: !panel.choosing
            x: 11; y: 11
            width: parent.width - 22
            columns: 2
            spacing: 5
            QuickTile {
                label: "Wi-Fi"
                pathData: "M2 8 Q12 -1 22 8 M5 12 Q12 5 19 12 M8 16 Q12 12 16 16 M12 20h.01"
                enabled: Networking.wifiHardwareEnabled
                active: Networking.wifiEnabled
                onTriggered: Networking.wifiEnabled = !Networking.wifiEnabled
            }
            QuickTile {
                label: "Bluetooth"
                pathData: "M5 6 L18 17 L12 22 V2 L18 7 L5 18"
                enabled: !!panel.adapter
                active: !!panel.adapter && panel.adapter.enabled
                onTriggered: if (panel.adapter) panel.adapter.enabled = !panel.adapter.enabled
            }
            QuickTile {
                label: "Focus"
                pathData: "M20 14 A9 9 0 0 1 10 3 A9 9 0 1 0 20 14 Z"
                active: panel.quiet
                onTriggered: {
                    if (!panel.focusBackend) panel.hint("No supported notification service")
                    else if (!focusToggle.running) focusToggle.running = true
                }
            }
            QuickTile {
                label: PowerProfiles.profile === PowerProfile.PowerSaver ? "Power saver"
                    : PowerProfiles.profile === PowerProfile.Performance ? "Performance" : "Balanced"
                pathData: "M3 21 L14 10 M6 18 C0 4 13 8 21 3 Q23 23 6 18 Z"
                active: true
                onTriggered: panel.cyclePower()
            }
            QuickTile {
                label: "Mute mic"
                pathData: "M3 3 L21 21 M9 5 A3 3 0 0 1 15 5 V11 M9 10 V12 Q9 15 13 15 M5 11 A7 7 0 0 0 17 16 M19 11 V12 M12 18 V22 M8 22 H16"
                enabled: !!panel.mic
                active: !!panel.mic && panel.mic.muted
                onTriggered: if (panel.mic) panel.mic.muted = !panel.mic.muted
            }
            QuickTile {
                label: "Night light"
                pathData: "M2 17 H22 M4 21 H20 M7 17 A5 5 0 0 1 17 17 M12 2 V9 M9 6 L12 9 L15 6 M3 9 L5 11 M21 9 L19 11"
                active: night.running
                onTriggered: night.running = !night.running
            }
        }

        Rectangle {
            visible: !panel.choosing
            x: 11; y: 125; height: 1; width: parent.width - 22
            color: Theme.line
        }
        QuickAction {
            id: footer
            visible: !panel.choosing
            x: 11; y: 126; height: 24; width: parent.width - 22
            label: "Choose a desktop theme"
            base: "transparent"
            onTriggered: { panel.choosing = true; card.forceActiveFocus() }
            Rectangle { x: 4; y: 6; width: 12; height: 12; radius: 6; color: Theme.accent }
            QuickCaption { x: 25; text: Theme.name }
            QuickCaption { anchors.right: parent.right; anchors.rightMargin: 4; text: "Themes  ›"; color: panel.highlight }
        }

        Item {
            visible: panel.choosing
            anchors.fill: parent
            QuickAction {
                id: back
                x: 10; y: 8; width: 84; height: 26
                label: "Back to quick settings"
                base: "transparent"
                onTriggered: { panel.choosing = false; card.forceActiveFocus() }
                QuickCaption { x: 4; text: "←   Themes"; font.bold: true; font.pixelSize: 14 }
            }
            QuickCaption {
                anchors.verticalCenter: back.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: 14
                text: Theme.name
                color: Theme.muted
            }
            Flickable {
                id: scroller
                x: 0; y: 40; width: parent.width; height: parent.height - 50
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: savedGrid.y + 20 + savedGrid.implicitHeight
                onVisibleChanged: if (visible) contentY = 0
            Grid {
                x: 13; y: 2; columns: 2; spacing: 8
                Repeater {
                    model: Theme.themes
                    QuickAction {
                        id: option
                        required property var modelData
                        required property int index
                        label: modelData.name
                        width: 118; height: 32
                        active: index === Theme.currentIndex
                        border.color: active || activeFocus ? Theme.accent : "transparent"
                        onTriggered: Theme.selectTheme(index)
                        Rectangle { x: 10; y: 10; width: 12; height: 12; radius: 6; color: option.modelData.accent }
                        QuickCaption { x: 30; text: option.label }
                    }
                }
                QuickAction {
                    label: "Edit custom colours"
                    width: 118; height: 32
                    onTriggered: { panel.visible = false; Theme.run("edit") }
                    QuickCaption { anchors.horizontalCenter: parent.horizontalCenter; text: "Edit colours…" }
                }
            }
            Text {
                x: 14; y: 207; text: "Paper themes"
                color: Theme.text; font.bold: true; font.pixelSize: 13
            }
            Grid {
                x: 13; y: 231; columns: 3; spacing: 5
                Repeater {
                    model: ["Midnight","Sakura","Aurora","Eclipse","Frost","Sunset"]
                    QuickAction {
                        id: thumb
                        required property string modelData
                        width: 78; height: 78
                        label: modelData + " wallpaper"
                        active: Theme.current.design === modelData
                        border.color: active || activeFocus ? Theme.accent : "transparent"
                        onTriggered: Theme.run("paper:" + modelData)
                        Image {
                            x: 3; y: 4; width: 72; height: 41
                            source: panel.choosing ? "file://" + Theme.rootPath + "/wallpapers/" + thumb.modelData + ".png" : ""
                            sourceSize: Qt.size(216,122)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 52; text: thumb.modelData; color: Theme.text; font.pixelSize: 11
                        }
                    }
                }
            }
            Text {
                x: 14; y: 403; text: "Custom themes"
                color: Theme.text; font.bold: true; font.pixelSize: 13
            }
            Row {
                x: 13; y: 428; spacing: 8
                QuickAction {
                    width: 118; height: 32; label: "Import PNG"
                    onTriggered: { panel.visible = false; Theme.run("pick") }
                    QuickCaption { anchors.horizontalCenter: parent.horizontalCenter; text: "+ Import PNG" }
                }
                QuickAction {
                    width: 118; height: 32; label: "Save theme"
                    enabled: !!Theme.current.image
                    onTriggered: { panel.visible = false; Theme.run("save") }
                    QuickCaption { anchors.horizontalCenter: parent.horizontalCenter; text: "Save current…" }
                }
            }

            Row {
                id: framingRow
                enabled: !Theme.framingBusy
                x: 13; y: 468; spacing: 5
                visible: (Theme.current.selection || "").indexOf("saved:") === 0
                Repeater {
                    model: ["Position", "Reset", "Replace PNG"]
                    QuickAction {
                        required property int index
                        required property string modelData
                        width: [72, 55, 107][index]; height: 32
                        label: modelData
                        onTriggered: {
                            panel.visible = false
                            Theme.run(["position-x", "reset-x", "replace-png"][index])
                        }
                        QuickCaption { anchors.horizontalCenter: parent.horizontalCenter; text: parent.label }
                    }
                }
            }
            Item {
                id: zoomBox
                x: 13; y: 505; width: 244; height: 56
                visible: framingRow.visible
                readonly property int savedPercent: Theme.current.frameZoom || 100
                readonly property string token: Theme.current.selection || ""
                Text {
                    text: "Zoom"
                    color: Theme.text; font.bold: true; font.pixelSize: 13
                }
                Text {
                    anchors.right: parent.right
                    text: Theme.framingBusy ? "Applying…" : Math.round(zoomControl.value) + "%"
                    color: Theme.accent; font.bold: true; font.pixelSize: 13
                }
                PaperControls.Slider {
                    id: zoomControl
                    y: 18; width: parent.width; height: 34
                    from: 75; to: 150; stepSize: 1
                    leftPadding: 0; rightPadding: 0
                    enabled: zoomBox.visible && !Theme.framingBusy
                    Accessible.name: "Wallpaper zoom"
                    property string startToken: ""
                    property bool movedByUser: false
                    function syncValue() {
                        if (!pressed) value = zoomBox.savedPercent
                    }
                    Component.onCompleted: syncValue()
                    Connections {
                        target: Theme
                        function onCurrentChanged() { Qt.callLater(zoomControl.syncValue) }
                        function onFramingBusyChanged() {
                            if (!Theme.framingBusy) Qt.callLater(zoomControl.syncValue)
                        }
                    }
                    onPressedChanged: {
                        if (pressed) {
                            startToken = zoomBox.token
                            movedByUser = false
                        } else if (enabled && movedByUser && startToken === zoomBox.token && Math.round(value) !== zoomBox.savedPercent) {
                            Theme.run("zoom:" + startToken.slice(6) + ":" + Math.round(value))
                        } else syncValue()
                    }
                    onMoved: movedByUser = true
                    background: Rectangle {
                        x: zoomControl.leftPadding
                        y: (zoomControl.height-height)/2
                        width: zoomControl.availableWidth; height: 4
                        color: Theme.line
                        Rectangle {
                            width: zoomControl.visualPosition * parent.width
                            height: parent.height; color: Theme.accent
                        }
                        Rectangle {
                            x: (parent.width-14)/3 + 6; y: -3
                            width: 2; height: 10; color: Theme.text
                        }
                    }
                    handle: Rectangle {
                        x: zoomControl.visualPosition*(zoomControl.availableWidth-width)
                        y: (zoomControl.height-height)/2
                        width: 14; height: 18; color: Theme.accent
                        border.color: Theme.text
                    }
                }
            }
            Column {
                id: workspacePicker
                x: 13; y: 566; width: 244; spacing: 6
                visible: framingRow.visible
                enabled: !Theme.framingBusy
                Item {
                    width: 244; height: 30
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Workspace icon"
                        color: Theme.text; font.bold: true; font.pixelSize: 13
                    }
                    QuickAction {
                        anchors.right: parent.right
                        width: 102; height: 30
                        label: "+ Add icon"
                        onTriggered: {
                            const token = zoomBox.token
                            if (!enabled || !token.startsWith("saved:")) return
                            panel.visible = false
                            Theme.run("icon:" + token.slice(6) + ":Import")
                        }
                        QuickCaption { anchors.horizontalCenter: parent.horizontalCenter; text: "+ Add icon" }
                    }
                }
                Grid {
                    columns: 3; spacing: 5
                    Repeater {
                        model: ["Auto", "Fins", "Celestial", "Midnight", "Sakura", "Aurora", "Eclipse", "Frost", "Sunset"]
                        QuickAction {
                            id: iconTile
                            required property string modelData
                            required property int index
                            width: 78; height: 45
                            label: ["Auto", "Fins", "Celestial", "Crescent", "Blossom", "Sparkles", "Eclipse", "Crystal", "Sunset"][index]
                            active: (Theme.current.workspaceIcon || "Auto") === modelData
                            Accessible.checkable: true
                            Accessible.checked: active
                            border.color: active || activeFocus ? Theme.accent : "transparent"
                            onTriggered: {
                                if (enabled && !active && zoomBox.token.startsWith("saved:"))
                                    Theme.run("icon:" + zoomBox.token.slice(6) + ":" + modelData)
                            }
                            Text {
                                visible: iconTile.index === 0
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 3; text: "A"; font.pixelSize: 17; font.bold: true; color: Theme.accent
                            }
                            Shape {
                                visible: iconTile.index > 0
                                x: 29; y: 4; width: 20; height: 20
                                ShapePath {
                                    fillColor: Theme.accent; strokeColor: "transparent"
                                    fillRule: ShapePath.OddEvenFill
                                    PathSvg {
                                        path: Theme.workspaceMarks[iconTile.modelData] || "M2 12 Q5 8 4 2 Q12 3 16 12 Q13 11 10 12 Q8 13 6 12 Q4 11 2 12Z M1 15 Q3 13 6 15 T11 15 T17 15 V17 Q14 15 11 17 T6 17 T1 17Z"
                                    }
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 26; text: iconTile.label; color: Theme.text
                                font.pixelSize: 11; font.bold: iconTile.active
                            }
                        }
                    }
                }
                Grid {
                    visible: (Theme.current.userIcons || []).length > 0
                    columns: 3; spacing: 5
                    Repeater {
                        model: Theme.current.userIcons || []
                        QuickAction {
                            id: userIcon
                            required property var modelData
                            width: 78; height: 45
                            label: modelData.title
                            active: Theme.current.workspaceIcon === modelData.id
                            Accessible.checkable: true
                            Accessible.checked: active
                            border.color: active || activeFocus ? Theme.accent : "transparent"
                            onTriggered: {
                                if (enabled && !active && zoomBox.token.startsWith("saved:"))
                                    Theme.run("icon:" + zoomBox.token.slice(6) + ":" + modelData.id)
                            }
                            Image {
                                x: 29; y: 4; width: 20; height: 20
                                source: userIcon.modelData.image
                                fillMode: Image.PreserveAspectFit
                                mipmap: true
                            }
                            Text {
                                x: 3; y: 26; width: 72; text: userIcon.label
                                textFormat: Text.PlainText; elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                                color: Theme.text; font.pixelSize: 11
                            }
                        }
                    }
                }
            }
            Grid {
                id: savedGrid
                x: 13; y: framingRow.visible ? workspacePicker.y + workspacePicker.implicitHeight + 10 : 470; columns: 3; spacing: 5
                Repeater {
                    model: Theme.current.saved || []
                    QuickAction {
                        id: savedTile
                        required property var modelData
                        width: 78; height: 86
                        label: modelData.title
                        onTriggered: Theme.run("saved:" + modelData.id)
                        Image {
                            x: 3; y: 4; width: 72; height: 56
                            cache: false
                            source: panel.choosing ? savedTile.modelData.image : ""
                            sourceSize: Qt.size(216,168)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                        Text {
                            x: 3; width: 72; y: 64; elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            text: savedTile.label; textFormat: Text.PlainText
                            color: Theme.text; font.pixelSize: 11
                        }
                    }
                }
            }
            }
        }
    }

    Rectangle {
        visible: panel.feedback !== ""
        anchors.top: card.bottom; anchors.topMargin: 5; anchors.right: card.right
        width: note.implicitWidth + 24; height: 30; radius: 10
        color: Theme.surface; border.color: Theme.line
        Text { id: note; anchors.centerIn: parent; text: panel.feedback; font.pixelSize: 12; color: Theme.text }
    }
}
