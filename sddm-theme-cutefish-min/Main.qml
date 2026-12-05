import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import SddmComponents

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#1a1a1a"

    Image {
        id: background
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
    }

    Rectangle {
        id: shade
        anchors.fill: parent
        color: "#000000"
        opacity: 0.35
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 18

        Rectangle {
            id: avatar
            width: 96
            height: 96
            radius: 48
            color: "#3a3a3a"
            Layout.alignment: Qt.AlignHCenter

            Text {
                anchors.centerIn: parent
                text: userModel.lastUser ? userModel.lastUser.charAt(0).toUpperCase() : "?"
                color: "#ffffff"
                font.pixelSize: 42
                font.bold: true
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: userModel.lastUser || "user"
            color: "#ffffff"
            font.pixelSize: 20
        }

        Rectangle {
            id: passwordBox
            width: 320
            height: 44
            radius: 8
            color: "#2a2a2a"
            border.color: passwordField.activeFocus ? "#4a9eff" : "#444444"
            border.width: 1
            Layout.alignment: Qt.AlignHCenter

            QQC2.TextField {
                id: passwordField
                anchors.fill: parent
                anchors.margins: 8
                placeholderText: "Password"
                echoMode: TextInput.Password
                color: "#ffffff"
                background: Rectangle { color: "transparent" }
                font.pixelSize: 16
                onAccepted: sddm.login(userModel.lastUser, passwordField.text, sessionModel.currentIndex)
            }
        }

        QQC2.Button {
            Layout.alignment: Qt.AlignHCenter
            width: 320
            height: 44
            text: "Log In"
            onClicked: sddm.login(userModel.lastUser, passwordField.text, sessionModel.currentIndex)

            background: Rectangle {
                radius: 8
                color: parent.pressed ? "#3a7fd5" : "#4a9eff"
            }
            contentItem: Text {
                text: parent.text
                color: "#ffffff"
                font.pixelSize: 16
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        QQC2.ComboBox {
            id: sessionBox
            Layout.alignment: Qt.AlignHCenter
            width: 320
            height: 40
            model: sessionModel
            textRole: "name"
            currentIndex: sessionModel.lastIndex

            background: Rectangle {
                radius: 8
                color: "#2a2a2a"
                border.color: "#444444"
                border.width: 1
            }
            contentItem: Text {
                leftPadding: 12
                text: sessionBox.displayText
                color: "#ffffff"
                font.pixelSize: 14
                verticalAlignment: Text.AlignVCenter
            }
            popup: QQC2.Popup {
                width: sessionBox.width
                background: Rectangle {
                    radius: 8
                    color: "#2a2a2a"
                    border.color: "#444444"
                    border.width: 1
                }
                contentItem: ListView {
                    clip: true
                    implicitHeight: contentHeight
                    model: sessionBox.popup.visible ? sessionBox.delegateModel : null
                    currentIndex: sessionBox.highlightedIndex
                }
            }
        }
    }

    Component.onCompleted: passwordField.forceActiveFocus()

    Connections {
        target: sddm
        function onLoginFailed() {
            passwordField.text = ""
            passwordField.forceActiveFocus()
        }
    }
}
