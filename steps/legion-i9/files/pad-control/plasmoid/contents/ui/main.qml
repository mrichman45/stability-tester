import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Pad Control: panel widget and full settings app (the menu entry opens this same view in a window).
PlasmoidItem {
    id: root

    property var st: ({ connected: false })
    readonly property var cfg: st.config || ({})
    readonly property bool connected: st.connected === true
    readonly property bool serviceDown: st.service === "not running"
    readonly property bool xbox: connected && st.mode !== undefined && st.mode !== "native"
    readonly property string batteryText: (connected && st.battery !== null && st.battery !== undefined)
                                          ? st.battery + "%" + (st.charging ? " ⚡" : "") : ""

    readonly property var modes: [
        { key: "native", label: "DualSense (real controller)" }, { key: "xb360", label: "Xbox 360" },
        { key: "xbox-series", label: "Xbox Series" }, { key: "xbox-elite", label: "Xbox Elite" } ]
    readonly property var presets: [
        { key: "off", label: "Off" }, { key: "soft", label: "Soft" }, { key: "medium", label: "Medium" },
        { key: "hard", label: "Hard" }, { key: "very-hard", label: "Very hard" }, { key: "rigid", label: "Rigid" },
        { key: "pistol", label: "Pistol (click)" }, { key: "rifle", label: "Rifle (click)" },
        { key: "shotgun", label: "Shotgun (heavy click)" }, { key: "bow", label: "Bow" },
        { key: "automatic", label: "Automatic gun" }, { key: "machine-gun", label: "Machine gun" },
        { key: "galloping", label: "Galloping" }, { key: "pulse", label: "Pulse" },
        { key: "engine", label: "Engine rumble" }, { key: "custom", label: "Custom…" } ]
    readonly property var effects: [
        { key: "feedback", label: "feedback: POSITION(0-9) STRENGTH(1-8)" },
        { key: "weapon", label: "weapon: START(2-7) STOP STRENGTH(1-8)" },
        { key: "bow", label: "bow: START(1-8) STOP STRENGTH SNAP" },
        { key: "galloping", label: "galloping: START STOP FOOT1 FOOT2 FREQ" },
        { key: "machine", label: "machine: START STOP STR_A STR_B FREQ PERIOD" },
        { key: "vibration", label: "vibration: POSITION AMPLITUDE(1-8) FREQ" },
        { key: "feedback-raw", label: "feedback-raw: 10 strengths (0-8)" },
        { key: "vibration-raw", label: "vibration-raw: 10 amplitudes + FREQ" } ]
    readonly property var buttons: [
        { key: "cross", label: "Cross ✕" }, { key: "circle", label: "Circle ○" }, { key: "square", label: "Square □" },
        { key: "triangle", label: "Triangle △" }, { key: "l1", label: "L1" }, { key: "r1", label: "R1" },
        { key: "l2", label: "L2" }, { key: "r2", label: "R2" }, { key: "l3", label: "L3 (stick click)" },
        { key: "r3", label: "R3 (stick click)" }, { key: "create", label: "Create" }, { key: "options", label: "Options" },
        { key: "ps", label: "PS" }, { key: "touchpad", label: "Touchpad click" }, { key: "mute", label: "Mute" },
        { key: "dpad_up", label: "D-pad up" }, { key: "dpad_down", label: "D-pad down" },
        { key: "dpad_left", label: "D-pad left" }, { key: "dpad_right", label: "D-pad right" } ]
    readonly property var gyroActs: [
        { key: "always", label: "Always on" }, { key: "hold_l2", label: "While holding L2" },
        { key: "hold_r2", label: "While holding R2" }, { key: "hold_l1", label: "While holding L1" },
        { key: "hold_r1", label: "While holding R1" }, { key: "touch", label: "While touching the touchpad" },
        { key: "toggle_l3", label: "Toggle with L3" }, { key: "toggle_r3", label: "Toggle with R3" } ]

    // --- helpers ---------------------------------------------------------------
    function get(path, def) {
        var node = root.cfg
        var parts = path.split(".")
        for (var i = 0; i < parts.length; i++) {
            if (node === undefined || node === null || typeof node !== "object" || !(parts[i] in node)) return def
            node = node[parts[i]]
        }
        return node === undefined ? def : node
    }
    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function set(path, value) { run("padctl set " + path + " " + q(JSON.stringify(value))) }
    function indexOfKey(list, key) {
        for (var i = 0; i < list.length; i++) if (list[i].key === key) return i
        return 0
    }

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

    Plasmoid.icon: "input-gaming"
    Plasmoid.status: connected ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    toolTipMainText: connected ? st.model : (serviceDown ? "Pad Control isn't running" : "No controller")
    toolTipSubText: connected
        ? (st.connection === "usb" ? "USB" : "Bluetooth") + " · battery " + batteryText
          + "\n" + (xbox ? "Xbox mode" : "DualSense mode") + (st.profile ? " · " + st.profile : "")
        : "Plug it in or press the PS button"

    // --- panel icon ----------------------------------------------------------------
    compactRepresentation: MouseArea {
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
                Rectangle {  // badge: blue = DualSense mode, green = Xbox mode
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

    // --- full view: tabs -------------------------------------------------------------
    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 30
        Layout.preferredHeight: Kirigami.Units.gridUnit * 32
        Layout.minimumWidth: Kirigami.Units.gridUnit * 24
        Layout.minimumHeight: Kirigami.Units.gridUnit * 20
        spacing: Kirigami.Units.smallSpacing

        // status header
        RowLayout {
            Layout.fillWidth: true
            Kirigami.Icon { source: "input-gaming"; Layout.preferredWidth: Kirigami.Units.iconSizes.medium; Layout.preferredHeight: width; opacity: root.connected ? 1 : 0.4 }
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                Kirigami.Heading {
                    level: 3
                    text: root.connected ? root.st.model : (root.serviceDown ? "Pad Control isn't running" : "No controller connected")
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true; wrapMode: Text.Wrap
                    opacity: 0.8
                    text: root.connected
                          ? (root.st.connection === "usb" ? "USB cable" : "Bluetooth") + (root.batteryText ? " · battery " + root.batteryText : "")
                            + " · " + (root.xbox ? "Xbox mode" : "DualSense mode") + (root.st.profile ? " · profile: " + root.st.profile : "")
                          : (root.serviceDown ? "sudo systemctl enable --now pad-control.service" : "Plug it in, or press the PS button.")
                }
            }
            PlasmaComponents.ToolButton {
                icon.name: "system-shutdown"
                enabled: root.connected && root.st.connection === "bluetooth"
                onClicked: root.run("padctl power-off")
                PlasmaComponents.ToolTip { text: "Turn the controller off" }
            }
        }
        PlasmaComponents.ProgressBar {
            Layout.fillWidth: true
            visible: root.connected && root.st.battery !== null && root.st.battery !== undefined
            from: 0; to: 100; value: root.st.battery || 0
        }
        PlasmaComponents.Label {
            visible: !!root.st.message
            Layout.fillWidth: true; wrapMode: Text.Wrap
            color: Kirigami.Theme.negativeTextColor
            text: root.st.message || ""
        }

        PlasmaComponents.TabBar {
            id: tabs
            Layout.fillWidth: true
            PlasmaComponents.TabButton { text: "Quick" }
            PlasmaComponents.TabButton { text: "Lights" }
            PlasmaComponents.TabButton { text: "Triggers" }
            PlasmaComponents.TabButton { text: "Emulation" }
            PlasmaComponents.TabButton { text: "Remap" }
            PlasmaComponents.TabButton { text: "Profiles" }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: tabs.currentIndex

            // ---------------- Quick
            PlasmaComponents.ScrollView {
                Kirigami.FormLayout {
                    width: parent.width
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Games see:"
                        model: root.modes; textRole: "label"; valueRole: "key"
                        currentIndex: root.indexOfKey(root.modes, root.get("emulation.target", "native"))
                        onActivated: root.run("padctl mode " + currentValue)
                    }
                    PlasmaComponents.Label {
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 20; wrapMode: Text.Wrap; opacity: 0.7
                        text: "Steam games don't need Xbox mode (Steam Input does it). Switch before starting a game."
                    }
                    RowLayout {
                        Kirigami.FormData.label: "Lightbar:"
                        Repeater {
                            model: [ [0, 80, 255], [255, 0, 0], [0, 255, 60], [160, 0, 255], [255, 40, 160], [255, 110, 0], [255, 255, 255] ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 1.4
                                Layout.preferredHeight: Kirigami.Units.gridUnit * 1.4
                                radius: width / 2
                                color: Qt.rgba(modelData[0] / 255, modelData[1] / 255, modelData[2] / 255, 1)
                                border.color: Kirigami.Theme.textColor; border.width: 1
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: root.run("padctl lightbar " + parent.modelData[0] + " " + parent.modelData[1] + " " + parent.modelData[2])
                                }
                            }
                        }
                    }
                    RowLayout {
                        PlasmaComponents.Button { text: "Battery colour"; onClicked: root.run("padctl lightbar battery") }
                        PlasmaComponents.Button { text: "Off"; onClicked: root.run("padctl lightbar off") }
                    }
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Both triggers:"
                        model: root.presets.slice(0, root.presets.length - 1); textRole: "label"; valueRole: "key"
                        currentIndex: root.indexOfKey(root.presets, root.get("triggers.right.mode", "off"))
                        onActivated: root.run("padctl trigger both " + currentValue)
                    }
                    PlasmaComponents.Button {
                        text: "Send all settings again"; icon.name: "view-refresh"
                        onClicked: root.run("padctl reapply")
                    }
                }
            }

            // ---------------- Lights, mic, audio
            PlasmaComponents.ScrollView {
                Kirigami.FormLayout {
                    width: parent.width
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Lightbar:"
                        model: [ { key: "color", label: "Colour" }, { key: "battery", label: "Battery level (green → red)" }, { key: "off", label: "Off" } ]
                        textRole: "label"; valueRole: "key"
                        currentIndex: ["color", "battery", "off"].indexOf(root.get("lightbar.mode", "color"))
                        onActivated: root.set("lightbar.mode", currentValue)
                    }
                    Rectangle {
                        Kirigami.FormData.label: "Colour:"
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 6; Layout.preferredHeight: Kirigami.Units.gridUnit
                        radius: 3
                        color: Qt.rgba(rS.value / 255, gS.value / 255, bS.value / 255, 1)
                        border.color: Kirigami.Theme.textColor; border.width: 1
                    }
                    PlasmaComponents.Slider {
                        id: rS; Kirigami.FormData.label: "Red:"; from: 0; to: 255; stepSize: 1
                        value: root.get("lightbar.color", [0, 80, 255])[0]
                        onPressedChanged: if (!pressed) root.set("lightbar.color", [rS.value, gS.value, bS.value].map(Math.round))
                    }
                    PlasmaComponents.Slider {
                        id: gS; Kirigami.FormData.label: "Green:"; from: 0; to: 255; stepSize: 1
                        value: root.get("lightbar.color", [0, 80, 255])[1]
                        onPressedChanged: if (!pressed) root.set("lightbar.color", [rS.value, gS.value, bS.value].map(Math.round))
                    }
                    PlasmaComponents.Slider {
                        id: bS; Kirigami.FormData.label: "Blue:"; from: 0; to: 255; stepSize: 1
                        value: root.get("lightbar.color", [0, 80, 255])[2]
                        onPressedChanged: if (!pressed) root.set("lightbar.color", [rS.value, gS.value, bS.value].map(Math.round))
                    }
                    PlasmaComponents.Slider {
                        Kirigami.FormData.label: "Brightness:"; from: 0; to: 255; stepSize: 1
                        value: root.get("lightbar.brightness", 255)
                        onPressedChanged: if (!pressed) root.set("lightbar.brightness", Math.round(value))
                    }
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Player lights:"
                        model: ["Off", "Player 1", "Player 2", "Player 3", "Player 4", "Pattern 5", "Pattern 6", "All"]
                        currentIndex: root.get("player_leds", 1)
                        onActivated: root.set("player_leds", currentIndex)
                    }
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Player/mic LED brightness:"
                        model: ["Bright", "Medium", "Dim"]
                        currentIndex: root.get("led_brightness", 0)
                        onActivated: root.set("led_brightness", currentIndex)
                    }
                    Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Microphone and sound" }
                    PlasmaComponents.CheckBox {
                        text: "Controller microphone on"
                        checked: root.get("mic.enabled", true)
                        onClicked: root.set("mic.enabled", checked)
                    }
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Mic LED:"
                        model: [ { key: "off", label: "Off" }, { key: "on", label: "On" }, { key: "pulse", label: "Pulsing" } ]
                        textRole: "label"; valueRole: "key"
                        currentIndex: ["off", "on", "pulse"].indexOf(root.get("mic.led", "off"))
                        onActivated: root.set("mic.led", currentValue)
                    }
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Sound goes to:"
                        model: [ { key: "internal", label: "Controller speaker" }, { key: "headphone", label: "Headphone jack" }, { key: "both", label: "Both" } ]
                        textRole: "label"; valueRole: "key"
                        currentIndex: ["internal", "headphone", "both"].indexOf(root.get("audio.speaker", "internal"))
                        onActivated: root.set("audio.speaker", currentValue)
                    }
                    PlasmaComponents.Slider {
                        Kirigami.FormData.label: "Volume:"; from: 0; to: 255; stepSize: 1
                        value: root.get("audio.volume", 200)
                        onPressedChanged: if (!pressed) root.set("audio.volume", Math.round(value))
                    }
                    PlasmaComponents.SpinBox {
                        Kirigami.FormData.label: "Warn at battery %:"; from: 0; to: 50
                        value: root.get("low_battery", 20)
                        onValueModified: root.set("low_battery", value)
                    }
                }
            }

            // ---------------- Triggers
            PlasmaComponents.ScrollView {
                ColumnLayout {
                    width: parent.width
                    PlasmaComponents.Label {
                        Layout.fillWidth: true; wrapMode: Text.Wrap; opacity: 0.7
                        text: "Effects stay on until a game sets its own. Game profiles can use different ones per game."
                    }
                    Repeater {
                        model: [ { side: "left", label: "L2 (left) trigger" }, { side: "right", label: "R2 (right) trigger" } ]
                        delegate: Kirigami.FormLayout {
                            id: trigForm
                            required property var modelData
                            Layout.fillWidth: true
                            Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: trigForm.modelData.label }
                            PlasmaComponents.ComboBox {
                                id: presetBox
                                Kirigami.FormData.label: "Effect:"
                                model: root.presets; textRole: "label"; valueRole: "key"
                                currentIndex: root.indexOfKey(root.presets, root.get("triggers." + trigForm.modelData.side + ".mode", "off"))
                                onActivated: {
                                    if (currentValue === "custom")
                                        root.set("triggers." + trigForm.modelData.side, { mode: "custom", effect: effBox.currentValue, params: paramsField.values() })
                                    else
                                        root.set("triggers." + trigForm.modelData.side, { mode: currentValue })
                                }
                            }
                            PlasmaComponents.ComboBox {
                                id: effBox
                                visible: presetBox.currentValue === "custom"
                                Kirigami.FormData.label: "Custom effect:"
                                model: root.effects; textRole: "label"; valueRole: "key"
                                currentIndex: root.indexOfKey(root.effects, root.get("triggers." + trigForm.modelData.side + ".effect", "feedback"))
                                onActivated: root.set("triggers." + trigForm.modelData.side, { mode: "custom", effect: currentValue, params: paramsField.values() })
                            }
                            PlasmaComponents.TextField {
                                id: paramsField
                                visible: presetBox.currentValue === "custom"
                                Kirigami.FormData.label: "Values:"
                                placeholderText: "e.g. 2 6 8"
                                text: (root.get("triggers." + trigForm.modelData.side + ".params", []) || []).join(" ")
                                function values() { return text.split(/\s+/).filter(function (x) { return x !== "" && !isNaN(x) }).map(Number) }
                                onEditingFinished: root.set("triggers." + trigForm.modelData.side, { mode: "custom", effect: effBox.currentValue, params: values() })
                            }
                            PlasmaComponents.Button {
                                text: "Try it now"
                                onClicked: root.run("padctl test-trigger " + trigForm.modelData.side)
                            }
                        }
                    }
                    Kirigami.FormLayout {
                        Layout.fillWidth: true
                        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Strength (0 = full, 7 = weakest)" }
                        PlasmaComponents.SpinBox {
                            Kirigami.FormData.label: "Rumble weaker by:"; from: 0; to: 7
                            value: root.get("attenuation.rumble", 0)
                            onValueModified: root.set("attenuation.rumble", value)
                        }
                        PlasmaComponents.SpinBox {
                            Kirigami.FormData.label: "Trigger vibration weaker by:"; from: 0; to: 7
                            value: root.get("attenuation.trigger", 0)
                            onValueModified: root.set("attenuation.trigger", value)
                        }
                    }
                }
            }

            // ---------------- Emulation: sticks, triggers, gyro, touchpad
            PlasmaComponents.ScrollView {
                Kirigami.FormLayout {
                    width: parent.width
                    PlasmaComponents.Label {
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 20; wrapMode: Text.Wrap; opacity: 0.7
                        text: "These apply in Xbox modes. Values are percentages."
                    }
                    Repeater {
                        model: ["left", "right"]
                        delegate: ColumnLayout {
                            id: stickCol
                            required property string modelData
                            Kirigami.FormData.label: (modelData === "left" ? "Left" : "Right") + " stick:"
                            RowLayout {
                                PlasmaComponents.Label { text: "Deadzone" }
                                PlasmaComponents.SpinBox {
                                    from: 0; to: 50
                                    value: Math.round(root.get("emulation.sticks." + stickCol.modelData + ".deadzone", 0.06) * 100)
                                    onValueModified: root.set("emulation.sticks." + stickCol.modelData + ".deadzone", value / 100)
                                }
                                PlasmaComponents.Label { text: "Outer" }
                                PlasmaComponents.SpinBox {
                                    from: 50; to: 100
                                    value: Math.round(root.get("emulation.sticks." + stickCol.modelData + ".outer", 1.0) * 100)
                                    onValueModified: root.set("emulation.sticks." + stickCol.modelData + ".outer", value / 100)
                                }
                            }
                            RowLayout {
                                PlasmaComponents.Label { text: "Curve (100 = linear)" }
                                PlasmaComponents.SpinBox {
                                    from: 30; to: 300; stepSize: 10
                                    value: Math.round(root.get("emulation.sticks." + stickCol.modelData + ".curve", 1.0) * 100)
                                    onValueModified: root.set("emulation.sticks." + stickCol.modelData + ".curve", value / 100)
                                }
                                PlasmaComponents.CheckBox {
                                    text: "Invert up/down"
                                    checked: root.get("emulation.sticks." + stickCol.modelData + ".invert_y", false)
                                    onClicked: root.set("emulation.sticks." + stickCol.modelData + ".invert_y", checked)
                                }
                            }
                        }
                    }
                    PlasmaComponents.SpinBox {
                        Kirigami.FormData.label: "Trigger deadzone:"; from: 0; to: 50
                        value: Math.round(root.get("emulation.trigger_deadzone", 0) * 100)
                        onValueModified: root.set("emulation.trigger_deadzone", value / 100)
                    }
                    PlasmaComponents.CheckBox {
                        text: "Hair triggers (any press = full press)"
                        checked: root.get("emulation.digital_triggers", false)
                        onClicked: root.set("emulation.digital_triggers", checked)
                    }
                    Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Gyro aiming" }
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Gyro:"
                        model: [ { key: "off", label: "Off" }, { key: "right_stick", label: "Acts as the right stick" }, { key: "mouse", label: "Moves the mouse" } ]
                        textRole: "label"; valueRole: "key"
                        currentIndex: ["off", "right_stick", "mouse"].indexOf(root.get("emulation.gyro.mode", "off"))
                        onActivated: root.set("emulation.gyro.mode", currentValue)
                    }
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Active:"
                        model: root.gyroActs; textRole: "label"; valueRole: "key"
                        currentIndex: root.indexOfKey(root.gyroActs, root.get("emulation.gyro.activation", "always"))
                        onActivated: root.set("emulation.gyro.activation", currentValue)
                    }
                    PlasmaComponents.SpinBox {
                        Kirigami.FormData.label: "Sensitivity left/right (×10):"; from: 1; to: 100
                        value: Math.round(root.get("emulation.gyro.sens_x", 1.5) * 10)
                        onValueModified: root.set("emulation.gyro.sens_x", value / 10)
                    }
                    PlasmaComponents.SpinBox {
                        Kirigami.FormData.label: "Sensitivity up/down (×10):"; from: 1; to: 100
                        value: Math.round(root.get("emulation.gyro.sens_y", 1.5) * 10)
                        onValueModified: root.set("emulation.gyro.sens_y", value / 10)
                    }
                    PlasmaComponents.SpinBox {
                        Kirigami.FormData.label: "Ignore below (°/s ×10):"; from: 0; to: 50
                        value: Math.round(root.get("emulation.gyro.deadzone", 0.6) * 10)
                        onValueModified: root.set("emulation.gyro.deadzone", value / 10)
                    }
                    RowLayout {
                        PlasmaComponents.CheckBox {
                            text: "Invert left/right"
                            checked: root.get("emulation.gyro.invert_x", false)
                            onClicked: root.set("emulation.gyro.invert_x", checked)
                        }
                        PlasmaComponents.CheckBox {
                            text: "Invert up/down"
                            checked: root.get("emulation.gyro.invert_y", false)
                            onClicked: root.set("emulation.gyro.invert_y", checked)
                        }
                    }
                    Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Touchpad" }
                    PlasmaComponents.ComboBox {
                        Kirigami.FormData.label: "Touchpad:"
                        model: [ { key: "off", label: "Click = Back/View only" }, { key: "mouse", label: "Also moves the mouse" } ]
                        textRole: "label"; valueRole: "key"
                        currentIndex: ["off", "mouse"].indexOf(root.get("emulation.touchpad", "off"))
                        onActivated: root.set("emulation.touchpad", currentValue)
                    }
                }
            }

            // ---------------- Remap and turbo
            PlasmaComponents.ScrollView {
                ColumnLayout {
                    width: parent.width
                    PlasmaComponents.Label {
                        Layout.fillWidth: true; wrapMode: Text.Wrap; opacity: 0.7
                        text: "Xbox modes only. Each button can act as another button, or nothing. Tick Turbo to repeat while held."
                    }
                    GridLayout {
                        columns: 3
                        Layout.fillWidth: true
                        PlasmaComponents.Label { text: "<b>Button</b>" }
                        PlasmaComponents.Label { text: "<b>Acts as</b>" }
                        PlasmaComponents.Label { text: "<b>Turbo</b>" }
                        Repeater {
                            model: root.buttons
                            delegate: PlasmaComponents.Label {
                                required property var modelData
                                required property int index
                                Layout.row: index + 1; Layout.column: 0
                                text: modelData.label
                            }
                        }
                        Repeater {
                            model: root.buttons
                            delegate: PlasmaComponents.ComboBox {
                                id: remapBox
                                required property var modelData
                                required property int index
                                readonly property var dests: root.buttons.concat([{ key: "none", label: "Nothing (off)" }])
                                Layout.row: index + 1; Layout.column: 1
                                Layout.fillWidth: true
                                model: dests; textRole: "label"; valueRole: "key"
                                currentIndex: root.indexOfKey(dests, (root.get("emulation.remap", {}) || {})[modelData.key] || modelData.key)
                                onActivated: {
                                    var m = Object.assign({}, root.get("emulation.remap", {}) || {})
                                    if (currentValue === remapBox.modelData.key) delete m[remapBox.modelData.key]
                                    else m[remapBox.modelData.key] = currentValue
                                    root.set("emulation.remap", m)
                                }
                            }
                        }
                        Repeater {
                            model: root.buttons
                            delegate: PlasmaComponents.CheckBox {
                                id: turboBox
                                required property var modelData
                                required property int index
                                Layout.row: index + 1; Layout.column: 2
                                checked: (root.get("emulation.turbo", []) || []).indexOf(modelData.key) >= 0
                                onClicked: {
                                    var t = (root.get("emulation.turbo", []) || []).filter(function (k) { return k !== turboBox.modelData.key })
                                    if (checked) t.push(turboBox.modelData.key)
                                    root.set("emulation.turbo", t)
                                }
                            }
                        }
                    }
                    RowLayout {
                        PlasmaComponents.Label { text: "Turbo presses per second:" }
                        PlasmaComponents.SpinBox {
                            from: 2; to: 30
                            value: root.get("emulation.turbo_rate", 12)
                            onValueModified: root.set("emulation.turbo_rate", value)
                        }
                        PlasmaComponents.Button {
                            text: "Clear all remaps"
                            onClicked: { root.set("emulation.remap", {}); root.set("emulation.turbo", []) }
                        }
                    }
                }
            }

            // ---------------- Game profiles
            ColumnLayout {
                PlasmaComponents.Label {
                    Layout.fillWidth: true; wrapMode: Text.Wrap; opacity: 0.7
                    text: "A profile saves the current lights, triggers, sound and emulation settings and switches to them while that game runs. Set things up for the game first, then save."
                }
                PlasmaComponents.ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    ListView {
                        id: plist
                        model: root.st.profiles || []
                        delegate: PlasmaComponents.ItemDelegate {
                            required property var modelData
                            required property int index
                            width: ListView.view.width
                            highlighted: ListView.isCurrentItem
                            text: modelData.name + "  —  " + (modelData.match.steam_appid ? "Steam " + modelData.match.steam_appid : modelData.match.exe)
                            onClicked: plist.currentIndex = index
                        }
                    }
                }
                RowLayout {
                    PlasmaComponents.Button {
                        text: "Update with current settings"
                        enabled: plist.currentIndex >= 0 && (root.st.profiles || []).length > plist.currentIndex
                        onClicked: root.run("padctl profile update " + root.q(root.st.profiles[plist.currentIndex].name))
                    }
                    PlasmaComponents.Button {
                        text: "Delete"
                        enabled: plist.currentIndex >= 0 && (root.st.profiles || []).length > plist.currentIndex
                        onClicked: root.run("padctl profile delete " + root.q(root.st.profiles[plist.currentIndex].name))
                    }
                }
                Kirigami.Separator { Layout.fillWidth: true }
                PlasmaComponents.Label { text: "<b>New profile</b>" }
                PlasmaComponents.ComboBox {
                    id: gameBox
                    Layout.fillWidth: true
                    editable: true
                    model: ((root.st.running || {}).steam || []).map(function (a) { return "steam:" + a })
                           .concat((root.st.running || {}).exe || [])
                    PlasmaComponents.ToolTip { text: "Running games are listed. Or type steam:APPID or the game's .exe name." }
                }
                RowLayout {
                    PlasmaComponents.TextField { id: pname; Layout.fillWidth: true; placeholderText: "Profile name" }
                    PlasmaComponents.Button {
                        text: "Save current settings"
                        enabled: pname.text.trim() !== "" && gameBox.editText.trim() !== ""
                        onClicked: {
                            root.run("padctl profile add " + root.q(pname.text.trim()) + " " + root.q(gameBox.editText.trim()))
                            pname.text = ""
                        }
                    }
                }
            }
        }
    }
}
