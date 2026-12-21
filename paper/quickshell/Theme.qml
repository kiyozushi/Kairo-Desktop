pragma Singleton
import Quickshell
import QtQuick
import Quickshell.Io

Singleton {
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
