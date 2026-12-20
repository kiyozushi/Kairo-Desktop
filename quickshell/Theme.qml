pragma Singleton

import Quickshell
import QtQuick
import Quickshell.Io
import QtCore as Core

Singleton {
    property int currentIndex: 0

    Core.Settings {
        id: preferences

        location: Core.StandardPaths.writableLocation(
            Core.StandardPaths.GenericConfigLocation
        ) + "/kairo-desktop/theme.ini"
    }

    readonly property var themes: [
        {
            name: "Midnight",
            accent: "#a78bfa",
            accent2: "#67e8f9",
            surface: "#14141f",
            line: "#343349"
        },
        {
            name: "Sakura",
            accent: "#fd99b0",
            accent2: "#fde7cf",
            surface: "#23151e",
            line: "#49303e"
        },
        {
            name: "Aurora",
            accent: "#02f896",
            accent2: "#85fcf6",
            surface: "#0e201c",
            line: "#25463b"
        },
        {
            name: "Eclipse",
            accent: "#fb0025",
            accent2: "#cccfd7",
            surface: "#201216",
            line: "#49252e"
        },
        {
            name: "Frost",
            accent: "#80d1fe",
            accent2: "#ebf4fe",
            surface: "#101c2e",
            line: "#29445e"
        },
        {
            name: "Sunset",
            accent: "#fd7b00",
            accent2: "#f92778",
            surface: "#241423",
            line: "#503041"
        }
    ]

    readonly property var current: themes[currentIndex]

    readonly property string name: current.name
    
    readonly property string wallpaper: Quickshell.env("HOME")
        + "/Pictures/Wallpapers/Kairo-"
        + name
        + "-1920x1080.png"
    
    readonly property color accent: current.accent
    readonly property color accent2: current.accent2
    readonly property color surface: current.surface
    readonly property color line: current.line

    readonly property color background: "#0d0d14"
    readonly property color card: "#1c1c2b"
    readonly property color text: "#f4f4f5"
    readonly property color muted: "#b6b4ca"

    Process {
        id: notifyRefresh
        command: ["python3", Quickshell.env("KAIRO_NOTIFY_SCRIPT") || "",
                  Theme.current.accent, Theme.current.accent2,
                  Theme.current.surface, Theme.current.line]
    }

    function refreshNotifications() {
        if (Quickshell.env("KAIRO_NOTIFY_SCRIPT"))
            notifyRefresh.running = true
    }

    Process {
        id: terminalRefresh

        command: [
            "pkill",
            "-USR1",
            "-u", Quickshell.env("USER"),
            "-f",
            "^fish --no-config -C source .*Kairo-Dotfiles/fish/config[.]fish"
        ]
    }

    Process {
        id: wallpaperProcess

        command: [
            "awww", "img",
            Theme.wallpaper,
            "--transition-type", "fade",
            "--transition-duration", "0.8",
            "--transition-fps", "60"
        ]

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 && exitStatus === 0) {
                preferences.setValue("theme", Theme.name)
                preferences.sync()
                terminalRefresh.running = true
                

                console.log("Kairo: Saved theme:", Theme.name)
            } else {
                console.warn("Kairo: Wallpaper change failed")
            }
        }
    }

    Component.onCompleted: {
        const savedTheme = preferences.value("theme", "Midnight")

        const index = themes.findIndex(
            theme => theme.name === savedTheme
        )

        currentIndex = index >= 0 ? index : 0

        console.log("Kairo: Restored theme:", name)

        refreshNotifications()
        wallpaperProcess.running = true
    }

    function nextTheme() {
        selectTheme((currentIndex + 1) % themes.length)
    }

    function selectTheme(index) {
        if (wallpaperProcess.running || index < 0 || index >= themes.length || index === currentIndex)
            return

        currentIndex = index

        refreshNotifications()
        wallpaperProcess.running = true

        console.log("Kairo theme:", name)
        console.log("Kairo wallpaper:", wallpaper)
    }
}
