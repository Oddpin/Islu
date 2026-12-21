pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "DawnPalette.js" as DawnPalette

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
    property bool batteryPluggedIn: false
    property bool batteryCharging: false
    property bool compactCountdown: false
    property real detailsOpacity: 1
    property color compactColor: "#f3f3f7"
    property real savedProgress: 0

    property real contentOffset: 0
    property string homeTheme: ""
    readonly property real lowOpacityContrast: Math.max(0, Math.min(1, (0.85 - panelOpacity) / 0.35))
    readonly property color secondaryInk: Qt.tint("#bcb5ae", Qt.alpha("#f2ede9", 0.42 * lowOpacityContrast))
    readonly property color tertiaryInk: Qt.tint("#ada6a0", Qt.alpha("#f2ede9", 0.48 * lowOpacityContrast))
    property real surfaceRadius: Math.min(28, width / 2, height / 2)
    readonly property var skyColors: ({
        earlyMorning: DawnPalette.sky,
        morning: ["#883a3733", "#80514c43", "#7d6b604e", "#88564f46"],
        afternoon: ["#886e6356", "#866c6154", "#80685d50", "#805b534a"],
        evening: ["#8b463665", "#7a674666", "#848f5157", "#89744a48"],
        night: ["#a21b2a50", "#90303d68", "#80505a87", "#86252d50"],
        midnight: ["#ed0c0b14", "#dd181421", "#ce211a2c", "#ea100e19"]
    })[homeTheme] ?? ["transparent", "transparent", "transparent", "transparent"]

    property string weatherCondition: ""
    property int weatherCode: -1
    property int weatherDaylight: -1
    property real cpuTemperature: NaN
    property var quickApps: []
    property bool folderEnabled: false
    readonly property alias appFolder: folder
    readonly property real reveal: Math.max(0, Math.min(1, (expansion - 0.42) / 0.58))
    FontLoader {
        id: displayFont
        source: "../../assets/fonts/InstrumentSans.ttf"
    }

    component HomeLabel: IslandLabel {
        panelOpacity: face.panelOpacity
    }

    Rectangle {
        anchors.fill: parent
        radius: face.surfaceRadius
        opacity: face.homeTheme !== "" ? 0.9 * face.expansion * face.panelOpacity * face.detailsOpacity : 0
        visible: opacity > 0

        gradient: Gradient {
            GradientStop { position: 0; color: face.skyColors[0] }
            GradientStop { position: 0.46; color: face.skyColors[1] }
            GradientStop { position: 0.77; color: face.skyColors[2] }
            GradientStop { position: 1; color: face.skyColors[3] }
        }

        Canvas {
            id: landscape
            anchors.fill: parent
            opacity: face.reveal
            visible: opacity > 0
            onVisibleChanged: if (visible) requestPaint()

            Connections {
                target: face
                function onHomeThemeChanged() { if (landscape.visible) landscape.requestPaint() }
                function onSurfaceRadiusChanged() { if (landscape.visible) landscape.requestPaint() }
            }

            onWidthChanged: if (visible) requestPaint()
            onHeightChanged: if (visible) requestPaint()

            function paintGlow(ctx, x, y, rx, ry, color): void {
                ctx.save()
                ctx.translate(x, y)
                ctx.scale(rx, ry)
                const light = ctx.createRadialGradient(0, 0, 0, 0, 0, 1)
                light.addColorStop(0, color)
                light.addColorStop(1, "transparent")
                ctx.fillStyle = light
                ctx.fillRect(-1, -1, 2, 2)
                ctx.restore()
            }

            onPaint: {
                const ctx = getContext("2d")
                if (width <= 0 || height <= 0)
                    return

                const r = face.surfaceRadius
                ctx.reset()
                ctx.clearRect(0, 0, width, height)
                ctx.beginPath()
                ctx.moveTo(r, 0)
                ctx.arcTo(width, 0, width, r, r)
                ctx.arcTo(width, height, width - r, height, r)
                ctx.arcTo(0, height, 0, height - r, r)
                ctx.arcTo(0, 0, r, 0, r)
                ctx.closePath()
                ctx.clip()

                if (face.homeTheme === "midnight") {
                    ctx.save()
                    ctx.translate(width * 0.65, height * 0.57)
                    ctx.rotate(-0.26)
                    paintGlow(ctx, 0, 0, width * 0.46, height * 0.19,
                        "rgba(134,99,156,0.22)")
                    ctx.restore()

                    const stars = [[0.44, 0.25, 0.6], [0.57, 0.52, 0.65],
                        [0.70, 0.35, 0.75], [0.92, 0.49, 0.55]]
                    ctx.fillStyle = "rgba(217,207,230,0.42)"
                    for (const [x, y, radius] of stars) {
                        ctx.beginPath()
                        ctx.arc(width * x, height * y, radius, 0, 2 * Math.PI)
                        ctx.fill()
                    }

                    const x = width * 0.81
                    const y = height * 0.13
                    paintGlow(ctx, x, y, 9, 9, "rgba(202,180,218,0.18)")
                    ctx.beginPath()
                    ctx.moveTo(x - 2.5, y)
                    ctx.lineTo(x + 2.5, y)
                    ctx.moveTo(x, y - 2.5)
                    ctx.lineTo(x, y + 2.5)
                    ctx.lineWidth = 0.8
                    ctx.strokeStyle = "rgba(238,229,255,0.66)"
                    ctx.stroke()
                    return
                }

                if (face.homeTheme === "night") {
                    paintGlow(ctx, width * 0.84, height * 0.04, width * 0.42, height * 0.69,
                        "rgba(178,197,246,0.34)")
                    paintGlow(ctx, width * 0.78, height * 0.40, width * 0.31, height * 0.085,
                        "rgba(171,184,230,0.14)")
                    paintGlow(ctx, width * 0.40, height * 0.72, width * 0.59, height * 0.11,
                        "rgba(140,158,206,0.15)")

                    const stars = [[0.08, 0.19, 0.6], [0.44, 0.15, 0.65], [0.53, 0.25, 0.55],
                        [0.64, 0.10, 0.7], [0.70, 0.19, 0.5], [0.78, 0.14, 0.85],
                        [0.92, 0.20, 0.6], [0.95, 0.44, 0.55]]
                    ctx.fillStyle = "rgba(225,234,252,0.44)"
                    for (const [x, y, radius] of stars) {
                        ctx.beginPath()
                        ctx.arc(width * x, height * y, radius, 0, 2 * Math.PI)
                        ctx.fill()
                    }

                    ctx.scale(width, height)
                    ctx.beginPath()
                    ctx.moveTo(0, 0.91)
                    ctx.bezierCurveTo(0.13, 0.84, 0.17, 0.84, 0.30, 0.91)
                    ctx.bezierCurveTo(0.48, 1, 0.67, 0.82, 0.79, 0.87)
                    ctx.bezierCurveTo(0.87, 0.89, 0.94, 0.91, 1, 0.88)
                    ctx.lineTo(1, 1)
                    ctx.lineTo(0, 1)
                    ctx.closePath()
                    ctx.fillStyle = "rgba(18,23,44,0.43)"
                    ctx.fill()
                    return
                }

                if (face.homeTheme === "evening") {
                    paintGlow(ctx, width * 0.77, height * 0.77, width * 0.46, height * 0.36,
                        "rgba(248,142,101,0.38)")
                    paintGlow(ctx, width * 0.77, height * 0.77, width * 0.057, height * 0.104,
                        "rgba(255,196,132,0.34)")
                    paintGlow(ctx, width * 0.45, height * 0.60, width * 0.50, height * 0.06,
                        "rgba(229,135,130,0.15)")

                    ctx.scale(width, height)
                    ctx.beginPath()
                    ctx.moveTo(0, 0.95)
                    ctx.bezierCurveTo(0.15, 0.84, 0.21, 0.82, 0.30, 0.88)
                    ctx.bezierCurveTo(0.39, 0.94, 0.51, 0.95, 0.60, 0.90)
                    ctx.bezierCurveTo(0.75, 0.83, 0.88, 0.89, 1, 0.85)
                    ctx.lineTo(1, 1)
                    ctx.lineTo(0, 1)
                    ctx.closePath()
                    ctx.fillStyle = "rgba(40,28,52,0.46)"
                    ctx.fill()
                    return
                }

                if (face.homeTheme === "afternoon") {
                    const sunX = width * 0.85
                    const sunY = height * 0.11
                    const radius = Math.min(width, height) * 0.078
                    paintGlow(ctx, sunX, sunY, width * 0.30, height * 0.44,
                        "rgba(221,196,159,0.14)")
                    const disk = ctx.createRadialGradient(sunX, sunY, 0, sunX, sunY, radius)
                    disk.addColorStop(0, "rgba(241,222,191,0.44)")
                    disk.addColorStop(0.46, "rgba(238,216,180,0.37)")
                    disk.addColorStop(0.78, "rgba(232,207,167,0.19)")
                    disk.addColorStop(1, "rgba(232,207,167,0)")
                    ctx.fillStyle = disk
                    ctx.fillRect(sunX - radius, sunY - radius, radius * 2, radius * 2)

                    paintGlow(ctx, width * 0.61, height * 0.72, width * 0.32, height * 0.10,
                        "rgba(214,191,159,0.15)")
                    paintGlow(ctx, width * 0.59, height * 0.77, width * 0.24, height * 0.036,
                        "rgba(52,46,40,0.20)")
                    return
                }

                if (face.homeTheme === "morning") {
                    paintGlow(ctx, width * 0.90, height * 0.025, width * 0.32, height * 0.42,
                        "rgba(244,211,156,0.32)")
                    // Angle the light from above.
                    ctx.save()
                    ctx.translate(width * 0.79, height * 0.28)
                    ctx.rotate(-0.65)
                    paintGlow(ctx, 0, 0, width * 0.32, height * 0.12,
                        "rgba(240,209,157,0.22)")
                    paintGlow(ctx, -width * 0.025, height * 0.16, width * 0.25, height * 0.065,
                        "rgba(234,206,164,0.10)")
                    ctx.restore()
                    paintGlow(ctx, width * 0.34, height * 0.72, width * 0.47, height * 0.12,
                        "rgba(211,201,183,0.10)")
                    return
                }

                if (face.homeTheme !== "earlyMorning")
                    return

                const sunX = width * 0.66
                const horizonY = height * 0.876
                const sunRadius = Math.min(width * 0.043, height * 0.09)
                paintGlow(ctx, sunX, horizonY, width * 0.40, height * 0.27,
                    "rgba(230,153,111,0.44)")
                // Soften the rim and horizon.
                const softness = sunRadius * 0.15
                const sunrise = ctx.createLinearGradient(0, horizonY - sunRadius, 0, horizonY)
                sunrise.addColorStop(0, "rgba(255,219,174,0.15)")
                sunrise.addColorStop(1, "rgba(229,168,135,0.075)")
                ctx.fillStyle = sunrise
                for (let layer = 0; layer < 9; layer++) {
                    const offset = softness * (1 - layer / 4)
                    ctx.beginPath()
                    ctx.arc(sunX, horizonY + offset * 0.45, sunRadius + offset, Math.PI, Math.PI * 2)
                    ctx.closePath()
                    ctx.fill()
                }
                paintGlow(ctx, sunX, horizonY - sunRadius * 0.18, width * 0.28, sunRadius * 0.36,
                    "rgba(181,178,180,0.30)")
                paintGlow(ctx, width * 0.20, height * 0.71, width * 0.72, height * 0.19,
                    "rgba(158,179,192,0.22)")
                paintGlow(ctx, width * 0.77, height * 0.64, width * 0.58, height * 0.12,
                    "rgba(174,184,197,0.19)")

                ctx.scale(width, height)
                ctx.beginPath()
                ctx.moveTo(0, 0.87)
                ctx.bezierCurveTo(0.17, 0.81, 0.25, 0.82, 0.38, 0.895)
                ctx.bezierCurveTo(0.58, 0.98, 0.78, 0.77, 1, 0.84)
                ctx.lineTo(1, 1)
                ctx.lineTo(0, 1)
                ctx.closePath()
                ctx.fillStyle = "rgba(42,34,51,0.37)"
                ctx.fill()

                ctx.beginPath()
                ctx.moveTo(0, 0.94)
                ctx.bezierCurveTo(0.18, 0.88, 0.29, 0.90, 0.47, 0.95)
                ctx.bezierCurveTo(0.64, 1, 0.79, 0.92, 1, 0.895)
                ctx.lineTo(1, 1)
                ctx.lineTo(0, 1)
                ctx.closePath()
                ctx.fillStyle = "rgba(24,27,42,0.32)"
                ctx.fill()
            }
        }

    }

    Row {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -3 * face.savedProgress
        spacing: 3
        opacity: 1 - Math.min(1, face.expansion / 0.6)
        visible: opacity > 0

        HomeLabel {
            id: compactDigits
            text: face.compactTime
            width: face.compactCountdown ? Math.min(implicitWidth, Math.max(1, face.width - 20)) : implicitWidth
            fontSizeMode: face.compactCountdown ? Text.HorizontalFit : Text.FixedSize
            minimumPixelSize: 11
            color: face.compactColor
            font.family: face.compactFontFamily
            font.pixelSize: 21
            font.letterSpacing: 0.4
            font.weight: Font.DemiBold
            font.variableAxes: ({ "wght": 640 })
            font.features: ({ "tnum": 1 })
        }
        HomeLabel {
            anchors.baseline: compactDigits.baseline
            visible: !face.compactCountdown && text !== ""
            text: face.dayPeriod
            color: "#c1cad5"
            font.family: face.compactFontFamily
            font.pixelSize: 10
            font.weight: Font.Medium
        }
    }

    Item {
        anchors.fill: parent
        opacity: face.reveal * face.detailsOpacity
        visible: opacity > 0
        transform: Translate { x: face.contentOffset }

        Column {
            id: clockGroup
            x: 28
            y: face.showDate ? 24 : 32
            spacing: 3

            Row {
                id: clockRow
                spacing: 5
                HomeLabel {
                    id: fullDigits
                    text: face.time
                    font.family: displayFont.status === FontLoader.Ready ? displayFont.name : face.compactFontFamily
                    font.pixelSize: 43
                    font.weight: Font.Normal
                    font.variableAxes: ({ "wght": 480 })
                    font.letterSpacing: -1.8
                    font.features: ({ "tnum": 1 })
                    color: "#f2ede9"
                }
                HomeLabel {
                    anchors.baseline: fullDigits.baseline
                    text: face.dayPeriod
                    visible: text !== ""
                    font.family: face.compactFontFamily
                    font.pixelSize: 10
                    color: face.secondaryInk
                }
            }

            HomeLabel {
                visible: face.showDate
                text: face.date
                font.family: face.compactFontFamily
                font.pixelSize: 12
                font.weight: Font.Normal
                color: face.secondaryInk
                width: Math.max(0, (face.showWeather ? weatherGroup.x - 16 : face.width - 28) - clockGroup.x)
                elide: Text.ElideRight
            }

        }

        Column {
            id: weatherGroup
            anchors.right: parent.right
            anchors.rightMargin: 28
            y: 37
            spacing: 3
            visible: face.showWeather

            Row {
                anchors.right: parent.right
                spacing: 4

                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: face.hasTemperature && face.weatherCode >= 1 && face.weatherCode <= 3
                    width: 27
                    height: 24
                    scale: 0.82
                    opacity: 0.83 + 0.17 * face.lowOpacityContrast

                    Rectangle {
                        x: 13
                        y: 2
                        width: 10
                        height: 10
                        radius: width / 2
                        antialiasing: true
                        visible: face.weatherCode <= 2 && face.weatherDaylight === 1
                        color: "#e4bd79"
                    }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        visible: face.weatherCode <= 2 && face.weatherDaylight === 0
                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: "#c4cced"
                            PathSvg {
                                path: "M19 1 C16.7 2.5 16.7 6.1 18.8 8 C20.4 9.4 22.8 9.2 24.5 7.9 C24 10.9 21.1 13 18.2 12.5 C15.1 12 13.1 9.6 13.5 6.5 C13.8 3.8 16.1 1.4 19 1 Z"
                            }
                        }
                    }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeWidth: 1.4
                            strokeColor: "#e8e4eb"
                            fillColor: "#333647"
                            joinStyle: ShapePath.RoundJoin
                            PathSvg {
                                path: "M7 19 C4.2 19 2.4 17.3 2.4 14.9 C2.4 12.5 4.3 10.8 6.7 10.8 H7 C7.9 7.9 10.1 6.2 13 6.2 C15.8 6.2 18.2 8.1 18.9 10.8 H20 C22.6 10.8 24.5 12.5 24.5 14.9 C24.5 17.3 22.6 19 20 19 Z"
                            }
                        }
                    }
                }

                HomeLabel {
                    text: face.temperature
                    Accessible.name: face.hasTemperature ? "Temperature " + text : "Temperature unavailable"
                    font.family: displayFont.status === FontLoader.Ready ? displayFont.name : face.compactFontFamily
                    font.pixelSize: 22
                    font.weight: Font.Normal
                    font.letterSpacing: -0.65
                    color: "#d5cec8"
                }
            }

            HomeLabel {
                anchors.right: parent.right
                text: face.weatherCondition
                visible: text !== ""
                width: Math.min(110, implicitWidth)
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                font.family: face.compactFontFamily
                font.pixelSize: 11
                color: face.tertiaryInk
            }
        }

        Row {
            id: systemReadings
            anchors.left: parent.left
            anchors.leftMargin: 28
            anchors.verticalCenter: folder.verticalCenter
            spacing: 18

            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: face.showBattery
                spacing: 6

                BatteryMeter {
                    anchors.verticalCenter: parent.verticalCenter
                    level: face.batteryLevel
                    pluggedIn: face.batteryPluggedIn
                    tint: pluggedIn ? (face.batteryCharging ? "#b7d2bd" : "#aebfb1")
                        : level < 0.2 ? "#cea498" : face.tertiaryInk
                }
                HomeLabel {
                    text: Math.round(face.batteryLevel * 100) + "%"
                    Accessible.name: "Battery " + text + " " + face.batteryStatus
                    color: face.secondaryInk
                    font.family: face.compactFontFamily
                    font.pixelSize: 12
                }
            }

            Row {
                id: cpuReading

                anchors.verticalCenter: parent.verticalCenter
                visible: Number.isFinite(face.cpuTemperature)
                spacing: 5
                property color ink: Qt.tint(face.cpuTemperature < 60 ? "#a4bda0"
                    : face.cpuTemperature < 80 ? "#c9b787" : "#d49d96",
                    Qt.alpha("#f2ede9", 0.32 * face.lowOpacityContrast))
                Behavior on ink { ColorAnimation { duration: 260; easing.type: Easing.InOutSine } }

                Item {
                    id: cpuChip
                    anchors.verticalCenter: parent.verticalCenter
                    width: 15
                    height: 15
                    opacity: 0.78 + 0.22 * face.lowOpacityContrast

                    Rectangle {
                        anchors.centerIn: parent
                        width: 9
                        height: 9
                        radius: 2
                        color: "transparent"
                        border.color: cpuReading.ink
                    }

                    Repeater {
                        model: 3
                        delegate: Item {
                            id: pins
                            required property int index
                            readonly property int offset: 5 + index * 2
                            anchors.fill: cpuChip

                            Rectangle { x: pins.offset; y: 1; width: 1; height: 2; color: cpuReading.ink }
                            Rectangle { x: pins.offset; y: 12; width: 1; height: 2; color: cpuReading.ink }
                            Rectangle { x: 1; y: pins.offset; width: 2; height: 1; color: cpuReading.ink }
                            Rectangle { x: 12; y: pins.offset; width: 2; height: 1; color: cpuReading.ink }
                        }
                    }
                }

                HomeLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    text: face.cpuTemperature + "°C"
                    Accessible.name: "CPU temperature " + text
                    color: cpuReading.ink
                    font.family: face.compactFontFamily
                    font.pixelSize: 12
                }
            }
        }

        QuickAppFolder {
            id: folder
            anchors.right: parent.right
            anchors.rightMargin: 27
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 22
            entries: face.quickApps
            launchHeight: parent.height
            homeRightInset: anchors.rightMargin
            homeTheme: face.homeTheme
            lowOpacityContrast: face.lowOpacityContrast
            enabled: face.folderEnabled && face.reveal > 0.95
            visible: entries.length > 0
        }
    }
}
