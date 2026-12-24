import QtQuick
import QtQuick.Controls
import QtQuick.Effects

Rectangle {
    id: root
    color: "#15171d"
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

    // Velvet glass scrim (plain background over wallpaper)
    Rectangle {
        anchors.fill: parent
        color: "#15171d"
        opacity: 0.50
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
                    font.pixelSize: 104
                    font.weight: Font.ExtraBold
                    font.letterSpacing: -2
                    color: "#f3f1f5"
                    text: Qt.formatDateTime(new Date(), "HH")
                }

                Text {
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 104
                    font.weight: Font.Light
                    color: "#9e1828"
                    text: ":"
                }

                Text {
                    id: minuteLabel
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 104
                    font.weight: Font.Thin
                    font.letterSpacing: -1
                    color: "#9ea3b8"
                    text: Qt.formatDateTime(new Date(), "mm")
                }
            }

            // Accent gradient divider under clock
            Rectangle {
                width: 96
                height: 2
                radius: 1
                anchors.horizontalCenter: parent.horizontalCenter
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#6d28d9" }
                    GradientStop { position: 0.55; color: "#881b56" }
                    GradientStop { position: 1.0; color: "#9e1828" }
                }
                opacity: 0.95
            }

            Text {
                id: dateLabel
                anchors.horizontalCenter: parent.horizontalCenter
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                font.weight: Font.Light
                font.letterSpacing: 3.2
                color: Qt.rgba(158 / 255, 163 / 255, 184 / 255, 0.72)
                text: Qt.formatDateTime(new Date(), "dddd · dd MMMM").toUpperCase()
            }
        }

        // Frosted glass card (Velvet #15171d translucent)
        Rectangle {
            id: loginCard
            width: 324
            height: failLabel.visible ? 168 : 144
            radius: 8
            color: Qt.rgba(21 / 255, 23 / 255, 29 / 255, 0.72)
            border.width: 1
            border.color: Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.12)
            anchors.horizontalCenter: parent.horizontalCenter

            Behavior on height {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            // Subtle top accent hairline gradient
            Rectangle {
                width: 64
                height: 2
                radius: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#6d28d9" }
                    GradientStop { position: 0.55; color: "#881b56" }
                    GradientStop { position: 1.0; color: "#9e1828" }
                }
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: 0.95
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
                        ? "#9e1828"
                        : passwordInput.activeFocus
                            ? Qt.rgba(127 / 255, 90 / 255, 240 / 255, 0.60)
                            : Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.10)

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
                        selectionColor: Qt.rgba(109 / 255, 40 / 255, 217 / 255, 0.40)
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
                            ? Qt.rgba(109 / 255, 40 / 255, 217 / 255, 0.30)
                            : "transparent"

                        Behavior on color { ColorAnimation { duration: 100 } }

                        Text {
                            anchors.centerIn: parent
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 15
                            color: passwordInput.text.length > 0
                                ? "#cba6f7"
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
                    color: "#f38ba8"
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
                ? Qt.rgba(21 / 255, 23 / 255, 29 / 255, 0.78)
                : "transparent"
            border.width: actionMouse.containsMouse ? 1 : 0
            border.color: Qt.rgba(127 / 255, 90 / 255, 240 / 255, 0.45)

            Behavior on color { ColorAnimation { duration: 100 } }

            Row {
                id: actionRow
                anchors.centerIn: parent
                spacing: 6

                Text {
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 13
                    color: actionMouse.containsMouse
                        ? "#cba6f7"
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
