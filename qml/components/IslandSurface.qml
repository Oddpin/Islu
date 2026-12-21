import QtQuick

Item {
    id: surface

    required property real panelOpacity
    required property real cornerRadius
    required property real expansion
    required property real motion
    property real idleTint: 0
    property string idleTheme: ""
    readonly property var idleColors: ({
        earlyMorning: ["#192433", "#38404a", "#765649"],
        morning: ["#302e2b", "#423e37", "#625847"],
        afternoon: ["#4a443e", "#5c5348", "#514a42"],
        evening: ["#37324d", "#563d56", "#86554f"],
        night: ["#192641", "#253554", "#384766"],
        midnight: ["#100e17", "#19151f", "#2d2334"],
        amoled: ["#131211", "#131211", "#131211"]
    })[idleTheme] ?? ["transparent", "transparent", "transparent"]

    readonly property color centerColor: Qt.rgba(0.025, 0.025, 0.036, 0.83)
    readonly property color edgeColor: Qt.rgba(0.025, 0.025, 0.036, 0.79 - 0.11 * motion)
    opacity: panelOpacity
    visible: opacity > 0

    layer.enabled: opacity > 0 && opacity < 1

    Rectangle {
        anchors.fill: parent
        radius: surface.cornerRadius
        opacity: 1 - surface.idleTint
        visible: opacity > 0

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: surface.edgeColor }
            GradientStop { position: 0.10; color: surface.centerColor }
            GradientStop { position: 0.90; color: surface.centerColor }
            GradientStop { position: 1; color: surface.edgeColor }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: surface.cornerRadius
        opacity: 1 - surface.idleTint
        visible: opacity > 0

        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(0.082, 0.082, 0.09, 1 - 0.76 * surface.expansion)
            }
            GradientStop {
                position: 0.53
                color: Qt.rgba(0.047, 0.047, 0.055, 1 - 0.98 * surface.expansion)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0.031, 0.031, 0.035, 1 - 0.84 * surface.expansion)
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: surface.cornerRadius
        opacity: surface.idleTint
        visible: opacity > 0

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: surface.idleColors[0] }
            GradientStop { position: 0.53; color: surface.idleColors[1] }
            GradientStop { position: 1; color: surface.idleColors[2] }
        }


    }

}
