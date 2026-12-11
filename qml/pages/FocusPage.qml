pragma ComponentBehavior: Bound

import QtQuick
import "../services" as Services
import QtQuick.Controls.Basic as Controls
import QtQuick.Shapes

Item {
    id: page

    required property Services.FocusTimer session
    required property string fontFamily

    readonly property color accent: session.mode === "focus" ? "#ded6f6" : "#c4e7d9"
    readonly property real sideMargin: 25
    readonly property real progress: Math.max(0, Math.min(1, session.progress))
    readonly property point primaryActionCenter: Qt.point(actions.x + actions.width / 2, actions.y + actions.height / 2)
    readonly property string action: session.finished ? session.nextAction
        : session.running ? "Pause" : session.phase === "paused" ? "Resume"
        : session.mode === "focus" ? "Start focus" : "Start break"

    Item {
        id: modeTrack

        x: digits.x + (digits.width - width) / 2
        y: (page.height - 112) / 2 - 3
        width: 110
        height: 25
        visible: page.session.phase === "ready"

        Rectangle {
            x: parent.width * (page.session.mode === "focus" ? 0.25 : 0.75) - width / 2
            anchors.bottom: parent.bottom
            width: 14
            height: 2
            radius: 1
            color: page.accent

            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }

        Repeater {
            model: ["focus", "break"]

            Controls.Button {
                id: modeButton

                required property int index
                required property string modelData

                x: index * width
                width: modeTrack.width / 2
                height: modeTrack.height
                padding: 0
                hoverEnabled: true
                text: index === 0 ? "Focus" : "Break"
                Accessible.role: Accessible.RadioButton
                Accessible.checked: page.session.mode === modelData
                onClicked: page.session.reset(modelData)
                background: Item {}

                contentItem: Text {
                    text: modeButton.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: page.session.mode === modeButton.modelData ? page.accent
                        : modeButton.hovered ? "#dedbe6" : "#9b96aa"
                    font.family: page.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Text {
        x: digits.x
        width: digits.width
        anchors.verticalCenter: modeTrack.verticalCenter
        visible: !modeTrack.visible
        horizontalAlignment: Text.AlignHCenter
        text: page.session.finished ? page.session.completionTitle
            : (page.session.mode === "focus" ? "Focus" : "Break")
                + (page.session.phase === "paused" ? " · Paused" : "")
        color: page.accent
        font.family: page.fontFamily
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }

    Text {
        id: digits

        x: page.sideMargin - 2
        anchors.top: modeTrack.bottom
        anchors.topMargin: 2
        width: Math.max(1, actions.x - x - 17)
        height: 71
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 24
        text: page.session.countdown
        color: "#f2f0f6"
        font.family: page.fontFamily
        font.pixelSize: 58
        font.weight: Font.DemiBold
        font.variableAxes: ({ "wght": 590 })
        font.features: ({ "tnum": 1 })
    }

    Item {
        id: actions

        anchors.right: parent.right
        anchors.rightMargin: page.sideMargin + 21
        anchors.verticalCenter: digits.verticalCenter
        width: 64
        height: width

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: "#353040"
            antialiasing: true
        }

        Shape {
            anchors.fill: parent
            visible: page.progress > 0

            ShapePath {
                fillColor: "transparent"
                strokeColor: page.accent
                strokeWidth: 2
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: 32
                    centerY: 32
                    radiusX: 31
                    radiusY: radiusX
                    startAngle: -90
                    sweepAngle: page.progress * 360
                    Behavior on sweepAngle { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                }
            }
        }

        Controls.Button {
            id: mainButton

            anchors.centerIn: parent
            width: 47
            height: width
            padding: 0
            hoverEnabled: true
            Accessible.name: page.action
            onClicked: page.session.primaryAction()

            background: Rectangle {
                radius: height / 2
                color: Qt.rgba(page.accent.r, page.accent.g, page.accent.b,
                    mainButton.down ? 0.26 : mainButton.hovered ? 0.22 : 0.13)

                Behavior on color { ColorAnimation { duration: 120 } }
            }

            contentItem: Item {
                Shape {
                    anchors.centerIn: parent
                    width: 16
                    height: width

                    ShapePath {
                        strokeWidth: -1
                        fillColor: page.accent

                        PathSvg {
                            path: page.session.running ? "M4 3 H7 V13 H4 Z M9 3 H12 V13 H9 Z"
                                : "M5 2.8 L13 8 L5 13.2 Z"
                        }
                    }
                }
            }
        }
    }

    Controls.Button {
        id: resetButton

        anchors.left: actions.right
        anchors.leftMargin: 5
        anchors.verticalCenter: actions.verticalCenter
        width: 27
        height: width
        padding: 0
        visible: page.session.phase !== "ready"
        hoverEnabled: true
        Accessible.name: "Reset timer"
        onClicked: page.session.reset(page.session.mode)

        background: Rectangle {
            radius: height / 2
            color: resetButton.down ? "#34313b" : resetButton.hovered ? "#292730" : "transparent"
        }

        contentItem: Item {
            Shape {
                anchors.centerIn: parent
                width: 16
                height: width

                ShapePath {
                    strokeWidth: 1.2
                    strokeColor: "#b6b1c0"
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathMove { x: 3; y: 7 }
                    PathCubic { x: 13; y: 7.5; control1X: 5; control1Y: 2.25; control2X: 13; control2Y: 2.5 }
                    PathCubic { x: 5.2; y: 12.5; control1X: 13; control1Y: 12; control2X: 8.7; control2Y: 14.2 }
                    PathMove { x: 3; y: 3.5 }
                    PathLine { x: 3; y: 7 }
                    PathLine { x: 6.2; y: 7 }
                }
            }
        }
    }
}
