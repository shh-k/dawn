import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: wifi
    spacing: Kirigami.Units.largeSpacing
    property string picked: ""
    property bool pickedSecure: false
    property string status: ""

    function refresh() { list.model = backend.wifiNetworks() }
    onVisibleChanged: if (visible) refresh()

    Kirigami.Heading { text: "Connect to the internet"; level: 2 }
    QQC2.Label { text: "Pick your Wi-Fi so Dawn can install your apps. You can also skip this."; wrapMode: Text.Wrap; Layout.fillWidth: true }

    QQC2.ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        ListView {
            id: list
            clip: true
            delegate: QQC2.ItemDelegate {
                required property var modelData
                width: ListView.view.width
                text: modelData.ssid + (modelData.secure ? "  🔒" : "")
                highlighted: wifi.picked === modelData.ssid
                onClicked: { wifi.picked = modelData.ssid; wifi.pickedSecure = modelData.secure; wifi.status = "" }
            }
        }
    }

    RowLayout {
        visible: wifi.picked !== ""
        Layout.fillWidth: true
        QQC2.TextField {
            id: password
            visible: wifi.pickedSecure
            echoMode: TextInput.Password
            placeholderText: "Wi-Fi password"
            Layout.fillWidth: true
        }
        QQC2.Button {
            text: "Connect to " + wifi.picked
            onClicked: {
                wifi.status = "Connecting…"
                wifi.status = backend.connectWifi(wifi.picked, password.text)
                    ? "Connected." : "That didn't work. Check the password and try again."
            }
        }
    }
    RowLayout {
        QQC2.Label { text: wifi.status; Layout.fillWidth: true }
        QQC2.Button { text: "Search again"; icon.name: "view-refresh"; onClicked: wifi.refresh() }
    }
}
