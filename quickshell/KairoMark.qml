import QtQuick
import QtQuick.Shapes

// Kairo Desktop launcher mark. The parent button owns all pointer input.
Item {
    id: mark
    implicitWidth: 24
    implicitHeight: 24

    property color ink: Theme.accent
    property color dot: Theme.accent2

    Item {
        anchors.centerIn: parent
        width: 24
        height: 24
        scale: Math.min(mark.width, mark.height) / 24

        // Angled terminals and a narrow cut between the stem and arms.
        Shape {
            anchors.fill: parent
            ShapePath {
                strokeWidth: -1
                fillColor: mark.ink
                PathSvg { path: "M 1 5 L 5 2 L 5 19 L 1 22 Z M 6.5 10 L 14 2 H 19.5 L 10.5 11.5 L 18 22 H 12.8 L 6.5 13 Z" }
            }
        }

        Rectangle {
            x: 19
            y: 18
            width: 4
            height: 4
            radius: 2
            color: mark.dot
        }
    }
}
