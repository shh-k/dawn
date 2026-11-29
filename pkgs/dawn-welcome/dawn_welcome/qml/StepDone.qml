import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: done
    spacing: Kirigami.Units.largeSpacing
    property int failed: -1   // -1 while installing

    function reset(ids) {
        progress.clear()
        failed = -1
        ids.forEach(function (id) { progress.append({ appId: id, name: backend.appName(id), status: "queued" }) })
    }

    ListModel { id: progress }
    Connections {
        target: backend
        function onInstallProgress(status, id) {
            for (var i = 0; i < progress.count; i++)
                if (progress.get(i).appId === id) progress.setProperty(i, "status", status)
        }
        function onInstallFinished(n) { done.failed = n }
    }

    Kirigami.Heading {
        level: 2
        text: done.failed < 0 ? "Installing your apps…" : done.failed === 0 ? "All set!" : "Almost there"
    }
    QQC2.Label {
        visible: done.failed > 0
        text: "Some apps couldn't be installed. Check your internet connection, then find them in the App Store."
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }

    QQC2.ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        ListView {
            model: progress
            clip: true
            delegate: RowLayout {
                required property string name
                required property string status
                width: ListView.view.width
                QQC2.Label { text: name; Layout.fillWidth: true }
                QQC2.BusyIndicator { visible: status === "installing"; running: visible; implicitHeight: Kirigami.Units.gridUnit; implicitWidth: implicitHeight }
                QQC2.Label {
                    text: ({ queued: "Waiting", installing: "Installing", done: "✓ Installed", failed: "✗ Not installed" })[status]
                    opacity: 0.8
                }
            }
        }
    }

    Kirigami.Heading { text: "Good to know"; level: 4 }
    QQC2.Label { text: "↩  After each update you'll see an Undo button, in case something feels wrong."; wrapMode: Text.Wrap; Layout.fillWidth: true }
    QQC2.Label { text: "🛍  More apps are in the App Store."; wrapMode: Text.Wrap; Layout.fillWidth: true }
    QQC2.Label {
        visible: backend.helpName !== ""
        text: "🙋  Stuck? Open “Get help” in the menu and " + backend.helpName + " can see your screen and help."
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
}
