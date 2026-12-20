import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: launcher
    visible: false
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    margins.top: 46

    function toggleOn(output) {
        if (visible && screen === output) {
            visible = false
            return
        }
        if (!output) return
        if (visible) visible = false
        screen = output
        search.text = ""
        visible = true
        selectFirst()
        search.forceActiveFocus()
    }

    function selectFirst() {
        results.currentIndex = results.count ? 0 : -1
        results.positionViewAtBeginning()
    }

    function launch(entry) {
        if (!entry) return
        visible = false
        entry.execute()
    }

    // Prefer names beginning with the query, then look at keywords.
    function matches(entries, query) {
        const key = query.trim().toLowerCase()
        const words = key.split(/\s+/)
        const score = app => app.name.toLowerCase().startsWith(key) ? 0 : 1
        return entries.filter(app => {
            if (!app || app.noDisplay || !app.name) return false
            const text = [app.name, app.genericName, app.id, ...(app.keywords || [])]
                .join(" ").toLowerCase()
            return words.every(word => text.includes(word))
        }).sort((a, b) => score(a) - score(b) || a.name.localeCompare(b.name))
    }

    MouseArea {
        anchors.fill: parent
        onClicked: launcher.visible = false
    }

    Rectangle {
        x: 16
        y: 8
        width: Math.min(356, parent.width - 32)
        height: results.y + results.height + 12
        radius: 18
        color: Theme.surface
        border.color: Theme.line

        // Only clicks outside the card dismiss it.
        MouseArea { anchors.fill: parent }

        Rectangle {
            id: field
            x: 12
            y: 12
            width: parent.width - 24
            height: 44
            radius: 11
            color: Theme.card
            border.color: Theme.accent

            Text {
                id: escapeHint
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "Esc"
                color: Theme.muted
                font.pixelSize: 12
            }

            TextInput {
                id: search
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: escapeHint.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                focus: true
                clip: true
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.background
                font.family: "Cantarell"
                font.pixelSize: 16

                Text {
                    text: "Search apps…"
                    font: search.font
                    color: Theme.muted
                    visible: !search.text && !search.preeditText
                }

                Keys.priority: Keys.BeforeItem
                Keys.onEscapePressed: launcher.visible = false
                Keys.onDownPressed: results.incrementCurrentIndex()
                Keys.onUpPressed: results.decrementCurrentIndex()
                onAccepted: launcher.launch(results.model[results.currentIndex])
            }
        }

        ListView {
            id: results
            x: 12
            y: field.y + field.height + 8
            width: parent.width - 24
            height: Math.min(Math.max(count, 1) * 46, 322, launcher.height - 96)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationWraps: true
            model: launcher.visible
                ? launcher.matches(DesktopEntries.applications.values, search.text)
                : []
            onModelChanged: launcher.selectFirst()
            onCountChanged: if (count && currentIndex < 0) currentIndex = 0

            Text {
                anchors.centerIn: parent
                visible: results.count === 0
                text: "No matching apps"
                color: Theme.muted
            }

            delegate: Rectangle {
                id: row
                required property var modelData
                width: results.width
                height: 46
                radius: 10
                color: ListView.isCurrentItem ? Qt.alpha(Theme.accent, 0.2)
                                              : hover.hovered ? Theme.card : "transparent"
                HoverHandler { id: hover }

                Image {
                    id: icon
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    sourceSize.width: 28
                    sourceSize.height: 28
                    width: 28
                    height: 28
                    source: Quickshell.iconPath(row.modelData.icon || "application-x-executable",
                                                "application-x-executable")
                }

                Text {
                    anchors.left: icon.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: "Cantarell"
                    font.pixelSize: 15
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: launcher.launch(row.modelData)
                }
            }
        }
    }
}
