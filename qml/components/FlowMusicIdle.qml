import QtQuick

Rectangle {
    id: scene
    required property real panelOpacity
    property real contentOffset: 0
    onContentOffsetChanged: if (waves.visible) waves.requestPaint()
    signal openRequested()
    color: Qt.rgba(0.075, 0.070, 0.067, panelOpacity)

    Canvas {
        id: waves
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * 0.69
        height: parent.height * 0.42
        antialiasing: true
        property real phase: 0
        readonly property var strands: [
            { amplitude: 0.25, cycles: 1.48, speed: -2, offset: 0.4, ink: "#797570", weight: 1.1 },
            { amplitude: 0.43, cycles: 1.22, speed: 1, offset: 0.0, ink: "#57785e", weight: 1.4 },
            { amplitude: 0.18, cycles: 2.10, speed: -1, offset: 1.1, ink: "#938e88", weight: 1.0 },
            { amplitude: 0.34, cycles: 1.55, speed: 2, offset: 0.1, ink: "#9fd6ac", weight: 1.9 }
        ]

        NumberAnimation on phase {
            from: 0; to: 2 * Math.PI
            duration: 26000
            loops: Animation.Infinite
            running: scene.visible && scene.enabled
        }
        onVisibleChanged: if (visible) requestPaint()
        onPhaseChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            if (width < 1 || height < 1) return
            const ctx = getContext("2d")
            ctx.reset()
            const tau = Math.PI * 2
            for (const strand of strands) {
                const fade = ctx.createLinearGradient(0, 0, width, 0)
                fade.addColorStop(0, "transparent")
                fade.addColorStop(0.42, strand.ink)
                fade.addColorStop(1, strand.ink)
                ctx.strokeStyle = fade
                ctx.lineWidth = strand.weight
                ctx.globalAlpha = strand.weight > 1.5 ? 0.9 : 0.65
                ctx.beginPath()
                for (let x = 0; x < width + 3; x += 3) {
                    const u = (x - scene.contentOffset * 1.5) / width
                    const angle = tau * u * strand.cycles + phase * strand.speed + strand.offset
                    const envelope = 0.92 + 0.08 * Math.cos(phase + strand.offset)
                    const y = height * (0.5 - strand.amplitude * envelope * Math.sin(angle))
                    if (x === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                if (strand.weight > 1.5) {
                    ctx.save()
                    ctx.lineWidth = 5
                    ctx.globalAlpha = 0.08
                    ctx.stroke()
                    ctx.restore()
                }
                ctx.stroke()
            }
        }
    }

    MusicIdleControls {
        transform: Translate { x: scene.contentOffset }
        anchors.fill: parent
        onOpenRequested: scene.openRequested()
    }
}
