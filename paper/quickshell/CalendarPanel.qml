import Quickshell
import QtQuick
import Quickshell.Wayland

PanelWindow {
    id: panel

    visible: false
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    anchors {
        top: true
        left: true
        right: true
    }

    margins.top: 50
    implicitHeight: 300

    property var shownDate: new Date()

    function toggleOn(output) {
        console.log("Calendar toggleOn", output)
        if (!output)
            return

        const close = visible && screen === output
        visible = false

        if (close)
            return

        screen = output
        shownDate = new Date()
        visible = true
        card.forceActiveFocus()
    }

    function changeMonth(amount) {
        shownDate = new Date(
            shownDate.getFullYear(),
            shownDate.getMonth() + amount,
            1
        )
    }

    function dayFor(index) {
        const first = new Date(
            shownDate.getFullYear(),
            shownDate.getMonth(),
            1
        )
        const mondayOffset = (first.getDay() + 6) % 7
        return new Date(
            shownDate.getFullYear(),
            shownDate.getMonth(),
            index - mondayOffset + 1
        )
    }

    MouseArea {
        anchors.fill: parent
        onClicked: panel.visible = false
    }

    Rectangle {
        id: card

        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        width: 276
        height: 282
        radius: 16
        color: Theme.surface
        border.color: Theme.line
        focus: true

        Keys.onEscapePressed: panel.visible = false

        MouseArea {
            anchors.fill: parent
        }

        Text {
            x: 14
            y: 15
            text: Qt.formatDate(panel.shownDate, "MMMM yyyy")
            color: Theme.text
            font.family: "Cantarell"
            font.pixelSize: 15
            font.bold: true
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 10
            spacing: 4

            Repeater {
                model: ["‹", "›"]

                Rectangle {
                    required property int index

                    width: 28
                    height: 28
                    radius: 7
                    color: Theme.surface

                    Text {
                        anchors.centerIn: parent
                        text: index === 0 ? "‹" : "›"
                        color: Theme.accent
                        font.pixelSize: 20
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: panel.changeMonth(index === 0 ? -1 : 1)
                    }
                }
            }
        }

        Row {
            x: 12
            y: 52
            spacing: 2

            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

                Text {
                    required property string modelData

                    width: 34
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Theme.text
                    opacity: 0.65
                    font.pixelSize: 11
                }
            }
        }

        Grid {
            x: 12
            y: 78
            columns: 7
            spacing: 2

            Repeater {
                model: 42

                Rectangle {
                    required property int index

                    readonly property var cellDate: panel.dayFor(index)
                    readonly property bool sameMonth:
                        cellDate.getMonth() === panel.shownDate.getMonth()
                        && cellDate.getFullYear() === panel.shownDate.getFullYear()
                    readonly property bool isToday: {
                        const today = new Date()
                        return cellDate.getDate() === today.getDate()
                            && cellDate.getMonth() === today.getMonth()
                            && cellDate.getFullYear() === today.getFullYear()
                    }

                    width: 34
                    height: 28
                    radius: 7
                    color: isToday ? Theme.accent : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: parent.cellDate.getDate()
                        color: parent.isToday
                            ? Theme.surface
                            : Theme.text
                        opacity: parent.sameMonth ? 1 : 0.35
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
