import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Layout A ("release notes card"): sunrise banner, coloured sections, older versions folded.
Kirigami.ApplicationWindow {
    id: root
    title: "What's New in Dawn"
    width: Kirigami.Units.gridUnit * 34
    height: Kirigami.Units.gridUnit * 36
    minimumWidth: Kirigami.Units.gridUnit * 24
    minimumHeight: Kirigami.Units.gridUnit * 20

    // "idle" | "undoing" | "restart" | "failed"
    property string undoState: "idle"
    readonly property var chipColours: ({
        "new":     ["#e3f7ec", "#1b7a43"],
        "fixed":   ["#e6efff", "#2f5bd0"],
        "changed": ["#fff1de", "#a5610c"],
        "removed": ["#fde8ea", "#b42b3b"]
    })

    Connections {
        target: actions
        function onUndoFinished(ok) { root.undoState = ok ? "restart" : "failed" }
    }

    component Sections: ColumnLayout {
        property var entry
        spacing: Kirigami.Units.largeSpacing
        Repeater {
            model: entry ? entry.sections : []
            delegate: ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Rectangle {
                    radius: height / 2
                    color: root.chipColours[modelData.key][0]
                    implicitWidth: chip.implicitWidth + Kirigami.Units.largeSpacing * 2
                    implicitHeight: chip.implicitHeight + Kirigami.Units.smallSpacing
                    QQC2.Label {
                        id: chip
                        anchors.centerIn: parent
                        text: modelData.title.toUpperCase()
                        font.bold: true
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        color: root.chipColours[modelData.key][1]
                    }
                }
                Repeater {
                    model: modelData.items
                    delegate: QQC2.Label {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                        wrapMode: Text.Wrap
                        text: "•  " + modelData
                    }
                }
            }
        }
    }

    pageStack.initialPage: Kirigami.Page {
        padding: 0
        globalToolBarStyle: Kirigami.ApplicationHeaderStyle.None

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {   // sunrise banner
                Layout.fillWidth: true
                implicitHeight: banner.implicitHeight + Kirigami.Units.gridUnit * 1.5
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#3b5bdb" }
                    GradientStop { position: 0.62; color: "#ff6fa8" }
                    GradientStop { position: 1.0; color: "#ffd1a6" }
                }
                RowLayout {
                    id: banner
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: Kirigami.Units.gridUnit
                    spacing: Kirigami.Units.largeSpacing
                    Rectangle {   // rising sun
                        width: Kirigami.Units.gridUnit * 2.2; height: width; radius: width / 2
                        color: "#ffd1a6"
                        Rectangle { anchors.centerIn: parent; width: parent.width * 0.6; height: width; radius: width / 2; color: "#fff4e0" }
                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
                                    anchors.bottomMargin: parent.height * 0.18; width: parent.width * 1.2; height: 2; radius: 1; color: "white" }
                    }
                    ColumnLayout {
                        spacing: 0
                        Kirigami.Heading {
                            level: 1
                            color: "white"
                            text: notes.length ? "Dawn " + notes[0].version : "What's New in Dawn"
                        }
                        QQC2.Label {
                            color: "white"
                            opacity: 0.92
                            text: notes.length ? notes[0].dateText : "No release notes found on this computer."
                        }
                    }
                }
            }

            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                ColumnLayout {
                    width: parent.width
                    spacing: Kirigami.Units.largeSpacing
                    Item { implicitHeight: Kirigami.Units.smallSpacing }
                    Sections {
                        entry: notes.length ? notes[0] : null
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.gridUnit
                        Layout.rightMargin: Kirigami.Units.gridUnit
                    }
                    Repeater {   // older versions, folded
                        model: notes.slice(1)
                        delegate: ColumnLayout {
                            id: older
                            required property var modelData
                            property bool open: false
                            Layout.fillWidth: true
                            Layout.leftMargin: Kirigami.Units.gridUnit
                            Layout.rightMargin: Kirigami.Units.gridUnit
                            Kirigami.Separator { Layout.fillWidth: true }
                            QQC2.ToolButton {
                                Layout.fillWidth: true
                                text: (older.open ? "▾  " : "▸  ") + "Dawn " + older.modelData.version + "  ·  " + older.modelData.dateText
                                onClicked: older.open = !older.open
                                contentItem: QQC2.Label { text: parent.text; horizontalAlignment: Text.AlignLeft; leftPadding: Kirigami.Units.gridUnit }
                            }
                            Sections { visible: older.open; entry: older.modelData; Layout.fillWidth: true }
                        }
                    }
                    Item { implicitHeight: Kirigami.Units.largeSpacing }
                }
            }
        }

        footer: QQC2.ToolBar {
            contentItem: RowLayout {
                QQC2.Label {
                    Layout.fillWidth: true
                    color: Kirigami.Theme.disabledTextColor
                    text: ({
                        "idle": "Something wrong?",
                        "undoing": "Undoing the update…",
                        "restart": "Done. Restart to go back to the previous version.",
                        "failed": "Couldn't undo the update."
                    })[root.undoState]
                }
                QQC2.Button {
                    flat: true
                    visible: root.undoState === "idle" || root.undoState === "failed"
                    text: "Undo this update"
                    onClicked: { root.undoState = "undoing"; actions.undo() }
                }
                QQC2.Button {
                    visible: root.undoState === "restart"
                    text: "Restart now"
                    onClicked: actions.restart()
                }
                QQC2.Button {
                    text: "Close"
                    highlighted: true
                    onClicked: Qt.quit()
                }
            }
        }
    }
}
