import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.ScrollView {
    id: apps
    contentWidth: availableWidth

    function bundleOn(b) {
        for (var i = 0; i < b.apps.length; i++) if (!root.chosen[b.apps[i]]) return false
        return true
    }
    function extras() {   // chosen through a bundle but not shown as a tile
        var tiles = backend.popular.map(function (a) { return a.id })
        var out = []
        for (var id in root.chosen) if (tiles.indexOf(id) < 0) out.push(backend.appName(id))
        return out
    }

    ColumnLayout {
        width: apps.availableWidth
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading { text: "What will you use your computer for?"; level: 2 }
        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: backend.bundleList
                delegate: QQC2.Button {
                    required property var modelData
                    text: modelData.label
                    checkable: true
                    checked: apps.bundleOn(modelData)
                    onClicked: modelData.apps.forEach(function (id) { root.setChosen(id, checked) })
                }
            }
        }

        Kirigami.Heading { text: "Already included"; level: 4 }
        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.gridUnit
            Repeater {
                model: backend.included.concat([{ name: "Files" }, { name: "Photos" }])
                delegate: QQC2.CheckBox {
                    required property var modelData
                    text: modelData.name
                    checked: true
                    enabled: false
                }
            }
        }

        Kirigami.Heading { text: "Popular: tick to add"; level: 4 }
        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: Kirigami.Units.largeSpacing
            Repeater {
                model: backend.popular
                delegate: QQC2.CheckBox {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData.name + "\n" + modelData.blurb
                    checked: !!root.chosen[modelData.id]
                    onToggled: root.setChosen(modelData.id, checked)
                }
            }
        }

        QQC2.Label {
            readonly property var more: { root.chosen; return apps.extras() }
            visible: more.length > 0
            text: "Also adding: " + more.join(", ")
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            opacity: 0.8
        }
        QQC2.Label {
            text: "Apps install in the background. You can keep using your computer, and find more in the App Store."
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            opacity: 0.7
        }
    }
}
