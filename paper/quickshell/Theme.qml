pragma Singleton
import Quickshell
import QtQuick
import Quickshell.Io

Singleton {
    readonly property var workspaceMarks: ({
        Celestial: "M0 10Q10 -4 20 10Q10 24 0 10Z M10 4Q11 9 16 10Q11 11 10 16Q9 11 4 10Q9 9 10 4Z",
        Midnight: "M13 1 A8.6 8.6 0 1 0 19 14 A8.4 8.4 0 0 1 13 1Z",
        Eclipse: "M10 1 A9 9 0 1 0 10 19 A9 9 0 1 0 10 1 Z M10 3 A7 7 0 1 1 10 17 A7 7 0 1 1 10 3 Z M11 4 A6 6 0 1 0 11 16 A6 6 0 1 0 11 4Z",
        Frost: "M10 0L17 9L10 20L3 9Z M10 3L6 9L10 16Z",
        Aurora: "M10 0Q11 9 20 10Q11 11 10 20Q9 11 0 10Q9 9 10 0Z M16 0L17 3L20 4L17 5L16 8L15 5L12 4L15 3Z",
        Sakura: "M10 8C-1 -2 21 -2 10 8 M12 9C18 -4 26 16 12 9 M11 12C25 14 7 27 11 12 M9 12C13 27 -5 14 9 12 M8 9C-6 16 2 -4 8 9 M10 8.6A1.4 1.4 0 1 1 10 11.4A1.4 1.4 0 1 1 10 8.6Z",
        Sunset: "M2 12A8 8 0 0 1 18 12Z M0 13H20V15H0Z M4 16H16V18H4Z"
    })
    readonly property string rootPath: Quickshell.env("HOME") + "/.local/share/kairo-paper/Kairo-Dotfiles"
    property var current: ({name: "Automatic", accent: "#a78bfa", accent2: "#67e8f9",
        surface: "#14141f", line: "#343349", card: "#1c1c2b", text: "#f4f4f5",
        shadow: "#080810", muted: "#b6b4ca", choices: [], image: false})
    readonly property var themes: [{name: "Automatic", accent: current.accent}].concat(current.choices, [{name: "Custom", accent: current.accent2}])
    readonly property string name: current.name
    readonly property int currentIndex: themes.findIndex(item => item.name === name)
    readonly property color accent: current.accent
    readonly property color accent2: current.accent2
    readonly property color surface: current.surface
    readonly property color background: surface
    readonly property color line: current.line
    readonly property color text: current.text
    readonly property color shadow: current.shadow
    readonly property color muted: current.muted
    readonly property color card: current.card

    Process {
        id: worker
        onExited: (code, status) => {
            if (code !== 0) Theme.pendingClicks = 0
            Qt.callLater(Theme.advanceIfReady)
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim()) return
                Theme.current = JSON.parse(text)
                const script = Quickshell.env("KAIRO_NOTIFY_SCRIPT")
                if (script && !notify.running)
                    notify.exec(["python3",script,Theme.current.accent,Theme.current.accent2,Theme.current.surface,Theme.current.line])
            }
        }
    }
    Process { id: notify }
    function run(action) {
        if (!worker.running) worker.exec(["python3",rootPath + "/scripts/paper-theme.py",action])
    }
    function selectTheme(index) { if (themes[index]) run(themes[index].name) }
    readonly property bool framingBusy: worker.running
    property int pendingClicks: 0
    function advanceIfReady() {
        if (worker.running || pendingClicks === 0) return
        pendingClicks--
        run("next")
    }
    function nextTheme() {
        pendingClicks++
        advanceIfReady()
    }
    Component.onCompleted: run("restore")
}
