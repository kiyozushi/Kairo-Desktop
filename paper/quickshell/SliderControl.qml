import QtQuick

Row {
    id: root
    signal moved(real newValue)

    signal labelClicked()
    property bool clickable: false

    property string glyph: ""
    property real value: 1.0
    property color fillColor: Theme.accent
    property color trackColor: Theme.line
    property int glyphSize: 28

    spacing: 10

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: glyph
        color: fillColor
        font.family: "JetBrainsMono Nerd Font Mono"
        font.pixelSize: glyphSize

        TapHandler {
            enabled: root.clickable
            onTapped: root.labelClicked()
        }
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(value * 100) + "%"
        color: fillColor
        font.pixelSize: 13
        font.bold: true

        TapHandler {
            enabled: root.clickable
            onTapped: root.labelClicked()
        }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 70
        height: 8
        radius: 4
        color: trackColor

        Rectangle {
            width: parent.width * Math.min(1, root.value)
            height: parent.height
            radius: 4
            color: fillColor
        }
        
        MouseArea {
            anchors.fill: parent
            anchors.topMargin: -8
            anchors.bottomMargin: -8

            onPressed: mouse => root.moved(Math.max(0, Math.min(1, mouse.x / width)))
            onPositionChanged: mouse => {
                if (pressed)
                    root.moved(Math.max(0, Math.min(1, mouse.x / width)))
            }
        }
    }
}