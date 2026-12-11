pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: guide

    required property color accent
    required property string mood
    required property bool animate
    required property bool speaking
    required property int wordBeat
    property string spokenWord: ""
    property bool acting: false
    property bool reactToMood: true
    property real glance: 0
    property real glanceDown: glance
    property real squash: 0
    property real lean: 0
    property real gesture: 0
    property real wave: 0
    readonly property real vowelHeight: /^[mbpfv]/i.test(spokenWord) ? 2.5
        : /[ou]/i.test(spokenWord) ? 6.3 : 4.4
    readonly property real vowelWidth: /[ou]/i.test(spokenWord) ? -2.7
        : /[ei]/i.test(spokenWord) ? 2.6 : 0

    readonly property var expressions: ({
        hello: { eyes: 1, smile: 7, mouth: 4, brow: 2, tilt: -4, cheeks: 0.39 },
        curious: { eyes: 0.98, smile: 3, mouth: 1, brow: 4, tilt: 8, cheeks: 0.15 },
        music: { eyes: 0.2, smile: 7, mouth: 3, brow: 1, tilt: -7, cheeks: 0.33 },
        calm: { eyes: 0.09, smile: 4, mouth: 0, brow: 0, tilt: 0, cheeks: 0.21 },
        surprise: { eyes: 1.3, smile: 0, mouth: 8, brow: 6, tilt: 3, cheeks: 0.18 },
        deadpan: { eyes: 0.62, smile: 0, mouth: 0, brow: 2, tilt: 1, cheeks: 0.12 },
        goodbye: { eyes: 0.13, smile: 10, mouth: 7, brow: 2, tilt: -3, cheeks: 0.5 },
        smirk: { eyes: 0.68, smile: 4, mouth: 0, brow: 3, tilt: -3, cheeks: 0.20 }
    })
    readonly property var expression: expressions[mood] ?? expressions.hello
    readonly property real drawingScale: Math.min(width / 190, height / 165)

    onMoodChanged: if (animate && reactToMood) react.restart()
    onAnimateChanged: if (animate) react.restart()
    onWordBeatChanged: if (speaking) speech.restart()

    Item {
        anchors.centerIn: parent
        width: 190
        height: 165
        scale: guide.drawingScale

        Rectangle {
            x: 57
            y: 127
            width: 82
            height: 8
            radius: height / 2
            color: "#0c0a11"
        }

        Item {
            id: body
            anchors.fill: parent
            rotation: guide.expression.tilt + (guide.acting ? 0 : guide.lean)
            transform: [
                Scale {
                    origin.x: 99
                    origin.y: 124
                    xScale: 1 + guide.squash * 0.48
                    yScale: 1 - guide.squash
                },
                Rotation {
                    origin.x: 99
                    origin.y: 124
                    angle: guide.acting ? guide.lean : 0
                },
                Rotation {
                    origin.x: 95
                    origin.y: 84
                    angle: guide.mood === "music" ? floatOffset.y * 1.6 : 0
                },
                Translate { id: floatOffset },
                Translate { id: hopOffset }
            ]

            Behavior on rotation { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

            SequentialAnimation {
                id: react
                NumberAnimation { target: hopOffset; property: "y"; to: 3; duration: 75 }
                NumberAnimation {
                    target: hopOffset
                    property: "y"
                    to: guide.mood === "goodbye" ? -13 : guide.mood === "surprise" ? -9 : -5
                    duration: 155
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: hopOffset
                    property: "y"
                    to: 0
                    duration: 380
                    easing.type: Easing.OutBack
                }
            }

            SequentialAnimation {
                running: guide.animate && !guide.acting
                loops: Animation.Infinite
                NumberAnimation { target: floatOffset; property: "y"; to: -5; duration: 1500; easing.type: Easing.InOutSine }
                NumberAnimation { target: floatOffset; property: "y"; to: 3; duration: 1500; easing.type: Easing.InOutSine }
            }

            Canvas {
                id: silhouette
                anchors.fill: parent
                function drawIslu(ctx) {
                    const fabric = ctx.createLinearGradient(59, 38, 123, 128)
                    fabric.addColorStop(0, "#666077")
                    fabric.addColorStop(0.52, "#4a455c")
                    fabric.addColorStop(1, "#332f43")
                    ctx.fillStyle = "#322e42"
                    for (const x of [68, 107]) {
                        ctx.beginPath()
                        ctx.ellipse(x, 116, 23, 12)
                        ctx.fill()
                    }

                    ctx.beginPath()
                    ctx.moveTo(55, 81)
                    ctx.bezierCurveTo(49, 66, 52, 54, 59, 41)
                    ctx.quadraticCurveTo(64, 33, 73, 49)
                    ctx.quadraticCurveTo(97, 41, 116, 49)
                    ctx.quadraticCurveTo(132, 34, 138, 42)
                    ctx.quadraticCurveTo(143, 53, 141, 65)
                    ctx.bezierCurveTo(151, 83, 144, 110, 128, 119)
                    ctx.bezierCurveTo(115, 127, 76, 128, 63, 115)
                    ctx.quadraticCurveTo(49, 102, 55, 81)
                    ctx.closePath()
                    ctx.fillStyle = fabric
                    ctx.fill()
                    ctx.strokeStyle = "#898196"
                    ctx.lineWidth = 1
                    ctx.stroke()

                    const faceFill = ctx.createLinearGradient(73, 64, 129, 111)
                    faceFill.addColorStop(0, "#f0e6e6")
                    faceFill.addColorStop(1, "#c9b9cb")
                    ctx.beginPath()
                    ctx.moveTo(64, 88)
                    ctx.bezierCurveTo(63, 70, 77, 65, 90, 65)
                    ctx.quadraticCurveTo(99, 66, 106, 65)
                    ctx.bezierCurveTo(123, 64, 137, 71, 135, 90)
                    ctx.bezierCurveTo(134, 107, 120, 112, 100, 112)
                    ctx.bezierCurveTo(80, 112, 66, 106, 64, 88)
                    ctx.closePath()
                    ctx.fillStyle = faceFill
                    ctx.fill()
                }

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    if (guide.acting) {
                        drawIslu(ctx)
                        return
                    }
                    const fill = ctx.createLinearGradient(57, 39, 134, 125)
                    fill.addColorStop(0, Qt.lighter(guide.accent, 1.13))
                    fill.addColorStop(0.42, guide.accent)
                    fill.addColorStop(1, Qt.darker(guide.accent, 1.72))
                    ctx.beginPath()
                    ctx.moveTo(47, 91)
                    ctx.bezierCurveTo(44, 73, 56, 63, 68, 57)
                    ctx.bezierCurveTo(82, 50, 84, 30, 103, 34)
                    ctx.bezierCurveTo(120, 36, 139, 57, 145, 76)
                    ctx.bezierCurveTo(155, 109, 130, 127, 99, 127)
                    ctx.bezierCurveTo(76, 128, 50, 119, 47, 91)
                    ctx.closePath()
                    ctx.fillStyle = fill
                    ctx.fill()
                    ctx.strokeStyle = Qt.alpha("#fff4ff", 0.38)
                    ctx.lineWidth = 1
                    ctx.stroke()

                    ctx.beginPath()
                    ctx.moveTo(61, 76)
                    ctx.bezierCurveTo(65, 68, 79, 66, 86, 52)
                    ctx.strokeStyle = Qt.alpha("#ffffff", 0.60)
                    ctx.lineWidth = 2
                    ctx.lineCap = "round"
                    ctx.stroke()
                }

                Connections {
                    target: guide
                    function onAccentChanged() { silhouette.requestPaint() }
                }
            }

            Canvas {
                id: hands
                anchors.fill: parent
                visible: guide.acting

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    ctx.lineWidth = 8
                    ctx.lineCap = "round"
                    ctx.strokeStyle = "#575168"
                    const reach = guide.gesture
                    const wave = guide.wave
                    const rightX = 148 + 12 * reach
                    const rightY = 106 + 16 * reach
                    const leftX = 48 + 4 * wave
                    const leftY = 106 - 44 * wave
                    ctx.beginPath()
                    ctx.moveTo(57, 95)
                    ctx.quadraticCurveTo(51, 100 - 18 * wave, leftX, leftY)
                    ctx.moveTo(139, 94)
                    ctx.quadraticCurveTo(145 + 6 * reach, 101 + 9 * reach, rightX, rightY)
                    ctx.stroke()
                    ctx.fillStyle = "#b6a7bf"
                    for (const tip of [[leftX, leftY], [rightX, rightY]]) {
                        ctx.beginPath()
                        ctx.ellipse(tip[0] - 4.5, tip[1] - 5, 9, 10)
                        ctx.fill()
                    }
                }

                Connections {
                    target: guide
                    function onGestureChanged() { hands.requestPaint() }
                    function onWaveChanged() { hands.requestPaint() }
                    function onAccentChanged() { hands.requestPaint() }
                }
            }

            Canvas {
                id: face
                anchors.fill: parent

                property real openness: guide.expression.eyes
                property real smile: guide.expression.smile
                property real mouth: guide.expression.mouth
                property real syllable: 0
                property real shapeWidth: guide.speaking ? guide.vowelWidth : 0
                property real brows: guide.expression.brow
                property real blush: guide.expression.cheeks
                property real blink: 1
                property real wink: 1
                property real gazeX: guide.acting ? guide.glance * 6 : look.hovered ? (look.point.position.x - 95) * 0.038 : 0
                property real gazeY: guide.acting ? guide.glanceDown * 3 : look.hovered ? (look.point.position.y - 80) * 0.028 : 0
                property real smirk: guide.mood === "smirk" ? 2 : 0

                onOpennessChanged: requestPaint()
                onSmileChanged: requestPaint()
                onMouthChanged: requestPaint()
                onSyllableChanged: requestPaint()
                onShapeWidthChanged: requestPaint()
                onBrowsChanged: requestPaint()
                onBlushChanged: requestPaint()
                onBlinkChanged: requestPaint()
                onWinkChanged: requestPaint()
                onGazeXChanged: requestPaint()
                onGazeYChanged: requestPaint()
                onSmirkChanged: requestPaint()

                Behavior on openness { NumberAnimation { duration: 230 } }
                Behavior on smile { NumberAnimation { duration: 230 } }
                Behavior on mouth { NumberAnimation { duration: 230 } }
                Behavior on shapeWidth { NumberAnimation { duration: 90 } }
                Behavior on brows { NumberAnimation { duration: 230 } }
                Behavior on blush { NumberAnimation { duration: 230 } }
                Behavior on gazeX { SmoothedAnimation { velocity: 26 } }
                Behavior on gazeY { SmoothedAnimation { velocity: 26 } }
                Behavior on smirk { NumberAnimation { duration: 180 } }

                function drawEye(ctx, x, y, open) {
                    const height = 6 * open
                    ctx.beginPath()
                    ctx.moveTo(x - 3.2, y)
                    ctx.bezierCurveTo(x - 3.2, y - 2.5 - height, x + 3.2, y - 2.5 - height, x + 3.2, y)
                    ctx.bezierCurveTo(x + 3.2, y - 2.3 + height, x - 3.2, y - 2.3 + height, x - 3.2, y)
                    ctx.closePath()
                    ctx.fillStyle = "#342342"
                    ctx.fill()

                    if (open > 0.48) {
                        ctx.beginPath()
                        ctx.ellipse(x - 1.75, y - height * 0.62, 2.35, 2.5)
                        ctx.fillStyle = Qt.alpha("#fff3ff", Math.min(1, open))
                        ctx.fill()
                    }
                }

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const x = 100 + gazeX
                    const y = 79 + gazeY
                    ctx.lineCap = "round"

                    for (const side of [-1, 1]) {
                        const eyeX = x + side * 15
                        const cheekX = x + side * 24
                        const pink = ctx.createRadialGradient(cheekX, y + 10, 1, cheekX, y + 10, 10)
                        pink.addColorStop(0, Qt.alpha("#f86d9e", blush))
                        pink.addColorStop(1, Qt.alpha("#f86d9e", 0))
                        ctx.fillStyle = pink
                        ctx.fillRect(cheekX - 10, y, 20, 20)

                        const arch = y - 9 - brows - (side === 1 ? brows * 0.4 : 0)
                        ctx.beginPath()
                        ctx.moveTo(eyeX - 3, arch + 1.2)
                        ctx.quadraticCurveTo(eyeX, arch - 1.6, eyeX + 3.8, arch + 0.8)
                        ctx.strokeStyle = Qt.alpha("#493452", Math.min(0.72, brows / 5))
                        ctx.lineWidth = 1.45
                        ctx.stroke()
                        drawEye(ctx, eyeX, y, openness * blink * (side === 1 ? wink : 1))
                    }

                    const lipY = y + 14
                    const opening = mouth + syllable
                    const corner = 3.5 + smile * 0.66 - syllable * 0.12 + shapeWidth
                    ctx.beginPath()
                    ctx.moveTo(x - corner, lipY)
                    ctx.quadraticCurveTo(x, lipY + smile * 0.62 - opening * 0.65, x + corner, lipY - smirk)
                    ctx.quadraticCurveTo(x, lipY + smile * 0.62 + opening * 1.55 + 1, x - corner, lipY)
                    ctx.closePath()
                    ctx.fillStyle = "#482b50"
                    ctx.fill()
                }

                HoverHandler { id: look }

                SequentialAnimation {
                    id: speech
                    NumberAnimation {
                        target: face
                        property: "syllable"
                        to: guide.acting ? guide.vowelHeight : guide.wordBeat % 3 === 0 ? 3.4 : 2
                        duration: 56
                        easing.type: Easing.OutQuad
                    }
                    NumberAnimation {
                        target: face
                        property: "syllable"
                        to: 0
                        duration: 115
                        easing.type: Easing.InOutSine
                    }
                }

                SequentialAnimation {
                    running: guide.animate
                    loops: Animation.Infinite
                    PauseAnimation { duration: 3130 }
                    NumberAnimation { target: face; property: "blink"; to: 0.07; duration: 74 }
                    NumberAnimation { target: face; property: "blink"; to: 1; duration: 142 }
                    PauseAnimation { duration: 1030 }
                }

                SequentialAnimation {
                    running: guide.animate && !guide.acting && guide.mood === "hello"
                    onStopped: face.wink = 1
                    PauseAnimation { duration: 740 }
                    NumberAnimation { target: face; property: "wink"; to: 0.05; duration: 125 }
                    PauseAnimation { duration: 155 }
                    NumberAnimation { target: face; property: "wink"; to: 1; duration: 185 }
                }
            }
        }

    }
}
