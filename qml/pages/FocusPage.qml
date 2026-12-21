pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Shapes
import "../components" as Ui
import "../services" as Services

Item {
    id: page

    required property Services.FocusTimer session
    required property string fontFamily
    property Services.AlarmClock alarm
    property bool use24Hour: true
    property bool alarmSelected: false
    readonly property bool alarmMode: !!alarm && (alarmSelected || alarm.ringing)
    readonly property bool alarmEditing: alarmMode && (alarmView.item?.editingAlarm ?? false)
    readonly property string selectedMode: alarmMode ? "alarm" : session.mode
    property real alarmReveal: alarmMode ? 1 : 0
    Behavior on alarmReveal { NumberAnimation { duration: 220; easing.type: Easing.InOutSine } }
    property real panelOpacity: 1
    property real cornerRadius: 28
    readonly property bool timerMode: session.mode === "timer"
    readonly property bool ready: session.phase === "ready"
    readonly property bool paused: session.phase === "paused"
    readonly property color accent: "#a9d3b4"
    readonly property color foreground: "#edf2eb"
    readonly property color muted: "#c4bdb4"
    readonly property real readyInset: 30
    readonly property point primaryActionCenter: Qt.point(play.x + play.width / 2, play.y + play.height / 2)
    property real sessionLayout: ready || alarmMode ? 0 : 1

    Behavior on sessionLayout {
        NumberAnimation { duration: 360; easing.type: Easing.InOutSine }
    }

    function containsScrollPoint(position: point): bool {
        return alarmMode && alarmView.item
            && alarmView.item.containsScrollPoint(alarmView.item.mapFromItem(page, position))
    }

    function scrollBy(delta: real): void {
        if (alarmMode && alarmView.item)
            alarmView.item.scrollBy(delta)
    }

    FontLoader {
        id: timerFont
        source: "../../assets/fonts/InstrumentSans.ttf"
    }

    Rectangle {
        visible: page.panelOpacity > 0
        width: page.width
        height: page.height
        radius: page.cornerRadius
        color: Qt.rgba(0.075, 0.070, 0.067, page.panelOpacity)
    }

    Item {
        id: modes
        anchors.horizontalCenter: parent.horizontalCenter
        y: 15 - 3 * page.sessionLayout
        width: options.length * tabWidth
        height: 26
        opacity: page.alarmEditing ? 0 : Math.max(0, 1 - page.sessionLayout / 0.68)
            * Math.max(0, Math.min(1, (230 - page.height) / 50))
            * Math.max(0, Math.min(1, (page.height - 128) / 44))
        visible: opacity > 0 && !page.alarm?.ringing
        enabled: !page.alarmEditing && (page.ready || page.alarmMode)
        readonly property var options: page.alarm ? ["focus", "timer", "alarm"] : ["focus", "timer"]
        readonly property int selectedIndex: options.indexOf(page.selectedMode)
        readonly property real tabWidth: Math.max(0, Math.min(92, (page.width - 32) / options.length))
        readonly property color activeInk: page.alarmMode ? "#dfbf96" : page.accent
        readonly property font tabFont: Qt.font({family: page.fontFamily, pixelSize: 13, weight: Font.Medium})

        function labelFor(mode: string): string {
            return mode === "timer" ? "Watch" : mode.charAt(0).toUpperCase() + mode.slice(1)
        }

        Repeater {
            model: modes.options
            Ui.FocusTextButton {
                font: modes.tabFont
                required property int index
                required property string modelData
                x: index * modes.tabWidth
                width: modes.tabWidth
                height: modes.height
                text: modes.labelFor(modelData)
                readonly property bool selected: page.selectedMode === modelData
                ink: selected ? modes.activeInk : page.muted
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData === "timer" ? "Stopwatch" : text
                Accessible.checked: selected
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                onClicked: {
                    if (selected) return
                    if (modelData === "alarm") {
                        page.alarmSelected = true
                    } else {
                        page.alarmSelected = false
                        if (page.session.mode !== modelData)
                            page.session.reset(modelData)
                    }
                }
            }
        }
        Rectangle {
            x: modes.selectedIndex * modes.tabWidth + (modes.tabWidth - width) / 2
            anchors.bottom: parent.bottom
            width: 20
            height: 2
            radius: 1
            color: modes.activeInk
            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
    }

    Item {
        anchors.fill: parent
        opacity: page.alarm?.ringing ? 0 : 1 - page.alarmReveal
        visible: opacity > 0
        enabled: !page.alarmMode

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 22 + 4 * (1 - page.sessionLayout)
            height: modes.height
            opacity: Math.max(0, (page.sessionLayout - 0.24) / 0.76)
            visible: opacity > 0
            text: page.session.finished ? page.session.completionTitle
                : (page.timerMode ? "Watch" : "Focus")
                    + (page.paused ? " · Paused" : "")
            font.family: page.fontFamily
            font.pixelSize: 12
            font.weight: Font.Normal
            color: "#a59f98"
            verticalAlignment: Text.AlignVCenter
        }

        Item {
            id: digits

            property real fractionReveal: page.timerMode && !page.ready ? 1 : 0
            readonly property real fractionWidth: (Math.ceil(fractionMetrics.advanceWidth) + 1) * fractionReveal
            readonly property real fractionGap: 4 * fractionReveal
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -3 * (1 - page.sessionLayout)
            width: Math.max(1, page.width - 2 * page.readyInset)
            height: 62

            Behavior on fractionReveal {
                NumberAnimation { duration: 180; easing.type: Easing.InOutSine }
            }

            TextMetrics {
                id: readoutMetrics
                font: readout.font
                text: readout.text
            }

            TextMetrics {
                id: fractionMetrics
                font: fraction.font
                text: ".00"
            }

            Item {
                anchors.centerIn: parent
                width: readout.width + digits.fractionWidth + digits.fractionGap
                height: digits.height

                Text {
                    id: readout

                    width: Math.max(1, Math.min(Math.ceil(readoutMetrics.advanceWidth) + 2,
                        digits.width - digits.fractionWidth - digits.fractionGap))
                    height: digits.height
                    text: page.session.displayTime
                    font.family: timerFont.status === FontLoader.Ready ? timerFont.name : page.fontFamily
                    font.pixelSize: 51
                    font.weight: Font.Normal
                    font.variableAxes: timerFont.status === FontLoader.Ready ? ({ "wght": 450 }) : ({})
                    font.letterSpacing: -0.55
                    font.features: ({ "tnum": 1 })
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 20
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    color: page.foreground
                }

                Text {
                    id: fraction
                    x: readout.width + digits.fractionGap
                    anchors.baseline: readout.baseline
                    opacity: digits.fractionReveal
                    visible: opacity > 0
                    clip: true
                    width: digits.fractionWidth
                    text: "." + page.session.displayFraction
                    font.family: page.fontFamily
                    font.pixelSize: 19
                    font.weight: Font.Normal
                    font.features: ({ "tnum": 1 })
                    color: "#a19b94"
                }
            }
        }

        Controls.Button {
            id: play

            opacity: page.ready || page.session.finished ? 1 : 0
            visible: opacity > 0
            enabled: page.ready || page.session.finished
            Behavior on opacity {
                NumberAnimation { duration: 180; easing.type: Easing.InOutSine }
            }

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: page.session.finished ? 41 : 0
            anchors.top: digits.bottom
            anchors.topMargin: 7
            width: 90; height: 30
            text: page.session.finished ? "Restart" : "Start"
            padding: 0
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: page.session.finished ? page.session.nextAction : "Start"
            onClicked: page.session.primaryAction()
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            background: Rectangle {
                radius: 10
                color: play.down ? "#29342d" : play.hovered ? "#344138" : "#252d27"
                Behavior on color { ColorAnimation { duration: 140 } }
            }
            contentItem: Item {
                Row {
                    anchors.centerIn: parent
                    spacing: 7
                    Shape {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 11; height: 12
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: page.accent
                            PathSvg { path: "M2 1 Q1 1 1 2 V10 Q1 11 2 11 L10 6 Z" }
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: play.text
                        font.family: page.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Normal
                        color: page.accent
                    }
                }
            }
        }

        // The explicit buttons sit above the panel-wide tap target.
        Item {
            anchors.fill: parent
            visible: page.session.running || page.paused
            Accessible.role: Accessible.Button
            Accessible.name: page.paused ? "Resume session" : "Pause session"
            Accessible.onPressAction: if (page.enabled && visible) page.session.primaryAction()

            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: page.session.primaryAction() }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: page.session.finished ? -(play.width + spacing) / 2 : 0
            anchors.top: digits.bottom
            anchors.topMargin: 8 + 5 * (1 - opacity)
            spacing: 8
            opacity: page.paused || page.session.finished ? 1 : 0
            visible: opacity > 0
            enabled: page.paused || page.session.finished
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Repeater {
                model: page.session.finished ? ["Reset"] : ["Resume", "Reset"]

                Controls.Button {
                    id: action

                    required property string modelData
                    readonly property bool resumes: modelData === "Resume"
                    text: modelData
                    width: 74
                    height: 28
                    padding: 0
                    hoverEnabled: true
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onClicked: {
                        if (resumes)
                            page.session.primaryAction()
                        else
                            page.session.reset(page.session.mode)
                    }

                    background: Rectangle {
                        radius: 8
                        color: action.hovered || action.visualFocus ? "#302d29"
                            : action.resumes ? "#211f1c" : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                    contentItem: Text {
                        text: action.text
                        font.family: page.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Normal
                        color: action.hovered || action.visualFocus ? page.foreground : "#aaa49d"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }

    Loader {
        id: alarmView

        anchors.fill: parent
        active: !!page.alarm
        opacity: page.alarm?.ringing ? 1 : page.alarmReveal
        visible: opacity > 0
        enabled: page.alarmMode
        sourceComponent: AlarmPanel {
            alarm: page.alarm
            fontFamily: page.fontFamily
            digitsFamily: timerFont.status === FontLoader.Ready ? timerFont.name : page.fontFamily
            use24Hour: page.use24Hour
        }
    }
}
