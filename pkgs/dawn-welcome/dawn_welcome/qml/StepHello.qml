import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
  ColumnLayout {
    anchors.centerIn: parent
    spacing: Kirigami.Units.largeSpacing
    Kirigami.Icon { source: "dawn"; Layout.alignment: Qt.AlignHCenter; implicitWidth: Kirigami.Units.gridUnit * 5; implicitHeight: implicitWidth }
    Kirigami.Heading { text: "Welcome to Dawn"; level: 1; Layout.alignment: Qt.AlignHCenter }
    QQC2.Label {
        text: "Let's get your computer ready. It takes about two minutes,\nand you can change everything later."
        horizontalAlignment: Text.AlignHCenter
        Layout.alignment: Qt.AlignHCenter
    }
  }
}
