import QtQuick

Rectangle {
    id: button
    required property string label
    property bool active: false
    property color base: active ? Qt.tint(Theme.surface, Qt.alpha(Theme.accent, 0.20)) : "#212130"
    signal triggered()
    activeFocusOnTab: true
    radius: 9
    color: mouse.containsMouse ? Qt.tint(base, "#13ffffff") : base
    border.color: activeFocus ? Qt.tint(Theme.accent, "#40ffffff") : "transparent"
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
