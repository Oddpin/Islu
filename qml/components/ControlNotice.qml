import QtQuick

Item {
    id: notice

    required property string kind
    required property real level
    required property bool muted
    required property string fontFamily

    readonly property bool brightness: kind === "brightness"
    readonly property bool silenced: !brightness && muted
    readonly property int value: silenced ? 0 : Math.round(level)
    readonly property real targetWidth: 192

    readonly property real normalizedLevel: Math.max(0, Math.min(1, value / 100))
    property real illustratedLevel: normalizedLevel

    Accessible.name: brightness ? "Brightness " + value + " percent"
        : silenced ? "Volume muted" : "Volume " + value + " percent"

    Behavior on illustratedLevel {
        SmoothedAnimation {
            velocity: 0.38
            duration: 160
            maximumEasingTime: 75
            reversingMode: SmoothedAnimation.Immediate
        }
    }

    onIllustratedLevelChanged: if (!brightness) glyph.requestPaint()
    onBrightnessChanged: glyph.requestPaint()
    onSilencedChanged: glyph.requestPaint()
    onVisibleChanged: if (visible) glyph.requestPaint()

    Row {
        anchors.centerIn: parent
        spacing: 9

        Item {
            width: 24
            height: width

            Canvas {
                id: glyph
                anchors.centerIn: parent
                width: 22
                height: width
                antialiasing: true

                function line(ctx, x1, y1, x2, y2): void {
                    ctx.beginPath()
                    ctx.moveTo(x1, y1)
                    ctx.lineTo(x2, y2)
                    ctx.stroke()
                }

                function drawSun(ctx): void {
                    ctx.strokeStyle = "#d2c2ac"
                    ctx.lineWidth = 1.45
                    ctx.beginPath()
                    ctx.arc(0, 0, 3.4, 0, 2 * Math.PI)
                    ctx.stroke()

                    for (let ray = 0; ray < 8; ray++) {
                        line(ctx, 6.0, 0, 8.0, 0)
                        ctx.rotate(Math.PI / 4)
                    }
                }

                function drawSpeaker(ctx, level): void {
                    ctx.strokeStyle = "#d0d2d5"
                    ctx.lineWidth = 1.45
                    ctx.lineJoin = "round"
                    ctx.beginPath()
                    ctx.moveTo(-7.5, -2.75)
                    ctx.lineTo(-4.25, -2.75)
                    ctx.lineTo(-0.5, -6.25)
                    ctx.lineTo(-0.5, 6.25)
                    ctx.lineTo(-4.25, 2.75)
                    ctx.lineTo(-7.5, 2.75)
                    ctx.closePath()
                    ctx.stroke()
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
                        drawSun(ctx)
                    else
                        drawSpeaker(ctx, notice.illustratedLevel)
                }
            }
        }

        Item {
            width: 88
            height: 24
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 4
                radius: height / 2
                color: "#35363b"

                Rectangle {
                    width: parent.width * notice.illustratedLevel
                    height: parent.height
                    radius: height / 2
                    visible: width > 0
                    color: notice.brightness ? "#c4b6a4" : "#b6bfc5"
                }
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                id: digits
                width: 28
                horizontalAlignment: Text.AlignRight
                text: notice.value
                font.family: notice.fontFamily
                font.pixelSize: 15
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
                color: "#dedfe1"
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
