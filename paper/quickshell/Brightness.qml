import QtQuick
import Quickshell.Io

Item {
    id: root

    required property string outputName

    readonly property bool laptop: /^(eDP|LVDS|DSI)/.test(outputName)
    readonly property bool external: /^(HDMI|DP|DVI|VGA)-/.test(outputName)
    readonly property bool supported: laptop || external

    property int maximum: 0
    property real level: 0

    readonly property bool ready: maximum > 0

    Process {
        id: reader

        running: root.supported

        command: root.laptop
            ? ["brightnessctl", "-d", "intel_backlight", "-m", "info"]
            : ["ddcutil", "--bus", "1", "getvcp", "10", "--terse"]

        stdout: StdioCollector {
            onStreamFinished: root.parseReading(text)
        }
    }

    function parseReading(text) {
        const match = laptop
            ? text.trim().match(/^intel_backlight,backlight,(\d+),\d+%,(\d+)$/)
            : text.trim().match(/^VCP\s+10\s+C\s+(\d+)\s+(\d+)$/m)

        if (!match || Number(match[2]) <= 0 || Number(match[1]) > Number(match[2])) {
            maximum = 0
            console.warn("Brightness unavailable:", outputName, text)
            return
        }

        maximum = Number(match[2])
        level = Number(match[1]) / maximum

        console.log("Kairo brightness:", outputName, level)
    }

    function setLevel(value) {
        if (!ready)
            return

        level = Math.max(0.05, Math.min(1, value))

        delay.start()
    }

    Timer {
        id: delay

        interval: root.laptop ? 16 : 32

        onTriggered: {
            if (!root.ready)
                return

            if (writer.running) {
                delay.restart()
                return
            }

            const target = String(
                Math.round(root.level * root.maximum)
            )

            writer.exec(root.laptop
                ? ["brightnessctl", "-d", "intel_backlight", "set", target]
                : ["ddcutil", "--bus", "1", "setvcp", "10", target])
        }
    }

    Process {
        id: writer

        onExited: (code, status) => {
            if (code !== 0 || status !== 0) {
                console.warn(
                    "Brightness write failed:",
                    root.outputName
                )

                if (!delay.running) {
                    root.maximum = 0
                    reader.running = true
                }
            }
        }
    }
}