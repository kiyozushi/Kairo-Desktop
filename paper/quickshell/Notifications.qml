import QtQuick
import Quickshell.Io

Item {
    id: root
    property int count: 0
    property bool dnd: false

    function toggle() {
        toggleProc.running = true
    }

    function clearAll() {
        clearProc.running = true
    }

    Process {
        command: ["swaync-client", "-s"]
        running: true

        stdout: SplitParser {
            onRead: line => {
                try {
                    const state = JSON.parse(line)
                    root.count = state.count
                    root.dnd = state.dnd
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: toggleProc
        command: ["swaync-client", "-t", "-sw"]
    }

    Process {
        id: clearProc
        command: ["swaync-client", "-C", "-sw"]
    }
}