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
    property string sessionName: {
        if (typeof sessionModel !== "undefined" && sessionModel.count > 0) {
            const idx = Math.max(0, root.sessionIndex);
            const name = sessionModel.data(sessionModel.index(idx, 0), Qt.DisplayRole);
            if (name && name.length > 0)
                return name;
        }
        return "Hyprland";
    }
    property int failCount: 0
    property bool authenticating: false

    // Optional blurred wallpaper background (plain #15171d when unset)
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
        visible: background.status === Image.Ready
        blurEnabled: true
        blur: 0.85
        blurMax: 64
        brightness: -0.28
        contrast: 0.94
        saturation: 0.65
        autoPaddingEnabled: false
    }

    // Subtle dark scrim over wallpaper
    Rectangle {
        anchors.fill: parent
        color: "#15171d"
        opacity: background.status === Image.Ready ? 0.48 : 0.0
    }

    // Left-aligned frameless Thyx-inspired Velvet stack
    Column {
        id: mainStack
        width: 284
        x: Math.max(88, Math.round(parent.width * 0.13))
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -8
        spacing: 28

        // Date above oversized bold geometric sans clock
        Column {
            width: parent.width
            spacing: 4

            Text {
                id: dateLabel
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.family: "Plus Jakarta Sans"
                font.pixelSize: 16
                font.weight: Font.Light
                color: Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.66)
                text: Qt.formatDateTime(new Date(), "dddd, MMMM d")
            }

            Text {
                id: clockLabel
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.family: "Plus Jakarta Sans"
                font.pixelSize: 82
                font.weight: Font.Bold
                font.letterSpacing: -2.5
                color: "#f3f1f5"
                text: Qt.formatDateTime(new Date(), "HH:mm")
            }
        }

        // Translucent 8px inputs + alternate accent Login button
        Column {
            width: parent.width
            spacing: 12

            // Username field
            Rectangle {
                width: parent.width
                height: 42
                radius: 8
                color: Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.07)
                border.width: 1
                border.color: userInput.activeFocus
                    ? Qt.rgba(127 / 255, 90 / 255, 240 / 255, 0.60)
                    : Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.08)

                Behavior on border.color { ColorAnimation { duration: 140 } }

                TextField {
                    id: userInput
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    text: root.targetUser
                    enabled: !root.authenticating
                    color: "#f3f1f5"
                    selectionColor: Qt.rgba(109 / 255, 40 / 255, 217 / 255, 0.45)
                    selectedTextColor: "#f3f1f5"
                    placeholderText: "Username"
                    placeholderTextColor: Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.40)
                    font.family: "Plus Jakarta Sans"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    horizontalAlignment: TextInput.AlignHCenter
                    verticalAlignment: TextInput.AlignVCenter
                    background: Item {}
                    onTextChanged: root.targetUser = text
                    onAccepted: passwordInput.forceActiveFocus()
                }
            }

            // Password field
            Rectangle {
                id: passwordBox
                width: parent.width
                height: 42
                radius: 8
                color: Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.07)
                border.width: 1
                border.color: root.failCount > 0 && passwordInput.text.length === 0
                    ? "#9e1828"
                    : passwordInput.activeFocus
                        ? Qt.rgba(127 / 255, 90 / 255, 240 / 255, 0.65)
                        : Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.08)

                Behavior on border.color { ColorAnimation { duration: 140 } }

                TextField {
                    id: passwordInput
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    focus: true
                    enabled: !root.authenticating
                    echoMode: TextInput.Password
                    passwordCharacter: "\u2022"
                    color: "#f3f1f5"
                    selectionColor: Qt.rgba(109 / 255, 40 / 255, 217 / 255, 0.45)
                    selectedTextColor: "#f3f1f5"
                    placeholderText: root.authenticating ? "Unlocking..." : "Password"
                    placeholderTextColor: Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.40)
                    font.family: "Plus Jakarta Sans"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    horizontalAlignment: TextInput.AlignHCenter
                    verticalAlignment: TextInput.AlignVCenter
                    background: Item {}
                    onAccepted: root.attemptLogin()
                }
            }

            // Alternate accent gradient Login CTA button
            Rectangle {
                id: loginBtn
                width: parent.width
                height: 42
                radius: 8
                opacity: root.authenticating ? 0.65 : (loginMouse.pressed ? 0.88 : 1.0)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: loginMouse.containsMouse ? "#7c3aed" : "#6d28d9" }
                    GradientStop { position: 0.55; color: loginMouse.containsMouse ? "#9d1e63" : "#881b56" }
                    GradientStop { position: 1.0; color: loginMouse.containsMouse ? "#b81d2f" : "#9e1828" }
                }

                Behavior on opacity { NumberAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    font.family: "Plus Jakarta Sans"
                    font.pixelSize: 13
                    font.weight: Font.SemiBold
                    font.letterSpacing: 0.3
                    color: "#ffffff"
                    text: root.authenticating ? "Signing in..." : "Login"
                }

                MouseArea {
                    id: loginMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.attemptLogin()
                }
            }

            Text {
                id: failLabel
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.family: "Plus Jakarta Sans"
                font.pixelSize: 12
                color: "#f38ba8"
                visible: root.failCount > 0
                text: visible ? "Incorrect password (" + root.failCount + ")" : ""
            }
        }

        // Minimal thin-icon power row directly below the form
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 28
            topPadding: 8

            component PowerAction: Item {
                property string icon: ""
                property string label: ""
                signal triggered()

                width: 58
                height: 44

                Column {
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 17
                        color: actionMouse.containsMouse
                            ? "#7f5af0"
                            : Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.56)
                        text: icon
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        font.family: "Plus Jakarta Sans"
                        font.pixelSize: 11
                        font.weight: Font.Normal
                        color: actionMouse.containsMouse
                            ? "#f3f1f5"
                            : Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.45)
                        text: label
                        Behavior on color { ColorAnimation { duration: 120 } }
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
                icon: ""
                label: "Shutdown"
                onTriggered: if (typeof sddm !== "undefined") sddm.powerOff()
            }

            PowerAction {
                icon: ""
                label: "Restart"
                onTriggered: if (typeof sddm !== "undefined") sddm.reboot()
            }

            PowerAction {
                icon: ""
                label: "Sleep"
                onTriggered: if (typeof sddm !== "undefined") sddm.suspend()
            }
        }
    }

    // Subtle bottom session indicator aligned with the left stack
    Text {
        x: mainStack.x
        width: mainStack.width
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        horizontalAlignment: Text.AlignHCenter
        font.family: "Plus Jakarta Sans"
        font.pixelSize: 11
        color: Qt.rgba(243 / 255, 241 / 255, 245 / 255, 0.34)
        text: "Environment (" + root.sessionName + ")"
    }

    Timer {
        id: clockTimer
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            const now = new Date();
            clockLabel.text = Qt.formatDateTime(now, "HH:mm");
            dateLabel.text = Qt.formatDateTime(now, "dddd, MMMM d");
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
