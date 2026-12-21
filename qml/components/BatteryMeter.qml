import QtQuick
import QtQuick.Shapes

Item {
    id: meter

    required property real level
    property bool pluggedIn: false
    property color tint: "#b9cebf"
    implicitWidth: 16
    implicitHeight: 15

    Behavior on tint { ColorAnimation { duration: 200; easing.type: Easing.InOutSine } }

    Rectangle {
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        width: 2
        height: 4
        radius: 1
        color: meter.tint
    }

    Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 13
        height: 10
        radius: 2
        color: "transparent"
        border.color: meter.tint

        Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            width: 9 * Math.max(0, Math.min(1, meter.level))
            height: 6
            radius: Math.min(1, width / 2)
            color: meter.tint
            opacity: meter.pluggedIn ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }

        Shape {
            anchors.centerIn: parent
            width: 8
            height: 9
            preferredRendererType: Shape.CurveRenderer
            opacity: meter.pluggedIn ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }

            ShapePath {
                strokeWidth: -1
                fillColor: meter.tint
                PathSvg { path: "M4.8 0.6 L1.1 4.6 H3.6 L2.8 8.4 L7 3.7 H4.4 Z" }
            }
        }
    }
}
