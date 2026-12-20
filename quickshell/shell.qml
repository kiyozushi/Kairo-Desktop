//@ pragma IconTheme Qogir-Dark
import Quickshell
import QtQuick
import Quickshell.Io

ShellRoot {
    id: root
    property var workspaces: []    
    Process {
        id: workspaceProcess
        command: ["niri", "msg", "--json", "workspaces"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                root.workspaces = JSON.parse(text)
            }
        }
    }

    Process {
        id: eventProcess
        command: ["niri", "msg", "--json", "event-stream"]
        running: true

        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("Workspace") !== -1)
                    workspaceProcess.running = true
            }
        }
    }

    Launcher { id: launcher }

    QuickSettings { id: settings }

    CalendarPanel { id: calendar }

    function toggleLauncher(output) {
        settings.visible = false
        launcher.toggleOn(output)
    }

    IpcHandler {
        target: "kairoLauncher"

        function toggle(): void {
            const focused = root.workspaces.find(w => w.is_focused)
            const screens = Quickshell.screens
            const output = screens.find(s => s.name === focused?.output)
            root.toggleLauncher(output || screens[0])
        }
    }

    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData
            screen: modelData
            onLauncherRequested: root.toggleLauncher(modelData)
            onSettingsRequested: {
                launcher.visible = false
                settings.toggleOn(modelData)
            }
            onCalendarRequested: {
                launcher.visible = false
                settings.visible = false
                calendar.toggleOn(modelData)
            }
            allWorkspaces: root.workspaces
        }
    }
}