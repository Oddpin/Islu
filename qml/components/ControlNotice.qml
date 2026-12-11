import QtQuick

Item {
    id: notice

    required property string kind
    required property real level
    required property bool muted
    required property int revision
    required property string fontFamily

    readonly property bool brightness: kind === "brightness"
    readonly property bool silenced: !brightness && muted
    readonly property int value: silenced ? 0 : Math.round(level)

    property real illustratedLevel: value / 100
    property real keyTravel: 0

    Accessible.name: brightness ? "Brightness " + value + " percent"
        : silenced ? "Volume muted" : "Volume " + value + " percent"

    onRevisionChanged: keyMotion.restart()

    Behavior on illustratedLevel {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    SequentialAnimation {
        id: keyMotion
        NumberAnimation {
            target: notice
            property: "keyTravel"
            to: 1
            duration: 55
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: notice
            property: "keyTravel"
            to: 0
            duration: 175
            easing.type: Easing.OutCubic
        }
    }

    onIllustratedLevelChanged: glyph.requestPaint()
    onBrightnessChanged: glyph.requestPaint()
    onSilencedChanged: glyph.requestPaint()
    onVisibleChanged: if (visible) glyph.requestPaint()

    Row {
        anchors.centerIn: parent
        spacing: 12

        Rectangle {
            width: 30
            height: width
            radius: 9
            color: notice.brightness ? "#302a24" : "#282630"

            Canvas {
                id: glyph
                anchors.centerIn: parent
                width: 24
                height: width
                antialiasing: true
                scale: 1 - 0.09 * notice.keyTravel

                function line(ctx, x1, y1, x2, y2): void {
                    ctx.beginPath()
                    ctx.moveTo(x1, y1)
                    ctx.lineTo(x2, y2)
                    ctx.stroke()
                }

                function drawSun(ctx, level): void {
                    ctx.strokeStyle = "#e3c6a0"
                    ctx.lineWidth = 1.35
                    ctx.beginPath()
                    ctx.arc(0, 0, 3.25 + 0.9 * level, 0, 2 * Math.PI)
                    ctx.stroke()

                    ctx.rotate((level - 0.5) * Math.PI / 4)
                    for (let ray = 0; ray < 8; ray++) {
                        line(ctx, 6.15, 0, 7.5 + 1.6 * level, 0)
                        ctx.rotate(Math.PI / 4)
                    }
                }

                function drawSpeaker(ctx, level): void {
                    ctx.fillStyle = "#d5d0df"
                    ctx.beginPath()
                    ctx.moveTo(-8, -3)
                    ctx.lineTo(-4.5, -3)
                    ctx.lineTo(0, -7)
                    ctx.lineTo(0, 7)
                    ctx.lineTo(-4.5, 3)
                    ctx.lineTo(-8, 3)
                    ctx.closePath()
                    ctx.fill()

                    ctx.strokeStyle = "#d5d0df"
                    ctx.lineWidth = 1.4
                    if (notice.silenced) {
                        line(ctx, 4, -2, 8, 2)
                        line(ctx, 8, -2, 4, 2)
                        return
                    }
                    for (let wave = 0; wave < 2; wave++) {
                        const amount = Math.max(0, Math.min(1, 2 * level - wave))
                        if (amount <= 0)
                            continue
                        const angle = 0.46 + 0.39 * amount
                        ctx.globalAlpha = Math.min(1, amount * 2)
                        ctx.beginPath()
                        ctx.arc(-0.5, 0, 4 + wave * 3.4, -angle, angle)
                        ctx.stroke()
                    }
                }

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    ctx.clearRect(0, 0, width, height)
                    ctx.translate(width / 2, height / 2)
                    ctx.lineCap = "round"
                    if (notice.brightness)
                        drawSun(ctx, notice.illustratedLevel)
                    else
                        drawSpeaker(ctx, notice.illustratedLevel)
                }
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                id: digits
                width: 34
                horizontalAlignment: Text.AlignRight
                text: notice.value
                font.family: notice.fontFamily
                font.pixelSize: 18
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
                color: "#dad6e1"
            }

            Text {
                anchors.baseline: digits.baseline
                text: "%"
                font.family: notice.fontFamily
                font.pixelSize: 10
                color: "#a6a1af"
            }
        }
    }
}
