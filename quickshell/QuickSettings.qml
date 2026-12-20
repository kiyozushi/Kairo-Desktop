import QtQuick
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
    readonly property color highlight: Qt.tint(Theme.accent, "#40ffffff")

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
        height: panel.choosing ? 339 : 153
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
            Image {
                x: 3; width: 15; height: 15
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + Theme.wallpaper
                sourceClipRect: Qt.rect(820, 389, 280, 280)
                sourceSize: Qt.size(1920, 1080)
                asynchronous: true
            }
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
            Grid {
                x: 13; y: 42; columns: 2; columnSpacing: 8; rowSpacing: 9
                Repeater {
                    model: Theme.themes
                    QuickAction {
                        id: option
                        required property var modelData
                        required property int index
                        label: modelData.name
                        width: 118; height: 88
                        active: index === Theme.currentIndex
                        border.width: 2
                        border.color: active || activeFocus ? panel.highlight : "transparent"
                        onTriggered: Theme.selectTheme(index)
                        Image {
                            x: 4; y: 4; width: 110; height: 62
                            source: panel.choosing ? "file://" + Quickshell.env("HOME")
                                + "/Pictures/Wallpapers/Kairo-" + option.label + "-1920x1080.png" : ""
                            sourceSize: Qt.size(220, 124)
                            asynchronous: true
                        }
                        Text {
                            x: 7; y: 67; text: option.label
                            font.family: "Cantarell"; font.pixelSize: 12; color: Theme.text
                        }
                        Rectangle {
                            x: 92; y: 72; width: 19; height: 9; radius: 4
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.49; color: option.modelData.accent }
                                GradientStop { position: 0.51; color: option.modelData.accent2 }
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
