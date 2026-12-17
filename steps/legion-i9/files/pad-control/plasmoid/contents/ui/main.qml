import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    property var st: ({ connected: false })
    readonly property bool connected: st.connected === true
    readonly property bool serviceDown: st.service === "not running"
    readonly property bool xbox: connected && st.mode !== undefined && st.mode !== "native"
    readonly property string batteryText: (connected && st.battery !== null && st.battery !== undefined)
                                          ? st.battery + "%" + (st.charging ? " ⚡" : "") : ""

    Plasmoid.icon: "input-gaming"
    Plasmoid.status: connected ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    toolTipMainText: connected ? st.model : (serviceDown ? "Pad Control isn't running" : "No controller")
    toolTipSubText: connected
        ? (st.connection === "usb" ? "USB" : "Bluetooth") + " · battery " + batteryText
          + "\n" + (xbox ? "Xbox mode" : "DualSense mode") + (st.profile ? " · " + st.profile : "")
        : "Plug it in or press the PS button"

    // --- run commands ------------------------------------------------------
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: function (source, data) {
            if (source === root.statusCmd) {
                try { root.st = JSON.parse(data["stdout"]) } catch (e) { root.st = { connected: false } }
            }
            disconnectSource(source)
        }
        function run(cmd) { connectSource(cmd) }
    }
    readonly property string statusCmd: "padctl status --json"
    function run(cmd) { exec.run(cmd); refreshSoon.restart() }

    Timer {
        interval: root.expanded ? 1000 : 3000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: exec.run(root.statusCmd)
    }
    Timer { id: refreshSoon; interval: 400; onTriggered: exec.run(root.statusCmd) }

    // --- panel icon --------------------------------------------------------
    compactRepresentation: MouseArea {
        id: compact
        Layout.minimumWidth: row.implicitWidth
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        RowLayout {
            id: row
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: "input-gaming"
                Layout.fillHeight: true
                Layout.preferredWidth: height
                opacity: root.connected ? 1.0 : 0.35
                Rectangle {  // small badge: green = DualSense mode, blue = Xbox mode
                    visible: root.connected
                    width: parent.width / 3; height: width; radius: width / 2
                    anchors.right: parent.right; anchors.bottom: parent.bottom
                    color: root.xbox ? "#2e7d32" : "#1565c0"
                    border.color: Kirigami.Theme.backgroundColor; border.width: 1
                }
            }
            PlasmaComponents.Label {
                visible: root.connected && root.batteryText !== ""
                text: root.batteryText
                color: (root.st.battery !== undefined && root.st.battery <= 20 && !root.st.charging)
                       ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }
        }
    }

    // --- popup ---------------------------------------------------------------
    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 14
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Heading {
            level: 3
            text: root.connected ? root.st.model : (root.serviceDown ? "Pad Control isn't running" : "No controller connected")
        }
        PlasmaComponents.Label {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: root.connected
                  ? (root.st.connection === "usb" ? "USB cable" : "Bluetooth") + (root.st.charging ? " · charging" : "")
                  : (root.serviceDown ? "sudo systemctl enable --now pad-control.service" : "Plug it in, or press the PS button.")
        }
        PlasmaComponents.ProgressBar {
            Layout.fillWidth: true
            visible: root.connected && root.st.battery !== null && root.st.battery !== undefined
            from: 0; to: 100; value: root.st.battery || 0
        }
        PlasmaComponents.Label {
            visible: root.connected && root.batteryText !== ""
            text: "Battery " + root.batteryText
        }
        PlasmaComponents.Label {
            visible: !!root.st.profile
            text: "Game profile: " + (root.st.profile || "")
        }

        Kirigami.Separator { Layout.fillWidth: true }
        PlasmaComponents.Label { text: "Games see:" }
        RowLayout {
            Layout.fillWidth: true
            PlasmaComponents.Button {
                Layout.fillWidth: true
                text: "DualSense"
                checkable: true; checked: root.st.wanted_mode === "native" || root.st.wanted_mode === undefined
                onClicked: root.run("padctl mode native")
            }
            PlasmaComponents.Button {
                Layout.fillWidth: true
                text: "Xbox 360"
                checkable: true; checked: root.st.wanted_mode === "xb360"
                onClicked: root.run("padctl mode xb360")
            }
            PlasmaComponents.Button {
                Layout.fillWidth: true
                text: "Xbox Series"
                checkable: true; checked: root.st.wanted_mode === "xbox-series"
                onClicked: root.run("padctl mode xbox-series")
            }
        }

        PlasmaComponents.Label { text: "Lightbar:" }
        RowLayout {
            Layout.fillWidth: true
            Repeater {
                model: [ [0, 80, 255], [255, 0, 0], [0, 255, 60], [160, 0, 255], [255, 40, 160], [255, 255, 255] ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 1.5
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 1.5
                    radius: width / 2
                    color: Qt.rgba(modelData[0] / 255, modelData[1] / 255, modelData[2] / 255, 1)
                    border.color: Kirigami.Theme.textColor; border.width: 1
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.run("padctl lightbar " + modelData[0] + " " + modelData[1] + " " + modelData[2])
                    }
                }
            }
            PlasmaComponents.Button { text: "Battery"; onClicked: root.run("padctl lightbar battery") }
            PlasmaComponents.Button { text: "Off"; onClicked: root.run("padctl lightbar off") }
        }

        PlasmaComponents.Label { text: "Triggers (both):" }
        PlasmaComponents.ComboBox {
            id: trig
            Layout.fillWidth: true
            textRole: "label"; valueRole: "key"
            model: [
                { key: "off", label: "Off" }, { key: "soft", label: "Soft" }, { key: "medium", label: "Medium" },
                { key: "hard", label: "Hard" }, { key: "rigid", label: "Rigid" }, { key: "pistol", label: "Pistol" },
                { key: "rifle", label: "Rifle" }, { key: "bow", label: "Bow" }, { key: "automatic", label: "Automatic gun" },
                { key: "machine-gun", label: "Machine gun" }, { key: "galloping", label: "Galloping" }
            ]
            onActivated: root.run("padctl trigger both " + currentValue)
        }

        Item { Layout.fillHeight: true }
        RowLayout {
            Layout.fillWidth: true
            PlasmaComponents.Button {
                Layout.fillWidth: true
                icon.name: "configure"
                text: "Open Pad Control"
                onClicked: root.run("pad-control")
            }
            PlasmaComponents.Button {
                icon.name: "system-shutdown"
                text: "Turn off"
                enabled: root.connected && root.st.connection === "bluetooth"
                onClicked: root.run("padctl power-off")
            }
        }
    }
}
