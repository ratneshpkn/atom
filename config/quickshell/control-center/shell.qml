import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    // Design tokens are rendered to ~/.config/atom/theme/active/quickshell.json
    property var themeTokens: ({})
    readonly property color colBg:          themeTokens.bg || "#00000000"
    readonly property color colSurface:     themeTokens.surface || "#00000000"
    readonly property color colSurfaceHov:  themeTokens.surfaceHov || "#00000000"
    readonly property color colBorder:      themeTokens.border || "#00000000"
    readonly property color colAccent:      themeTokens.accent || "#00000000"
    readonly property color colAccentLight: themeTokens.accentLight || "#00000000"
    readonly property color colAccentTint:  themeTokens.accentTint || "#00000000"
    readonly property color colAccentEdge:  themeTokens.accentEdge || "#00000000"
    readonly property color colText:        themeTokens.text || "#00000000"
    readonly property color colMuted:       themeTokens.muted || "#00000000"
    readonly property color colSuccess:       themeTokens.success || "#00000000"
    readonly property color colWarning:      themeTokens.warning || "#00000000"
    readonly property color colInfo:        themeTokens.info || "#00000000"
    readonly property color colSuccessTint:   themeTokens.successTint || "#00000000"
    readonly property color colWarningTint:  themeTokens.warningTint || "#00000000"
    readonly property color colInfoTint:    themeTokens.infoTint || "#00000000"
    readonly property color colErrorTint:   themeTokens.errorTint || "#00000000"
    readonly property color colAccentSoft:       themeTokens.accentSoft || "#00000000"
    readonly property color colAccentMid:   themeTokens.accentMid || "#00000000"
    readonly property color colAccentAlt:  themeTokens.accentAlt || "#00000000"
    readonly property color colSliderTrack: themeTokens.sliderTrack || "#00000000"

    FileView {
        id: themeTokensFile
        path: (Quickshell.env("HOME") || "") + "/.config/atom/theme/active/quickshell.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.themeTokens = JSON.parse(text());
            } catch (e) {
                console.warn("Failed to parse Quickshell theme tokens:", e);
            }
        }
    }

    // State
    property var monitors: []
    property bool brightnessLoading: false
    property string brightnessError: ""

    property int audioVolume: 0
    property bool audioMuted: false
    property string audioActiveSink: ""
    property var audioSinks: []

    property bool wifiEnabled: false
    property string wifiSsid: ""
    property int wifiSignal: 0
    property var wifiNetworks: []
    property bool wifiLoading: false

    property bool btPowered: false
    property string btConnectedName: ""
    property var btDevices: []

    property string powerProfile: "balanced"
    property bool keepAwake: false

    // Which inline drawer is expanded: "", "wifi", "bluetooth", "audio"
    property string expandedDrawer: ""
    property bool statusLoading: false

    function focusedScreen() {
        const focused = Hyprland.focusedMonitor;
        if (focused) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === focused.name)
                    return Quickshell.screens[i];
            }
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    function refreshAll() {
        statusLoading = true;
        statusProc.exec(["custom-control-center", "status"]);
        brightnessLoading = true;
        brightnessError = "";
        brightnessDiscovery.exec(["custom-brightness", "list"]);
        if (expandedDrawer === "wifi")
            loadWifiList(false);
    }

    function refreshStatus() {
        statusLoading = true;
        statusProc.exec(["custom-control-center", "status"]);
    }

    function loadWifiList(rescan) {
        wifiLoading = true;
        wifiListProc.exec(["custom-control-center", rescan ? "wifi-scan" : "wifi-list"]);
    }

    function runAction(args, refreshAfter) {
        actionProc.refreshAfter = refreshAfter === undefined ? true : refreshAfter;
        actionProc.exec(["custom-control-center"].concat(args));
    }

    function toggleDrawer(name) {
        if (expandedDrawer === name) {
            expandedDrawer = "";
        } else {
            expandedDrawer = name;
            if (name === "wifi" && wifiEnabled)
                loadWifiList(false);
        }
    }

    function showPanel(section) {
        const targetScreen = focusedScreen();
        if (targetScreen)
            panel.screen = targetScreen;
        if (section && section.length > 0)
            expandedDrawer = (section === "brightness" ? "" : section);
        panel.visible = true;
        focusGrabTimer.restart();
        refreshAll();
    }

    function hidePanel() {
        focusGrabTimer.stop();
        focusGrab.active = false;
        panel.visible = false;
    }

    function togglePanel(section) {
        if (panel.visible) {
            if (section && section.length > 0 && section !== "brightness" && expandedDrawer !== section) {
                toggleDrawer(section);
            } else {
                hidePanel();
            }
        } else {
            showPanel(section || "");
        }
    }

    function wifiIconFor(sig, enabled) {
        if (!enabled) return "󰤮";
        if (sig >= 75) return "󰤨";
        if (sig >= 50) return "󰤥";
        if (sig >= 25) return "󰤢";
        return "󰤟";
    }

    function volumeIcon() {
        if (audioMuted || audioVolume === 0) return "";
        if (audioVolume < 35) return "";
        if (audioVolume < 70) return "";
        return "";
    }

    function powerIcon() {
        if (powerProfile === "performance") return "󰓅";
        if (powerProfile === "power-saver") return "󰌪";
        return "󰾅";
    }

    function powerLabel() {
        if (powerProfile === "performance") return "Performance";
        if (powerProfile === "power-saver") return "Power Saver";
        return "Balanced";
    }

    IpcHandler {
        target: "controlCenter"

        function toggle(): void { root.togglePanel(""); }
        function openSection(section: string): void { root.togglePanel(section); }
        function show(): void { root.showPanel(""); }
        function hide(): void { root.hidePanel(); }
    }

    // Backend processes
    Process {
        id: statusProc
        stdout: StdioCollector { id: statusOut }
        onExited: (exitCode, exitStatus) => {
            root.statusLoading = false;
            if (exitCode !== 0) return;
            try {
                const data = JSON.parse(statusOut.text);
                if (data.audio) {
                    root.audioVolume = data.audio.volume || 0;
                    root.audioMuted = !!data.audio.muted;
                    root.audioActiveSink = data.audio.activeName || "";
                    root.audioSinks = data.audio.sinks || [];
                }
                if (data.wifi) {
                    root.wifiEnabled = !!data.wifi.enabled;
                    root.wifiSsid = data.wifi.ssid || "";
                    root.wifiSignal = data.wifi.signal || 0;
                }
                if (data.bluetooth) {
                    root.btPowered = !!data.bluetooth.powered;
                    root.btConnectedName = data.bluetooth.connectedName || "";
                    root.btDevices = data.bluetooth.devices || [];
                }
                if (data.power) {
                    root.powerProfile = data.power.profile || "balanced";
                    root.keepAwake = !!data.power.keepAwake;
                }
            } catch (e) {}
        }
    }

    Process {
        id: wifiListProc
        stdout: StdioCollector { id: wifiListOut }
        onExited: (exitCode, exitStatus) => {
            root.wifiLoading = false;
            if (exitCode !== 0) return;
            try {
                const list = JSON.parse(wifiListOut.text);
                root.wifiNetworks = Array.isArray(list) ? list : [];
            } catch (e) {
                root.wifiNetworks = [];
            }
        }
    }

    Process {
        id: actionProc
        property bool refreshAfter: true
        onExited: (exitCode, exitStatus) => {
            if (refreshAfter) {
                root.refreshStatus();
                if (root.expandedDrawer === "wifi" && root.wifiEnabled)
                    root.loadWifiList(false);
            }
        }
    }

    Process {
        id: volumeWriter
        property int pendingVol: -1
        onExited: (exitCode, exitStatus) => {
            if (pendingVol >= 0) {
                const v = pendingVol;
                pendingVol = -1;
                exec(["custom-control-center", "set-volume", v.toString()]);
            }
        }
    }

    Timer {
        id: volDebounce
        interval: 60
        repeat: false
        property int targetVol: 0
        onTriggered: {
            if (volumeWriter.running) {
                volumeWriter.pendingVol = targetVol;
            } else {
                volumeWriter.exec(["custom-control-center", "set-volume", targetVol.toString()]);
            }
        }
    }

    Process {
        id: tuiLauncher
    }

    Process {
        id: brightnessDiscovery
        stdout: StdioCollector { id: discoveryOutput }
        stderr: StdioCollector { id: discoveryErrors }

        onExited: (exitCode, exitStatus) => {
            root.brightnessLoading = false;
            if (exitCode !== 0) {
                root.monitors = [];
                root.brightnessError = discoveryErrors.text.trim() || "Could not discover displays";
                return;
            }
            try {
                const parsed = JSON.parse(discoveryOutput.text);
                if (!Array.isArray(parsed))
                    throw new Error("invalid monitor list");
                root.monitors = parsed;
            } catch (error) {
                root.monitors = [];
                root.brightnessError = "Could not read display information";
            }
        }
    }

    Timer {
        id: focusGrabTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (panel.visible)
                focusGrab.active = true;
        }
    }

    HyprlandFocusGrab {
        id: focusGrab
        windows: [panel]
        onCleared: root.hidePanel()
    }

    PanelWindow {
        id: panel
        visible: false
        color: "transparent"
        WlrLayershell.namespace: "atom-control-center"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            right: true
        }
        margins {
            top: 34
            right: 10
        }
        implicitWidth: 400
        implicitHeight: Math.min(contentCol.implicitHeight + 36,
            panel.screen ? panel.screen.height * 0.82 : 760)

        Shortcut {
            sequence: "Escape"
            onActivated: root.hidePanel()
        }

        // Reusable quick-toggle tile component
        component QuickTile: Rectangle {
            id: tile
            property string icon: ""
            property string title: ""
            property string subtitle: ""
            property bool active: false
            property bool expandable: false
            property bool expanded: false
            property color activeAccent: root.colAccent
            property color activeTint: root.colAccentTint
            signal toggled()
            signal expandClicked()

            Layout.fillWidth: true
            height: 58
            radius: 6
            color: active ? tile.activeTint : (tileHover.containsMouse ? root.colSurfaceHov : root.colSurface)
            border.width: 1
            border.color: (expanded || active) ? root.colAccentEdge : root.colBorder

            Behavior on color { ColorAnimation { duration: 120 } }
            Behavior on border.color { ColorAnimation { duration: 120 } }

            MouseArea {
                id: tileHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tile.toggled()
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: expandable ? 6 : 12
                spacing: 10

                Text {
                    text: tile.icon
                    color: tile.active ? tile.activeAccent : root.colMuted
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 17
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: tile.title
                        color: root.colText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: tile.subtitle
                        color: root.colMuted
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    visible: tile.expandable
                    width: 28
                    height: 36
                    radius: 6
                    color: expMouse.containsMouse ? root.colSurfaceHov : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: tile.expanded ? "▾" : "▸"
                        color: tile.expanded ? root.colAccentLight : root.colMuted
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: expMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tile.expandClicked()
                    }
                }
            }
        }

        // Outer glass frame (8px radius)
        Rectangle {
            anchors.fill: parent
            radius: 8
            color: root.colBg
            border.width: 1
            border.color: root.colBorder
            clip: true

            // Signature accent top hairline
            Rectangle {
                width: 64
                height: 2
                radius: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: root.colAccent }
                    GradientStop { position: 0.55; color: root.colAccentMid }
                    GradientStop { position: 1.0; color: root.colAccentAlt }
                }
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: 0.95
            }

            Flickable {
                anchors.fill: parent
                anchors.margins: 16
                contentWidth: width
                contentHeight: contentCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: contentCol
                    width: parent.width
                    spacing: 12

                    // Header
                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: "Control Center"
                            color: root.colText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }

                        Item { Layout.fillWidth: true }

                        BusyIndicator {
                            visible: root.statusLoading || root.brightnessLoading || root.wifiLoading
                            running: visible
                            implicitWidth: 16
                            implicitHeight: 16
                        }
                    }

                    // 2x2 Quick Toggle Grid
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8

                        QuickTile {
                            icon: root.wifiIconFor(root.wifiSignal, root.wifiEnabled)
                            title: "Wi-Fi"
                            subtitle: !root.wifiEnabled ? "Off" : (root.wifiSsid.length > 0 ? root.wifiSsid : "Not connected")
                            active: root.wifiEnabled
                            expandable: true
                            expanded: root.expandedDrawer === "wifi"
                            onToggled: root.runAction(["wifi-toggle"])
                            onExpandClicked: root.toggleDrawer("wifi")
                        }

                        QuickTile {
                            icon: root.btPowered ? (root.btConnectedName.length > 0 ? "󰂱" : "") : "󰂲"
                            title: "Bluetooth"
                            subtitle: !root.btPowered ? "Off" : (root.btConnectedName.length > 0 ? root.btConnectedName : "On")
                            active: root.btPowered
                            activeAccent: root.colInfo
                            activeTint: root.colInfoTint
                            expandable: true
                            expanded: root.expandedDrawer === "bluetooth"
                            onToggled: root.runAction(["bt-toggle"])
                            onExpandClicked: root.toggleDrawer("bluetooth")
                        }

                        QuickTile {
                            icon: root.powerIcon()
                            title: "Power"
                            subtitle: root.powerLabel()
                            active: root.powerProfile === "performance"
                            activeAccent: root.powerProfile === "power-saver" ? root.colSuccess : root.colAccent
                            activeTint: root.powerProfile === "power-saver" ? root.colSuccessTint : root.colAccentTint
                            onToggled: root.runAction(["power-cycle"])
                        }

                        QuickTile {
                            icon: "󰒲"
                            title: "Keep Awake"
                            subtitle: root.keepAwake ? "Lid sleep off" : "Default"
                            active: root.keepAwake
                            activeAccent: root.colWarning
                            activeTint: root.colWarningTint
                            onToggled: root.runAction(["keep-awake-toggle"])
                        }
                    }

                    // Inline Wi-Fi Drawer
                    Rectangle {
                        visible: root.expandedDrawer === "wifi"
                        Layout.fillWidth: true
                        implicitHeight: wifiCol.implicitHeight + 20
                        radius: 6
                        color: root.colSurface
                        border.width: 1
                        border.color: root.colBorder

                        ColumnLayout {
                            id: wifiCol
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "Wi-Fi Networks"
                                    color: root.colMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    width: rescanTxt.implicitWidth + 14
                                    height: 24
                                    radius: 6
                                    color: rescanMouse.containsMouse ? root.colSurfaceHov : "transparent"
                                    border.width: 1
                                    border.color: root.colBorder

                                    Text {
                                        id: rescanTxt
                                        anchors.centerIn: parent
                                        text: root.wifiLoading ? "Scanning..." : "󰑓 Rescan"
                                        color: root.colText
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                    }

                                    MouseArea {
                                        id: rescanMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.loadWifiList(true)
                                    }
                                }
                            }

                            Text {
                                visible: !root.wifiEnabled
                                text: "Turn Wi-Fi on to scan for networks"
                                color: root.colMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }

                            Repeater {
                                model: root.wifiEnabled ? root.wifiNetworks : []

                                Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: 34
                                    radius: 6
                                    color: modelData.active ? root.colSuccessTint : (netMouse.containsMouse ? root.colSurfaceHov : "transparent")
                                    border.width: modelData.active ? 1 : 0
                                    border.color: root.colAccentEdge

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Text {
                                            text: root.wifiIconFor(modelData.signal, true)
                                            color: modelData.active ? root.colAccentLight : root.colMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 14
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.ssid
                                            color: root.colText
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: modelData.secured
                                            text: "󰌾"
                                            color: root.colMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                        }

                                        Text {
                                            text: modelData.active ? "Connected" : (modelData.signal + "%")
                                            color: modelData.active ? root.colSuccess : root.colMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                        }
                                    }

                                    MouseArea {
                                        id: netMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.active) {
                                                root.runAction(["wifi-disconnect", modelData.ssid]);
                                            } else if (modelData.saved || !modelData.secured) {
                                                root.runAction(["wifi-connect", modelData.ssid]);
                                            } else {
                                                root.hidePanel();
                                                tuiLauncher.exec(["custom-control-center", "wifi-connect-password", modelData.ssid]);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Inline Bluetooth Drawer
                    Rectangle {
                        visible: root.expandedDrawer === "bluetooth"
                        Layout.fillWidth: true
                        implicitHeight: btCol.implicitHeight + 20
                        radius: 6
                        color: root.colSurface
                        border.width: 1
                        border.color: root.colBorder

                        ColumnLayout {
                            id: btCol
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "Paired Devices"
                                    color: root.colMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    width: pairTxt.implicitWidth + 14
                                    height: 24
                                    radius: 6
                                    color: pairMouse.containsMouse ? root.colSurfaceHov : "transparent"
                                    border.width: 1
                                    border.color: root.colBorder

                                    Text {
                                        id: pairTxt
                                        anchors.centerIn: parent
                                        text: " Pair new"
                                        color: root.colText
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                    }

                                    MouseArea {
                                        id: pairMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.hidePanel();
                                            tuiLauncher.exec(["custom-launch-bluetooth"]);
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: !root.btPowered || root.btDevices.length === 0
                                text: !root.btPowered ? "Bluetooth is turned off" : "No paired devices yet"
                                color: root.colMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }

                            Repeater {
                                model: root.btPowered ? root.btDevices : []

                                Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: 34
                                    radius: 6
                                    color: modelData.connected ? root.colInfoTint : (btMouse.containsMouse ? root.colSurfaceHov : "transparent")
                                    border.width: modelData.connected ? 1 : 0
                                    border.color: root.colAccentEdge

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Text {
                                            text: modelData.connected ? "󰂱" : ""
                                            color: modelData.connected ? root.colInfo : root.colMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 14
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            color: root.colText
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: modelData.connected ? "Connected" : "Connect"
                                            color: modelData.connected ? root.colSuccess : root.colMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                        }
                                    }

                                    MouseArea {
                                        id: btMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.runAction([modelData.connected ? "bt-disconnect" : "bt-connect", modelData.mac])
                                    }
                                }
                            }
                        }
                    }

                    // Audio Card (Volume Slider + Sink Picker)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: audioCol.implicitHeight + 20
                        radius: 6
                        color: root.colSurface
                        border.width: 1
                        border.color: root.colBorder

                        ColumnLayout {
                            id: audioCol
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    width: 28
                                    height: 28
                                    radius: 6
                                    color: muteMouse.containsMouse ? root.colSurfaceHov : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.volumeIcon()
                                        color: root.audioMuted ? root.colMuted : root.colAccentLight
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 15
                                    }

                                    MouseArea {
                                        id: muteMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.runAction(["toggle-mute"])
                                    }
                                }

                                Slider {
                                    id: volSlider
                                    Layout.fillWidth: true
                                    from: 0
                                    to: 100
                                    stepSize: 1
                                    value: root.audioVolume
                                    onMoved: {
                                        root.audioVolume = Math.round(value);
                                        volDebounce.targetVol = Math.round(value);
                                        volDebounce.restart();
                                    }

                                    background: Rectangle {
                                        x: volSlider.leftPadding
                                        y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                                        width: volSlider.availableWidth
                                        height: 4
                                        radius: 2
                                        color: root.colSliderTrack

                                        Rectangle {
                                            width: volSlider.visualPosition * parent.width
                                            height: parent.height
                                            radius: 2
                                            color: root.colMuted
                                            gradient: root.audioMuted ? null : velvetGrad
                                        }
                                        Gradient {
                                            id: velvetGrad
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: root.colAccent }
                                            GradientStop { position: 0.55; color: root.colAccentMid }
                                            GradientStop { position: 1.0; color: root.colAccentAlt }
                                        }
                                    }

                                    handle: Rectangle {
                                        x: volSlider.leftPadding + volSlider.visualPosition * (volSlider.availableWidth - width)
                                        y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                                        implicitWidth: 14
                                        implicitHeight: 14
                                        radius: 7
                                        color: volSlider.pressed ? root.colAccentLight : root.colText
                                    }
                                }

                                Text {
                                    text: root.audioVolume + "%"
                                    color: root.colMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    Layout.minimumWidth: 34
                                    horizontalAlignment: Text.AlignRight
                                }

                                Rectangle {
                                    width: 26
                                    height: 26
                                    radius: 6
                                    color: sinkExpMouse.containsMouse ? root.colSurfaceHov : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.expandedDrawer === "audio" ? "▾" : "▸"
                                        color: root.expandedDrawer === "audio" ? root.colAccentLight : root.colMuted
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                    }

                                    MouseArea {
                                        id: sinkExpMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleDrawer("audio")
                                    }
                                }
                            }

                            // Active sink subtitle when collapsed
                            Text {
                                visible: root.expandedDrawer !== "audio" && root.audioActiveSink.length > 0
                                Layout.fillWidth: true
                                Layout.leftMargin: 4
                                text: root.audioActiveSink
                                color: root.colMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }

                            // Expanded Output Sink Switcher
                            ColumnLayout {
                                visible: root.expandedDrawer === "audio"
                                Layout.fillWidth: true
                                spacing: 4

                                Repeater {
                                    model: root.audioSinks

                                    Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        height: 32
                                        radius: 6
                                        color: modelData.active ? root.colAccentTint : (sinkRowMouse.containsMouse ? root.colSurfaceHov : "transparent")
                                        border.width: modelData.active ? 1 : 0
                                        border.color: root.colAccentEdge

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            spacing: 8

                                            Text {
                                                text: modelData.active ? "●" : "○"
                                                color: modelData.active ? root.colAccentLight : root.colMuted
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.name
                                                color: root.colText
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: sinkRowMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.runAction(["set-sink", modelData.id.toString()])
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Display Brightness Card (multi-monitor custom-brightness)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: brightCol.implicitHeight + 20
                        radius: 6
                        color: root.colSurface
                        border.width: 1
                        border.color: root.colBorder

                        ColumnLayout {
                            id: brightCol
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "󰃠"
                                    color: root.colWarning
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                }

                                Text {
                                    text: "Displays"
                                    color: root.colMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                            }

                            Text {
                                visible: root.brightnessError !== ""
                                Layout.fillWidth: true
                                text: root.brightnessError
                                color: root.colAccentLight
                                wrapMode: Text.Wrap
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }

                            Text {
                                visible: !root.brightnessLoading && root.brightnessError === "" && root.monitors.length === 0
                                text: "No controllable displays"
                                color: root.colMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }

                            Repeater {
                                model: root.monitors

                                ColumnLayout {
                                    id: monitorRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 2

                                    property int confirmedRaw: modelData.current === null ? 0 : modelData.current
                                    property int queuedRaw: -1
                                    property string writeError: ""

                                    function rawFromPercent(value) {
                                        return Math.round(value * modelData.maximum / 100);
                                    }

                                    function queueWrite(value) {
                                        if (!modelData.available) return;
                                        queuedRaw = rawFromPercent(value);
                                        writeDebounce.restart();
                                    }

                                    function startWrite() {
                                        if (queuedRaw < 0 || writer.running) return;
                                        writer.attemptedRaw = queuedRaw;
                                        queuedRaw = -1;
                                        writeError = "";
                                        writer.exec([
                                            "custom-brightness", "set", modelData.backend, modelData.target,
                                            writer.attemptedRaw.toString(), modelData.maximum.toString()
                                        ]);
                                    }

                                    Timer {
                                        id: writeDebounce
                                        interval: 150
                                        repeat: false
                                        onTriggered: monitorRow.startWrite()
                                    }

                                    Process {
                                        id: writer
                                        property int attemptedRaw: 0
                                        stderr: StdioCollector { id: writerErrors }
                                        onExited: (exitCode, exitStatus) => {
                                            if (exitCode === 0) {
                                                monitorRow.confirmedRaw = attemptedRaw;
                                            } else {
                                                monitorRow.writeError = writerErrors.text.trim() || "Could not set brightness";
                                                brightnessSlider.value = Math.round(confirmedRaw * 100 / modelData.maximum);
                                                monitorRow.queuedRaw = -1;
                                            }
                                            if (monitorRow.queuedRaw >= 0 && !writeDebounce.running)
                                                monitorRow.startWrite();
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            color: modelData.available ? root.colText : root.colMuted
                                            elide: Text.ElideRight
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                        }

                                        Text {
                                            text: modelData.available ? Math.round(brightnessSlider.value) + "%" : "N/A"
                                            color: modelData.available ? root.colMuted : root.colWarning
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                        }
                                    }

                                    Slider {
                                        id: brightnessSlider
                                        Layout.fillWidth: true
                                        visible: modelData.available
                                        from: 0
                                        to: 100
                                        stepSize: 1
                                        value: modelData.percent === null ? 0 : modelData.percent
                                        onMoved: monitorRow.queueWrite(value)

                                        background: Rectangle {
                                            x: brightnessSlider.leftPadding
                                            y: brightnessSlider.topPadding + brightnessSlider.availableHeight / 2 - height / 2
                                            width: brightnessSlider.availableWidth
                                            height: 4
                                            radius: 2
                                            color: root.colSliderTrack

                                            Rectangle {
                                                width: brightnessSlider.visualPosition * parent.width
                                                height: parent.height
                                                radius: 2
                                                gradient: Gradient {
                                                    orientation: Gradient.Horizontal
                                                    GradientStop { position: 0.0; color: root.colAccent }
                                                    GradientStop { position: 0.55; color: root.colAccentMid }
                                                    GradientStop { position: 1.0; color: root.colAccentAlt }
                                                }
                                            }
                                        }

                                        handle: Rectangle {
                                            x: brightnessSlider.leftPadding + brightnessSlider.visualPosition * (brightnessSlider.availableWidth - width)
                                            y: brightnessSlider.topPadding + brightnessSlider.availableHeight / 2 - height / 2
                                            implicitWidth: 14
                                            implicitHeight: 14
                                            radius: 7
                                            color: brightnessSlider.pressed ? root.colAccentLight : root.colText
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: monitorRow.writeError !== "" || !modelData.available
                                        text: monitorRow.writeError !== "" ? monitorRow.writeError : modelData.error
                                        color: monitorRow.writeError !== "" ? root.colAccentLight : root.colMuted
                                        elide: Text.ElideRight
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }

                    // Subtle Footer Shortcuts (power-user TUI fallbacks)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        component FooterBtn: Rectangle {
                            property string label: ""
                            signal clicked()
                            Layout.fillWidth: true
                            height: 28
                            radius: 6
                            color: fMouse.containsMouse ? root.colSurfaceHov : "transparent"
                            border.width: 1
                            border.color: root.colBorder

                            Text {
                                anchors.centerIn: parent
                                text: label
                                color: fMouse.containsMouse ? root.colText : root.colMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: fMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: parent.clicked()
                            }
                        }

                        FooterBtn {
                            label: "󰤨 nmtui"
                            onClicked: { root.hidePanel(); tuiLauncher.exec(["custom-launch-tui", "nmtui"]); }
                        }

                        FooterBtn {
                            label: " bluetui"
                            onClicked: { root.hidePanel(); tuiLauncher.exec(["custom-launch-bluetooth"]); }
                        }

                        FooterBtn {
                            label: " wiremix"
                            onClicked: { root.hidePanel(); tuiLauncher.exec(["custom-launch-or-focus-tui", "wiremix"]); }
                        }
                    }
                }
            }
        }
    }
}
