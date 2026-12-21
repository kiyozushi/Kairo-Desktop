import QtQuick

Rectangle {
    id: button
    required property string label
    property bool active: false
    property color base: active ? Qt.tint(Theme.surface, Qt.alpha(Theme.accent, 0.20)) : Theme.card
    signal triggered()
    activeFocusOnTab: true
    radius: 9
    color: mouse.containsMouse ? Qt.tint(base, "#15000000") : base
    border.color: activeFocus ? Theme.accent : "transparent"
    opacity: enabled ? 1 : 0.5
    Behavior on color { ColorAnimation { duration: 140 } }
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: if (enabled) triggered()
    Keys.onReturnPressed: triggered()
    Keys.onSpacePressed: triggered()
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.triggered()
    }
}
