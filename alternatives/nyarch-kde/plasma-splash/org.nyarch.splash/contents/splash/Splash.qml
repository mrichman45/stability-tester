/*
    Nyarch-style Plasma login splash. Our own QML; the pictures are Nyarch Linux's boot splash
    art (GPL-3.0, adapted by Cloveian), read from the installed plymouth-theme-nyarch-logo package.
*/
import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: root
    color: "black"

    // Set by Plasma: 1 = starting ... 5 = desktop ready, then the splash closes.
    property int stage

    readonly property string art: "file:///usr/share/plymouth/themes/nyarch-logo/"
    readonly property bool animate: Kirigami.Units.longDuration > 1
    // Faces in the order Nyarch's splash uses them: >w<  OwO  ^w^  UwU
    readonly property var faces: ["gt-w-lt", "OwO", "caret-w-caret", "UwU"]
    property int faceIndex: 0

    onStageChanged: {
        if (stage == 2) {
            fadeIn.running = true;
        } else if (stage == 5) {
            faceTimer.running = false;
            faceIndex = 2;                    // ^w^ : ready
        }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0

        Item {
            id: logo
            // The art is 1063 x 360; take ~40% of the screen width, never upscaled past the art.
            width: Math.min(root.width * 0.4, 1063)
            height: width * 360 / 1063
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height / 2 - height

            Accessible.role: Accessible.Graphic
            Accessible.name: "Nyarch Linux logo"

            Image {
                anchors.fill: parent
                source: root.art + "no-face-nyarch-logo-1440p.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
            Image {
                anchors.fill: parent
                source: root.art + "nyarch-logo-face-" + root.faces[root.faceIndex] + "-1440p.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
        }

        // Loading bar: Nyarch's gradient scrolling inside its rounded box.
        Item {
            id: box
            width: logo.width * 600 / 1063
            height: width * 48 / 600
            anchors.horizontalCenter: parent.horizontalCenter
            y: logo.y + logo.height + logo.height / 13

            Accessible.role: Accessible.ProgressBar
            Accessible.name: "Starting Plasma"

            Item {
                id: track
                anchors.centerIn: parent
                width: parent.width * 584 / 600
                height: parent.height * 32 / 48
                clip: true

                Row {
                    id: strip
                    height: parent.height
                    Repeater {
                        model: 3
                        Image {
                            width: track.width
                            height: track.height
                            source: root.art + "loading-gradient-1440p.png"
                            smooth: true
                        }
                    }
                    NumberAnimation on x {
                        from: -track.width
                        to: 0
                        duration: 2400
                        loops: Animation.Infinite
                        running: root.animate
                    }
                }
            }
            Image {
                anchors.fill: parent
                source: root.art + "password-box-1440p.png"
                smooth: true
            }
        }
    }

    Timer {
        id: faceTimer
        interval: 900
        repeat: true
        running: root.animate
        // Cycle >w< -> OwO -> UwU while loading; ^w^ is kept for "ready".
        onTriggered: root.faceIndex = root.faceIndex === 0 ? 1 : (root.faceIndex === 1 ? 3 : 0)
    }

    OpacityAnimator {
        id: fadeIn
        running: false
        target: content
        from: 0
        to: 1
        duration: Kirigami.Units.veryLongDuration * 2
        easing.type: Easing.InOutQuad
    }
}
