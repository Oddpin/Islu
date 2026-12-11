pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

Item {
    id: badge

    required property string kind
    required property real level
    required property bool charging
    required property bool active
    required property string fontFamily
    required property int displayDuration

    readonly property bool low: kind === "low"
    readonly property color accent: low ? "#ff7486" : "#b2efd1"
    readonly property string label: low ? "Low battery" : charging ? "Charging" : "Plugged in"
    readonly property string percent: Math.round(level * 100) + "%"

    readonly property int cellCount: 5
    readonly property int remainingCells: Math.max(0, Math.min(cellCount, Math.ceil(level * cellCount)))
    readonly property real extraCharge: {
        const phase = elapsed % 1000
        const blink = 1 - smoothStep(phase, 470, 640) + smoothStep(phase, 870, 1000)
        return blink * (1 - ease(displayDuration - 670, displayDuration - 540))
    }

    property real elapsed: 0

    implicitWidth: content.implicitWidth
    implicitHeight: 32
    width: implicitWidth
    height: implicitHeight
    Accessible.name: label + ", " + percent

    function smoothStep(value: real, from: real, to: real): real {
        const t = Math.max(0, Math.min(1, (value - from) / (to - from)))
        return t * t * (3 - 2 * t)
    }

    function ease(from: real, to: real): real { return smoothStep(elapsed, from, to) }

    onActiveChanged: {
        if (active) entrance.restart()
        else entrance.stop()
    }
    onKindChanged: if (active) entrance.restart()
    Component.onCompleted: if (active) entrance.restart()

    NumberAnimation {
        id: entrance

        target: badge
        property: "elapsed"
        from: 0
        to: duration
        duration: badge.low ? badge.displayDuration : 1170
    }

    Row {
        id: content

        anchors.centerIn: parent
        spacing: 12

        Rectangle {
            id: tile

            width: 40
            height: 28
            radius: 9
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(badge.accent.r, badge.accent.g, badge.accent.b, 0.15)
            opacity: badge.ease(0, 230)
            scale: 0.82 + 0.18 * badge.ease(0, 280)

            Rectangle {
                x: 7
                y: 7
                width: 24
                height: 14
                radius: 4
                color: "transparent"
                border.width: 1
                border.color: badge.accent

                Rectangle {
                    visible: !badge.low
                    x: 2
                    y: 2
                    width: 20 * badge.level * badge.ease(160, 660)
                    height: 10
                    radius: Math.min(2, width / 2)
                    color: badge.accent
                    opacity: 0.65
                }

                Repeater {
                    model: badge.low ? badge.cellCount : 0

                    Rectangle {
                        id: dot

                        required property int index
                        readonly property real fill: Math.max(0, Math.min(1, badge.level * badge.cellCount - index))

                        x: 2.5 + index * 3.9
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3.4
                        height: width
                        radius: width / 2
                        color: Qt.rgba(badge.accent.r, badge.accent.g, badge.accent.b, 0.2)

                        Item {
                            width: dot.width * dot.fill
                            height: dot.height
                            clip: true

                            Rectangle {
                                width: dot.width
                                height: dot.height
                                radius: dot.radius
                                color: badge.accent
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: dot.radius
                            color: badge.accent
                            opacity: dot.index === badge.remainingCells ? badge.extraCharge : 0
                            scale: 0.45 + 0.55 * opacity
                        }
                    }
                }
            }

            Rectangle {
                x: 32
                y: 11
                width: 2
                height: 6
                radius: 1
                color: badge.accent
            }

            Shape {
                anchors.fill: parent
                visible: !badge.low
                opacity: badge.ease(360, 575)
                scale: 0.76 + 0.24 * badge.ease(360, 630)

                ShapePath {
                    strokeColor: "#0e1916"
                    strokeWidth: 1
                    joinStyle: ShapePath.RoundJoin
                    fillColor: badge.accent
                    PathSvg { path: "M20 7 L15 14 H18.5 L17 21 L23 12.5 H19.5 Z" }
                }
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            opacity: badge.ease(160, 460)
            spacing: 1
            transform: Translate { y: 3 * (1 - badge.ease(160, 480)) }

            Text {
                text: badge.label
                color: badge.accent
                font.family: badge.fontFamily
                font.pixelSize: 10
                font.variableAxes: ({ "wght": 620 })
            }

            Text {
                text: badge.percent
                color: "#f3f1f6"
                font.family: badge.fontFamily
                font.pixelSize: 16
                font.variableAxes: ({ "wght": 660 })
                font.features: ({ "tnum": 1 })
            }
        }
    }
}
