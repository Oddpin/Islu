import QtQuick
import QtQuick.Controls.Basic as Controls

Item {
    id: controls
    signal openRequested()
    Text {
        x: 30; y: 19
        text: "♫"
        color: "#afa79e"
        font.pixelSize: 16
    }

    Controls.Button {
        id: launch
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 30
        anchors.bottomMargin: 22
        width: Math.max(122, label.implicitWidth + 48)
        height: 40
        padding: 0
        text: "Spotify"
        hoverEnabled: true
        onClicked: controls.openRequested()
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        scale: down ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 100 } }
        background: Rectangle {
            radius: 13
            color: launch.down ? "#252e29" : launch.hovered ? "#38473d" : "#2a352e"
            border.width: launch.visualFocus ? 2 : 1
            border.color: launch.visualFocus ? "#b5dcc0" : "#49594e"
            Behavior on color { ColorAnimation { duration: 140 } }
        }
        contentItem: Item {
            Text {
                id: label
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: launch.text
                font.family: "sans-serif"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: "#edf2eb"
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: "↗"
                font.pixelSize: 17
                color: "#a9d3b4"
            }
        }
    }
}
