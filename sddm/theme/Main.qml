import QtQuick
import QtQuick.Controls
import QtQuick.Effects

Rectangle {
    id: root
    color: "#161a1d"
    width: 1920
    height: 1080

    property string targetUser: {
        if (userModel.lastUser && userModel.lastUser.length > 0)
            return userModel.lastUser;
        if (userModel.count > 0)
            return userModel.data(userModel.index(0, 0), Qt.UserRole + 1);
        return "";
    }
    property int sessionIndex: {
        if (typeof sessionModel !== "undefined" && sessionModel.lastIndex >= 0)
            return sessionModel.lastIndex;
        return 0;
    }
    property int failCount: 0
    property bool authenticating: false

    // Blurred wallpaper background
    Image {
        id: background
        anchors.fill: parent
        source: "file:///var/lib/sddm-backgrounds/current.png"
        fillMode: Image.PreserveAspectCrop
        cache: true
        mipmap: true
        asynchronous: true
        smooth: true
        visible: false
    }

    MultiEffect {
        anchors.fill: background
        source: background
        blurEnabled: true
        blur: 0.9
        blurMax: 64
        brightness: -0.30
        contrast: 0.94
        saturation: 0.55
        autoPaddingEnabled: false
    }

    // Warm Velvet glass scrim (Catppuccin Mocha)
    Rectangle {
        anchors.fill: parent
        color: "#1a181b"
        opacity: 0.48
    }

    // Subtle geometric accent glow (echoes Velvet rotated canvas style)
    Rectangle {
        width: parent.width * 0.42
        height: parent.height * 0.95
        rotation: -14
        x: -parent.width * 0.22
        y: parent.height * 0.12
        color: "#e5383b"
        opacity: 0.06
    }

    // Centered clock + frosted login card
    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -16
        spacing: 28

        // Minimal clock & date header
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0

                Text {
                    id: hourLabel
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 78
                    font.weight: Font.Light
                    font.letterSpacing: 2
                    color: "#f0ece9"
                    text: Qt.formatDateTime(new Date(), "HH")
                }

                Text {
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 78
                    font.weight: Font.Light
                    color: "#e5383b"
                    text: ":"
                }

                Text {
                    id: minuteLabel
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 78
                    font.weight: Font.Light
                    font.letterSpacing: 2
                    color: "#c8c3c2"
                    text: Qt.formatDateTime(new Date(), "mm")
                }
            }

            Text {
                id: dateLabel
                anchors.horizontalCenter: parent.horizontalCenter
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 14
                font.weight: Font.Normal
                font.letterSpacing: 1.4
                color: Qt.rgba(213 / 255, 211 / 255, 208 / 255, 0.62)
                text: Qt.formatDateTime(new Date(), "dddd · dd MMMM").toUpperCase()
            }
        }

        // Frosted glass card (blended #1a181b translucent)
        Rectangle {
            id: loginCard
            width: 324
            height: failLabel.visible ? 168 : 144
            radius: 8
            color: Qt.rgba(26 / 255, 24 / 255, 27 / 255, 0.68)
            border.width: 1
            border.color: Qt.rgba(240 / 255, 236 / 255, 233 / 255, 0.12)
            anchors.horizontalCenter: parent.horizontalCenter

            Behavior on height {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            // Subtle top crimson hairline accent
            Rectangle {
                width: 48
                height: 2
                radius: 1
                color: "#e5383b"
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: 0.9
            }

            Column {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14

                Text {
                    id: userLabel
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    font.letterSpacing: 0.8
                    color: Qt.rgba(245 / 255, 243 / 255, 240 / 255, 0.86)
                    text: root.targetUser.length > 0 ? root.targetUser : "Sign in"
                }

                // Translucent password input
                Rectangle {
                    id: passwordBox
                    width: parent.width
                    height: 44
                    radius: 6
                    color: Qt.rgba(245 / 255, 243 / 255, 240 / 255, 0.06)
                    border.width: 1
                    border.color: root.failCount > 0 && passwordInput.text.length === 0
                        ? "#e5383b"
                        : passwordInput.activeFocus
                            ? Qt.rgba(229 / 255, 56 / 255, 59 / 255, 0.55)
                            : Qt.rgba(245 / 255, 243 / 255, 240 / 255, 0.10)

                    Behavior on border.color {
                        ColorAnimation { duration: 140 }
                    }

                    TextField {
                        id: passwordInput
                        anchors.left: parent.left
                        anchors.right: submitBtn.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 14
                        anchors.rightMargin: 4
                        focus: true
                        enabled: !root.authenticating
                        echoMode: TextInput.Password
                        passwordCharacter: "\u2022"
                        color: "#f5f3f0"
                        selectionColor: Qt.rgba(229 / 255, 56 / 255, 59 / 255, 0.35)
                        selectedTextColor: "#f5f3f0"
                        placeholderText: root.authenticating ? "Unlocking..." : "Password"
                        placeholderTextColor: Qt.rgba(213 / 255, 211 / 255, 208 / 255, 0.38)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14
                        horizontalAlignment: TextInput.AlignLeft
                        verticalAlignment: TextInput.AlignVCenter
                        background: Item {}
                        onAccepted: root.attemptLogin()
                    }

                    Rectangle {
                        id: submitBtn
                        width: 34
                        height: 34
                        radius: 6
                        anchors.right: parent.right
                        anchors.rightMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        color: submitMouse.containsMouse && passwordInput.text.length > 0
                            ? Qt.rgba(229 / 255, 56 / 255, 59 / 255, 0.24)
                            : "transparent"

                        Behavior on color { ColorAnimation { duration: 100 } }

                        Text {
                            anchors.centerIn: parent
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 15
                            color: passwordInput.text.length > 0
                                ? "#f14e51"
                                : Qt.rgba(213 / 255, 211 / 255, 208 / 255, 0.28)
                            text: "󰁔"
                        }

                        MouseArea {
                            id: submitMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.attemptLogin()
                        }
                    }
                }

                Text {
                    id: failLabel
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: "#f14e51"
                    visible: root.failCount > 0
                    text: visible ? "Incorrect password (" + root.failCount + ")" : ""
                }
            }
        }
    }

    // Bottom-left host indicator
    Text {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 28
        anchors.bottomMargin: 24
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 12
        font.letterSpacing: 1.0
        color: Qt.rgba(213 / 255, 211 / 255, 208 / 255, 0.44)
        text: typeof sddm !== "undefined" && sddm.hostName ? sddm.hostName.toUpperCase() : ""
    }

    // Bottom-right power controls
    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 24
        anchors.bottomMargin: 20
        spacing: 6

        component PowerAction: Rectangle {
            property string icon: ""
            property string label: ""
            signal triggered()

            width: actionRow.implicitWidth + 20
            height: 32
            radius: 6
            color: actionMouse.containsMouse
                ? Qt.rgba(29 / 255, 26 / 255, 22 / 255, 0.72)
                : "transparent"
            border.width: actionMouse.containsMouse ? 1 : 0
            border.color: Qt.rgba(229 / 255, 56 / 255, 59 / 255, 0.35)

            Behavior on color { ColorAnimation { duration: 100 } }

            Row {
                id: actionRow
                anchors.centerIn: parent
                spacing: 6

                Text {
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 13
                    color: actionMouse.containsMouse
                        ? "#f14e51"
                        : Qt.rgba(213 / 255, 211 / 255, 208 / 255, 0.50)
                    text: icon
                }

                Text {
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                    color: actionMouse.containsMouse
                        ? "#f5f3f0"
                        : Qt.rgba(213 / 255, 211 / 255, 208 / 255, 0.50)
                    text: label
                }
            }

            MouseArea {
                id: actionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: triggered()
            }
        }

        PowerAction {
            icon: ""
            label: "Sleep"
            onTriggered: if (typeof sddm !== "undefined") sddm.suspend()
        }

        PowerAction {
            icon: ""
            label: "Reboot"
            onTriggered: if (typeof sddm !== "undefined") sddm.reboot()
        }

        PowerAction {
            icon: ""
            label: "Power"
            onTriggered: if (typeof sddm !== "undefined") sddm.powerOff()
        }
    }

    Timer {
        id: clockTimer
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            const now = new Date();
            hourLabel.text = Qt.formatDateTime(now, "HH");
            minuteLabel.text = Qt.formatDateTime(now, "mm");
            dateLabel.text = Qt.formatDateTime(now, "dddd · dd MMMM").toUpperCase();
        }
    }

    function attemptLogin() {
        if (root.targetUser.length === 0 || passwordInput.text.length === 0)
            return;
        root.authenticating = true;
        sddm.login(root.targetUser, passwordInput.text, root.sessionIndex);
    }

    Connections {
        target: sddm
        function onLoginSucceeded() {
            root.authenticating = false;
        }
        function onLoginFailed() {
            root.authenticating = false;
            root.failCount += 1;
            passwordInput.text = "";
            passwordInput.forceActiveFocus();
        }
    }

    Component.onCompleted: passwordInput.forceActiveFocus()
}
