import QtQuick

Item {
    id: meter

    required property real level
    implicitWidth: 19
    implicitHeight: 12

    Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 10
        radius: 2.5
        color: "transparent"
        border.width: 1
        border.color: "#a9a9b3"

        Rectangle {
            x: 2
            y: 2
            width: 12 * Math.max(0, Math.min(1, meter.level))
            height: 6
            radius: 1.3
            color: "#a9a9b3"
        }
    }

    Rectangle {
        x: 17
        anchors.verticalCenter: parent.verticalCenter
        width: 2
        height: 4
        radius: 1
        color: "#a9a9b3"
    }
}
