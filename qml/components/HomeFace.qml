pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

Item {
    id: face

    required property string fontFamily
    required property string compactFontFamily
    required property string compactTime
    required property string time
    required property string dayPeriod
    required property string date
    required property real expansion
    required property real panelOpacity
    required property bool showDate
    required property bool showWeather
    required property bool showBattery
    required property string temperature
    required property bool hasTemperature
    required property real batteryLevel
    required property string batteryStatus
    property bool compactCountdown: false
    property color compactColor: "#f3f3f7"
    property real savedProgress: 0

    readonly property bool showStatus: showWeather || showBattery

    component HomeLabel: IslandLabel {
        panelOpacity: face.panelOpacity
    }

    Item {
        id: clockFace

        readonly property real expandedMix: Math.min(1, face.expansion / 0.4)

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: face.expansion * (face.showStatus ? -32 : face.showDate ? -12 : 0)
            - 3 * face.savedProgress
        width: compactDigits.implicitWidth * (1 - expandedMix) + expandedDigits.implicitWidth * expandedMix
        height: Math.max(compactDigits.implicitHeight, expandedDigits.implicitHeight)
        scale: 1 + face.expansion

        HomeLabel {
            id: compactDigits

            anchors.centerIn: parent
            text: face.compactTime
            color: face.compactColor
            opacity: 1 - clockFace.expandedMix
            visible: opacity > 0
            font.family: face.compactFontFamily
            font.pixelSize: 21
            font.letterSpacing: 0.4
            font.weight: Font.DemiBold
            font.variableAxes: ({ "wght": 640 })
            font.features: ({ "tnum": 1 })
        }

        HomeLabel {
            id: expandedDigits

            anchors.centerIn: parent
            text: face.time
            color: "#eaeaf0"
            opacity: clockFace.expandedMix
            visible: opacity > 0
            font.family: face.fontFamily
            font.pixelSize: 16
            font.weight: Font.DemiBold
            font.variableAxes: ({ "wght": 650 })
            font.features: ({ "tnum": 1 })
        }

        HomeLabel {
            anchors.left: parent.right
            anchors.leftMargin: 2
            anchors.baseline: expandedDigits.baseline
            opacity: face.compactCountdown ? clockFace.expandedMix : 1
            visible: face.dayPeriod !== "" && opacity > 0
            text: face.dayPeriod
            color: "#7b7d8a"
            font.family: face.fontFamily
            font.pixelSize: 7
            font.weight: Font.Medium
            font.variableAxes: ({ "wght": 560 })
        }
    }

    HomeLabel {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 10 + (face.showStatus ? -11 : 8) * face.expansion
        scale: 1 + 0.5 * face.expansion
        opacity: Math.max(0, (face.expansion - 0.4) / 0.6)
        visible: face.showDate && opacity > 0
        width: (parent.width - 24) / scale
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: face.date
        color: "#adaeb8"
        font.family: face.fontFamily
        font.pixelSize: 10
        font.weight: Font.Medium
        font.variableAxes: ({ "wght": 500 })
    }

    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 11 + 11 * face.expansion
        width: Math.min(parent.width - 24, statusRow.width + 36)
        height: 38
        opacity: Math.max(0, (face.expansion - 0.52) / 0.48)
        visible: face.showStatus && opacity > 0

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, 196)
            height: 1

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.18; color: "#34343e" }
                GradientStop { position: 0.82; color: "#34343e" }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        Row {
            id: statusRow

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            height: 22
            spacing: 14

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                visible: face.showWeather

                Shape {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 17
                    height: 16

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#a9a9b3"
                        strokeWidth: 1.2
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg { path: "M5 12.5 H12.6 A2.85 2.85 0 1 0 12.3 6.8 A3.8 3.8 0 0 0 5.1 7.9 A2.3 2.3 0 0 0 5 12.5 Z" }
                    }
                }

                HomeLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    text: face.temperature
                    Accessible.name: face.hasTemperature ? "Temperature " + text : "Temperature unavailable"
                    color: "#eaeaef"
                    font.family: face.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    font.variableAxes: ({ "wght": 620 })
                }

            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 14
                visible: face.showBattery && face.showWeather
                color: "#2d2d35"
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                visible: face.showBattery

                BatteryMeter {
                    anchors.verticalCenter: parent.verticalCenter
                    level: face.batteryLevel
                }

                HomeLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(face.batteryLevel * 100) + "%"
                    color: "#eaeaef"
                    font.family: face.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    font.variableAxes: ({ "wght": 620 })
                }

                HomeLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    text: face.batteryStatus
                    color: "#adaeb8"
                    font.family: face.fontFamily
                    font.pixelSize: 11
                    font.variableAxes: ({ "wght": 470 })
                }
            }
        }
    }
}
