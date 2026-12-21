import QtQuick

Rectangle {
    property color surfaceColor: Theme.surface
    property color lineColor: Theme.line

    height: parent.height
    radius: 12
    color: surfaceColor
    border.width: 1
    border.color: lineColor
}