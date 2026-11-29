import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: look
    spacing: Kirigami.Units.largeSpacing
    // Start from what the desktop really is, so reopening Welcome doesn't show stale defaults.
    readonly property var initial: backend.currentSettings()
    property string current: initial.look
    property bool dark: initial.dark
    property int textSize: initial.textSize

    Kirigami.Heading { text: "How would you like your computer to look?"; level: 2 }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Kirigami.Units.gridUnit
        Repeater {
            model: [
                { id: "org.dawn.windows", title: "Like Windows", blurb: "Start button and taskbar at the bottom" },
                { id: "org.dawn.mac", title: "Like a Mac", blurb: "Menu bar on top, dock at the bottom" }
            ]
            delegate: QQC2.AbstractButton {
                id: card
                required property var modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                checkable: true
                checked: look.current === modelData.id
                onClicked: { if (backend.applyLook(modelData.id)) look.current = modelData.id }
                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: Kirigami.Theme.backgroundColor
                    border.width: card.checked ? 3 : 1
                    border.color: card.checked ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                }
                contentItem: ColumnLayout {
                    // Mini preview: wallpaper with the look's bars.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: Kirigami.Units.largeSpacing
                        radius: 6
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#3b5bdb" }
                            GradientStop { position: 0.6; color: "#ff6fa8" }
                            GradientStop { position: 1; color: "#ffd1a6" }
                        }
                        Rectangle {   // Windows taskbar / Mac menu bar
                            width: parent.width; height: card.modelData.id === "org.dawn.mac" ? 8 : 14
                            anchors.top: card.modelData.id === "org.dawn.mac" ? parent.top : undefined
                            anchors.bottom: card.modelData.id === "org.dawn.mac" ? undefined : parent.bottom
                            color: "#1d2330"; opacity: 0.85
                            Rectangle {   // Start button
                                visible: card.modelData.id !== "org.dawn.mac"
                                width: 8; height: 8; radius: 2; color: "#ffd1a6"
                                anchors.verticalCenter: parent.verticalCenter; x: 4
                            }
                        }
                        Rectangle {   // Mac dock
                            visible: card.modelData.id === "org.dawn.mac"
                            width: parent.width * 0.45; height: 16; radius: 5
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                            color: "#1d2330"; opacity: 0.85
                        }
                    }
                    Kirigami.Heading { text: card.modelData.title; level: 3; Layout.alignment: Qt.AlignHCenter }
                    QQC2.Label { text: card.modelData.blurb; opacity: 0.7; Layout.alignment: Qt.AlignHCenter; Layout.bottomMargin: Kirigami.Units.largeSpacing }
                }
            }
        }
    }

    RowLayout {
        spacing: Kirigami.Units.gridUnit
        QQC2.Label { text: "Colours:" }
        QQC2.ButtonGroup { id: colours }
        QQC2.RadioButton { text: "Light"; checked: !look.dark; QQC2.ButtonGroup.group: colours; onClicked: { look.dark = false; backend.setDark(false) } }
        QQC2.RadioButton { text: "Dark"; checked: look.dark; QQC2.ButtonGroup.group: colours; onClicked: { look.dark = true; backend.setDark(true) } }
        Item { Layout.fillWidth: true }
        QQC2.Label { text: "Text size:" }
        Repeater {
            model: [10, 12, 14]
            delegate: QQC2.Button {
                required property int modelData
                text: "A"
                font.pointSize: modelData + 2
                checkable: true
                checked: look.textSize === modelData
                onClicked: { look.textSize = modelData; backend.setTextSize(modelData) }
            }
        }
    }
}
