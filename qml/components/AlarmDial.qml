pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: dialFace
    property bool active: false
    property int hours: 0
    property int minutes: 0
    property color accent: "#dfbf96"
    readonly property color handColor: active ? accent : "#72665b"

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        antialiasing: true
        border.width: 1
        border.color: dialFace.active ? "#665343" : "#39332e"
        gradient: Gradient {
            GradientStop { position: 0; color: dialFace.active ? "#30271f" : "#24211e" }
            GradientStop { position: 1; color: "#191715" }
        }
        Behavior on border.color { ColorAnimation { duration: 200 } }
    }

    Repeater {
        model: 12
        Rectangle {
            required property int index
            readonly property real angle: index * Math.PI / 6
            width: index % 3 === 0 ? 2.4 : 1.6
            height: width
            radius: width / 2
            x: dialFace.width / 2 + Math.sin(angle) * (dialFace.width / 2 - 6) - width / 2
            y: dialFace.height / 2 - Math.cos(angle) * (dialFace.height / 2 - 6) - height / 2
            color: index % 3 === 0 ? dialFace.handColor : "#645548"
            opacity: index % 3 === 0 ? 0.9 : 0.48
            antialiasing: true
        }
    }

    Rectangle {
        width: 2.5; height: dialFace.height * 0.24
        x: (parent.width - width) / 2
        y: parent.height / 2 - height + 1
        radius: width / 2
        color: dialFace.handColor
        antialiasing: true
        transform: Rotation {
            origin.x: 1.25; origin.y: dialFace.height * 0.24 - 1
            angle: dialFace.hours % 12 * 30 + dialFace.minutes / 2
        }
        opacity: dialFace.active ? 1 : 0.45
    }
    Rectangle {
        width: 1.5; height: dialFace.height * 0.34
        x: (parent.width - width) / 2
        y: parent.height / 2 - height + 1
        radius: width / 2
        color: dialFace.handColor
        antialiasing: true
        transform: Rotation {
            origin.x: 0.75; origin.y: dialFace.height * 0.34 - 1
            angle: dialFace.minutes * 6
        }
        opacity: dialFace.active ? 0.88 : 0.45
    }
    Rectangle {
        anchors.centerIn: parent
        width: 4; height: 4; radius: 2
        color: dialFace.handColor
    }
}
