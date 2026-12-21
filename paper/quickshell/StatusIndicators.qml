import QtQuick
import Quickshell.Networking
import Quickshell.Services.UPower

Row {
    id: indicators
    property bool batteryVisible: true
    spacing: 8
    readonly property var battery: UPower.displayDevice
    readonly property bool present: !!battery && battery.isPresent
    readonly property int percent: present ? Math.max(0, Math.min(100, Math.round(battery.percentage * 100))) : 0
    readonly property bool charging: present && battery.state === UPowerDeviceState.Charging
    readonly property bool wifiOn: Networking.wifiHardwareEnabled && Networking.wifiEnabled
    readonly property bool connected: wifiOn && Networking.devices.values.some(
        device => device.type === DeviceType.Wifi && device.connected)

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "\uf1eb"
        color: Theme.accent
        opacity: indicators.connected ? 1 : indicators.wifiOn ? 0.55 : 0.28
        font.family: "JetBrainsMono Nerd Font Mono"
        font.pixelSize: 20
        Behavior on opacity { NumberAnimation { duration: 140 } }
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        visible: indicators.present && indicators.batteryVisible
        spacing: 4
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: indicators.charging ? "\uf0e7" : indicators.percent >= 90 ? "\uf240"
                : indicators.percent >= 65 ? "\uf241" : indicators.percent >= 40 ? "\uf242"
                : indicators.percent >= 15 ? "\uf243" : "\uf244"
            color: indicators.charging ? Theme.accent2 : Theme.accent
            font.family: "JetBrainsMono Nerd Font Mono"
            font.pixelSize: 19
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: indicators.percent + "%"
            color: Theme.text
            font.family: "Cantarell"
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "\uf1de"
        color: Theme.accent
        font.family: "JetBrainsMono Nerd Font Mono"
        font.pixelSize: 20
    }
}
