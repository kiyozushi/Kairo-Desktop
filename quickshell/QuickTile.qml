import QtQuick

QuickAction {
    id: tile
    required property string pathData
    width: (parent.width - parent.spacing) / 2
    height: 32
    Accessible.checkable: true
    Accessible.checked: active
    Image {
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 15; height: 15
        sourceSize: Qt.size(30, 30)
        readonly property color stroke: tile.active ? Qt.tint(Theme.accent, "#40ffffff") : Theme.text
        source: "data:image/svg+xml," + encodeURIComponent(
            "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24'>" +
            "<path fill='none' stroke='" + stroke + "' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round' d='" +
            tile.pathData + "'/></svg>")
    }
    QuickCaption {
        x: 30
        width: parent.width - 33
        elide: Text.ElideRight
        text: tile.label
        color: tile.active ? Qt.tint(Theme.accent, "#80ffffff") : Theme.text
        font.weight: Font.DemiBold
    }
}
