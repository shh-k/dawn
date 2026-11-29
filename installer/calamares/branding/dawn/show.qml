/* Slides shown while Dawn installs. */
import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation

    function nextSlide() {
        presentation.goToNextSlide();
    }

    Timer {
        interval: 20000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: nextSlide()
    }

    component DawnSlide: Slide {
        property string title
        property string body
        Image {
            id: logo
            source: "logo.png"
            width: 120; height: 120
            fillMode: Image.PreserveAspectFit
            anchors.bottom: heading.top
            anchors.horizontalCenter: parent.horizontalCenter
        }
        Text {
            id: heading
            anchors.centerIn: parent
            text: title
            font.pixelSize: 30
            width: presentation.width
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.Center
            color: "#ff8a3d"
        }
        Text {
            anchors.top: heading.bottom
            anchors.topMargin: 12
            anchors.horizontalCenter: parent.horizontalCenter
            text: body
            font.pixelSize: 16
            width: presentation.width * 0.8
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.Center
        }
    }

    DawnSlide {
        title: "Welcome to Dawn"
        body: "When this finishes, a short Welcome screen helps you pick a look, connect to Wi-Fi and choose your apps."
    }
    DawnSlide {
        title: "Apps from the App Store"
        body: "Firefox, LibreOffice, Spotify, Steam and thousands more. Open the App Store, click Install."
    }
    DawnSlide {
        title: "Updates look after themselves"
        body: "Dawn updates in the background and switches over the next time you start your computer. Nothing interrupts you."
    }
    DawnSlide {
        title: "Undo is one click"
        body: "If something looks wrong after an update, click Undo in the notification and your computer goes back to how it was."
    }
}
