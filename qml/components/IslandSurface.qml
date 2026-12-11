import QtQuick

Item {
    id: surface

    required property real panelOpacity
    required property real cornerRadius
    required property real expansion
    required property real motion

    readonly property color centerColor: Qt.rgba(0.025, 0.025, 0.036, 0.83)
    readonly property color edgeColor: Qt.rgba(0.025, 0.025, 0.036, 0.79 - 0.11 * motion)
    opacity: panelOpacity
    visible: opacity > 0

    layer.enabled: opacity > 0 && opacity < 1

    Rectangle {
        anchors.fill: parent
        radius: surface.cornerRadius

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
}
