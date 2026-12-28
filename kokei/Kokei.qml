import QtQuick

Rectangle {
    id: root
    width: 1280; height: 720
    color: "#101010"
    focus: true
    property int frame: 0
    property bool sheet: false
    property bool clean: false
    property bool desktop: false
    signal selected(int number)
    property date now: new Date()
    readonly property var stocks: ["Signal","Phosphor","Amber","Carbon","Blueprint","Thermal"]
    readonly property var towns: ["Tokyo","Kyoto","Ninenzaka","Tokyo","Minamiaoyama","Shirakawa"]
    readonly property var titles: ["Lanterns","After hours","Old town","Rain crossing","Blue hour","Snow country"]
    readonly property var colors: ["#ff4937","#76edaf","#ffb345","#dedede","#78caff","#ffeccc"]
    property var personal:null
    readonly property url currentImage:personal ? personal.image : shot(frame)
    readonly property color accent:personal ? personal.accent : colors[frame]
    readonly property real u: Math.min(width/1366,height/768)
    function pick(n) { frame = (n+6)%6; sheet = false; clean = false; selected(frame+1) }
    function shot(n) { return Qt.resolvedUrl("wallpapers/"+(n+1)+".jpg") }
    FontLoader { id: dot; source: "DotMatrixMono-Regular.ttf" }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    Keys.onPressed: event => {
        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_6) pick(event.key-Qt.Key_1)
        else if (event.key === Qt.Key_Right) pick(frame+1)
        else if (event.key === Qt.Key_Left) pick(frame-1)
        else if (event.key === Qt.Key_Space) { clean = false; sheet = !sheet }
        else if (event.key === Qt.Key_H) { sheet = false; clean = !clean }
        else if (event.key === Qt.Key_Escape) {
            if (sheet || clean) {sheet = false; clean = false}
            else Qt.quit()
        } else return
        event.accepted = true
    }
    component Label: Text {
        color:root.personal ? root.personal.ink : "#fff8eb"
        font.family: dot.name
        font.pixelSize: Math.max(12,Math.round(15*root.u))
    }
    Image {
        anchors.fill: parent
        source: root.currentImage
        fillMode: Image.PreserveAspectCrop
        mipmap: true
        cache: false
    }
    Item {
        anchors.fill: parent; visible: !root.clean && !root.sheet
        Rectangle {
            width: parent.width; height: parent.height*0.40; anchors.bottom: parent.bottom
            gradient: Gradient {
                GradientStop {position: 0; color: "#00000000"}
                GradientStop {position: 1; color: "#da090909"}
            }
        }
        Rectangle {
            visible: !root.desktop; width: parent.width; height: 35*root.u; color: "#ed090909"
            Row {
                x: 20*root.u; anchors.verticalCenter: parent.verticalCenter; spacing: 11*root.u
                Label { text: "K "; color: root.accent; font.pixelSize: 24*root.u }
                Repeater {
                    model: 6
                    Rectangle {
                        required property int index
                        width: 8*root.u; height: width; radius: width/2
                        anchors.verticalCenter: parent.verticalCenter
                        color: index === root.frame ? root.accent : "#706e68"
                        MouseArea {anchors.fill: parent; anchors.margins: -4*root.u; onClicked: root.pick(index)}
                    }
                }
            }
            Label {anchors.centerIn: parent; text: "KAIRO  KŌKEI"; font.letterSpacing: 3*root.u}
            Label { anchors.right: parent.right; anchors.rightMargin: 20*root.u; anchors.verticalCenter: parent.verticalCenter; text: "ROLL 01    /    0"+(root.frame+1)+"   [ SPACE ]"
                MouseArea { anchors.fill: parent; onClicked: root.sheet = true }
            }
        }
        Column {
            x: 42*root.u; anchors.bottom: parent.bottom; anchors.bottomMargin: 40*root.u
            Row {
                Label {text: Qt.formatTime(root.now,"HH"); font.pixelSize: 93*root.u}
                Label {text: ":"; color: root.accent; font.pixelSize: 93*root.u}
                Label {text: Qt.formatTime(root.now,"mm"); font.pixelSize: 93*root.u}
            }
            Label {text: Qt.formatDate(root.now,"ddd  dd  MMM  yyyy").toUpperCase(); font.letterSpacing: 2*root.u}
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 42*root.u; anchors.bottom: parent.bottom; anchors.bottomMargin: 40*root.u
            spacing: 14*root.u
            Label {text: (root.personal ? root.personal.place : root.towns[root.frame]).toUpperCase(); anchors.verticalCenter: parent.verticalCenter}
            Rectangle {color: root.accent; width: Math.max(114*root.u,stockLabel.implicitWidth+28*root.u); height: 28*root.u
                Label { id:stockLabel; anchors.centerIn: parent; text: (root.personal ? root.personal.name : root.stocks[root.frame]).toUpperCase(); color:root.personal ? root.personal.base : "#090909" }
                MouseArea {enabled: !root.desktop; anchors.fill: parent; onClicked: root.pick(root.frame+1)}
            }
        }
    }
    Loader {
        anchors.fill: parent; active: root.sheet
        sourceComponent: Rectangle {
            color: "#101010"
            Column {
                anchors.centerIn: parent; spacing: 21*root.u
                Label { text: "KAIRO  KŌKEI    /    CONTACT SHEET    +    ROLL 01"; font.pixelSize: 21*root.u }
                Grid {
                    columns: 3; spacing: 16*root.u
                    Repeater {
                        model: 6
                        Column {
                            required property int index
                            spacing: 9*root.u
                            Rectangle {
                                width: 398*root.u; height: 224*root.u
                                color: root.colors[parent.index]
                                Image { anchors.fill: parent; anchors.margins: hover.containsMouse || root.frame === index ? 3 : 0
                                    source: root.shot(index); sourceSize.width: 900; fillMode: Image.PreserveAspectCrop }
                                MouseArea {id: hover; anchors.fill: parent; hoverEnabled: true; onClicked: root.pick(index)}
                            }
                            Label {text: "0"+(index+1)+"  "+root.stocks[index].toUpperCase()+"   /   "+root.titles[index]; color: root.colors[index]}
                        }
                    }
                }
                Label {text: "1–6  SELECT     ← →  BROWSE     H  PHOTO ONLY     ESC  BACK"; color: "#bbb7af"}
            }
        }
    }
}
