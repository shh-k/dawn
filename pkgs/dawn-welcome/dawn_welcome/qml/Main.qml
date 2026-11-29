import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ApplicationWindow {
    id: root
    title: "Welcome to Dawn"
    width: Kirigami.Units.gridUnit * 48
    height: Kirigami.Units.gridUnit * 34
    minimumWidth: Kirigami.Units.gridUnit * 36
    minimumHeight: Kirigami.Units.gridUnit * 28

    readonly property var stepNames: ["Hello", "Wi-Fi", "Your look", "Your apps", "All set"]
    property int step: 0
    property var chosen: ({})          // app id -> true
    property bool installing: false

    function setChosen(id, on) {
        var c = Object.assign({}, chosen)
        if (on) c[id] = true; else delete c[id]
        chosen = c
    }
    function go(delta) {
        var n = step + delta
        if (n === 1 && backend.online()) n += delta   // already online: no Wi-Fi step
        step = Math.max(0, Math.min(4, n))
    }
    function startInstall() {
        var ids = backend.included.map(function (a) { return a.id })
        for (var id in chosen) if (ids.indexOf(id) < 0) ids.push(id)
        installing = true
        doneStep.reset(ids)
        backend.installApps(ids)
        backend.markDone()
        step = 4
    }

    // Installs keep going after the window closes; the app quits when they finish.
    readonly property bool busy: installing && doneStep.failed < 0
    onClosing: function (close) { if (busy) { close.accepted = false; hide() } }
    Connections {
        target: backend
        function onInstallFinished(n) { if (!root.visible) Qt.quit() }
    }

    pageStack.globalToolBar.style: Kirigami.ApplicationHeaderStyle.None
    pageStack.initialPage: Kirigami.Page {
        padding: Kirigami.Units.gridUnit

        ColumnLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.largeSpacing

            // Step bar
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Kirigami.Units.gridUnit
                Repeater {
                    model: root.stepNames
                    delegate: RowLayout {
                        required property int index
                        required property string modelData
                        spacing: Kirigami.Units.smallSpacing
                        Rectangle {
                            width: Kirigami.Units.gridUnit; height: width; radius: width / 2
                            color: index <= root.step ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                            QQC2.Label { anchors.centerIn: parent; text: index + 1; color: "white"; font.pointSize: 8 }
                        }
                        QQC2.Label {
                            text: modelData
                            font.bold: index === root.step
                            opacity: index <= root.step ? 1 : 0.6
                        }
                    }
                }
            }

            Kirigami.Separator { Layout.fillWidth: true }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: root.step
                StepHello {}
                StepWifi {}
                StepLook {}
                StepApps {}
                StepDone { id: doneStep }
            }

            RowLayout {
                Layout.fillWidth: true
                QQC2.Label { text: "Step " + (root.step + 1) + " of 5"; opacity: 0.7 }
                Item { Layout.fillWidth: true }
                QQC2.Button {
                    text: "Back"
                    visible: root.step > 0 && root.step < 4
                    onClicked: root.go(-1)
                }
                QQC2.Button {
                    text: root.step === 3 ? "Install and finish" : root.step === 4 ? "Close" : "Next"
                    highlighted: true
                    onClicked: {
                        if (root.step === 3) root.startInstall()
                        else if (root.step === 4) root.close()
                        else root.go(1)
                    }
                }
            }
        }
    }
}
