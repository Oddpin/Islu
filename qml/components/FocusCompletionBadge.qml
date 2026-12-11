pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property bool active: false
    property string label: ""
    property string fontFamily: ""

    property string mode: "focus"

    property color textColor: "#ECECEC"
    property int pixelSize: 13

    // Lock the mode for this animation.
    property string latchedMode: "focus"
    readonly property bool isBreak: latchedMode === "break"
    readonly property color accent: isBreak ? "#a8e4c8" : "#c9bafa"
    readonly property real elapsed: motion.clock

    readonly property int focusLead: 120
    readonly property int focusStagger: 12
    readonly property int focusLetter: 240
    readonly property real textOffset: mark.width + 10

    implicitWidth: Math.ceil(textOffset + (isBreak ? metrics.advanceWidth : row.implicitWidth))
    implicitHeight: Math.ceil(Math.max(mark.height, metrics.height))
    width: implicitWidth
    height: implicitHeight

    TextMetrics {
        id: metrics
        text: root.label
        font.family: root.fontFamily
        font.pixelSize: root.pixelSize
        font.weight: Font.Medium
        font.letterSpacing: 0.2
    }

    function outQuart(p) { return 1 - Math.pow(1 - p, 4) }
    function outSine(p) { return Math.sin(p * Math.PI / 2) }
    function inOutSine(p) { return -(Math.cos(Math.PI * p) - 1) / 2 }
    function inOutQuad(p) { return p < 0.5 ? 2 * p * p : 1 - Math.pow(-2 * p + 2, 2) / 2 }
    function clamp01(v) { return Math.max(0, Math.min(1, v)) }
    function cue(start: real, end: real): real { return clamp01((motion.clock - start) / (end - start)) }

    QtObject {
        id: motion
        property real clock: 0
        property real presence: 0
        property real exitDrift: 0
    }

    function entranceDuration() {
        var n = Math.max(1, label.length)
        return isBreak
            ? 1170
            : Math.max(760, focusLead + (n - 1) * focusStagger + focusLetter)
    }

    function enter() {
        exitFocusAnim.stop()
        exitBreakAnim.stop()
        clockAnim.stop()

        latchedMode = (mode === "break") ? "break" : "focus"

        motion.clock = 0
        motion.exitDrift = 0
        motion.presence = 1

        var total = entranceDuration()
        clockAnim.to = total
        clockAnim.duration = total
        clockAnim.start()
    }

    function leave() {
        clockAnim.stop()
        if (motion.presence <= 0)
            return
        if (isBreak)
            exitBreakAnim.start()
        else
            exitFocusAnim.start()
    }

    function resetState() {
        motion.clock = 0
        motion.presence = 0
        motion.exitDrift = 0
    }

    onActiveChanged: active ? enter() : leave()
    Component.onCompleted: if (active) enter()

    NumberAnimation {
        id: clockAnim
        target: motion
        property: "clock"
        from: 0
        easing.type: Easing.Linear
    }

    ParallelAnimation {
        id: exitFocusAnim

        NumberAnimation {
            target: motion
            property: "presence"
            to: 0
            duration: 160
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: motion
            property: "exitDrift"
            to: -2
            duration: 160
            easing.type: Easing.InQuad
        }

        onFinished: root.resetState()
    }

    ParallelAnimation {
        id: exitBreakAnim

        NumberAnimation {
            target: motion
            property: "presence"
            to: 0
            duration: 240
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: motion
            property: "exitDrift"
            to: -2
            duration: 240
            easing.type: Easing.InOutSine
        }

        onFinished: root.resetState()
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: motion.presence
        visible: motion.presence > 0

        Item {
            id: mark

            width: 26
            height: width
            y: (root.height - height) / 2 + motion.exitDrift
            opacity: root.outSine(root.cue(0, root.isBreak ? 310 : 125))

            Rectangle {
                anchors.fill: parent
                radius: 8
                color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, root.isBreak ? 0.13 : 0.18)
                scale: root.isBreak ? 0.86 + 0.14 * root.outSine(root.cue(0, 470))
                    : 0.76 + 0.24 * root.outQuart(root.cue(0, 210))
                        + 0.08 * Math.sin(Math.PI * root.cue(245, 490))
            }

            Repeater {
                model: root.isBreak ? 0 : 2

                Rectangle {
                    required property int index
                    readonly property real convergence: root.outQuart(root.cue(10, 205))

                    x: index === 0 ? 3 + convergence * 5 : 19 - convergence * 5
                    y: 12
                    width: 4
                    height: 1.2
                    radius: height / 2
                    color: root.accent
                    opacity: 1 - root.inOutQuad(root.cue(125, 245))
                }
            }

            Shape {
                anchors.fill: parent
                visible: !root.isBreak
                opacity: root.outQuart(root.cue(155, 235))
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    id: check

                    readonly property real lower: root.outQuart(root.cue(155, 245))
                    readonly property real upper: root.outQuart(root.cue(230, 405))

                    strokeWidth: 1.9
                    strokeColor: root.accent
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    startX: 7.8
                    startY: 13.5
                    PathLine { x: 7.8 + 3.4 * check.lower; y: 13.5 + 3.3 * check.lower }
                    PathLine { x: 7.8 + 3.4 * check.lower + 6.8 * check.upper; y: 13.5 + 3.3 * check.lower - 7.5 * check.upper }
                }
            }

            Shape {
                id: returnGlyph

                readonly property real fold: root.inOutQuad(root.cue(105, 465))

                anchors.fill: parent
                visible: root.isBreak
                scale: 0.88 + 0.12 * root.outQuart(root.cue(0, 415))
                    + 0.09 * Math.sin(Math.PI * root.cue(345, 610))
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: -1
                    fillColor: root.accent
                    startX: 9 + 1.2 * returnGlyph.fold
                    startY: 8 - 0.6 * returnGlyph.fold
                    PathLine { x: 11 + 8.2 * returnGlyph.fold; y: 8 + 5 * returnGlyph.fold }
                    PathLine { x: 11 + 7.8 * returnGlyph.fold; y: 18 - 4.8 * returnGlyph.fold }
                    PathLine { x: 9 + 1.2 * returnGlyph.fold; y: 18 - 4.8 * returnGlyph.fold }
                }

                ShapePath {
                    strokeWidth: -1
                    fillColor: root.accent
                    startX: 15 - 4.8 * returnGlyph.fold
                    startY: 8 + 4.8 * returnGlyph.fold
                    PathLine { x: 17 + 1.8 * returnGlyph.fold; y: 8 + 4.8 * returnGlyph.fold }
                    PathLine { x: 17 + 2.2 * returnGlyph.fold; y: 18 - 5 * returnGlyph.fold }
                    PathLine { x: 15 - 4.8 * returnGlyph.fold; y: 18 + 0.6 * returnGlyph.fold }
                }
            }
        }

        Text {
            readonly property real arrival: root.outQuart(root.cue(245, 640))

            x: root.textOffset - 6 * (1 - arrival)
            y: (root.height - height) / 2 + motion.exitDrift
            visible: root.isBreak
            opacity: root.inOutSine(root.cue(220, 610))
            text: root.label
            color: root.textColor
            font.family: root.fontFamily
            font.pixelSize: root.pixelSize
            font.weight: Font.Medium
            font.letterSpacing: 0.2
        }

        Row {
            id: row
            x: root.textOffset
            y: 0
            spacing: 0

            Repeater {
                model: root.isBreak ? 0 : root.label.length

                delegate: Item {
                    id: cell

                    required property int index
                    readonly property string ch: root.label.charAt(index)

                    readonly property real startMs: root.focusLead + index * root.focusStagger
                    readonly property real p: root.clamp01((motion.clock - startMs) / root.focusLetter)

                    width: ch === " " ? Math.round(root.pixelSize * 0.28) : Math.ceil(glyph.implicitWidth)
                    height: root.height

                    clip: p < 1

                    Text {
                        id: glyph
                        text: cell.ch
                        color: root.textColor
                        font.family: root.fontFamily
                        font.pixelSize: root.pixelSize
                        font.weight: Font.Medium
                        font.letterSpacing: 0.2
                        wrapMode: Text.NoWrap

                        opacity: Math.min(1, cell.p * 4)

                        y: Math.round(
                            (root.height - implicitHeight) / 2
                            + (1 - root.outQuart(cell.p)) * root.height
                            + motion.exitDrift)
                    }
                }
            }
        }

        Rectangle {
            id: hairline

            readonly property real drawn: root.outQuart(root.clamp01(motion.clock / 170))
            readonly property real retracted: root.inOutQuad(root.clamp01((motion.clock - 150) / 260))

            height: 1
            radius: 0.5
            color: root.textColor
            opacity: 0.5
            x: row.x + Math.round(row.width * retracted)
            y: Math.ceil((root.height + metrics.height) / 2) - 1
            width: Math.max(0, Math.round(row.width * drawn) - (x - row.x))
            visible: !root.isBreak && width > 0
        }
    }
}
