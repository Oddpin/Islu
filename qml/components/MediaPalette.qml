import QtQuick

Canvas {
    property var colors: []
    required property real cornerRadius
    visible: opacity > 0 && colors.length > 0

    onVisibleChanged: if (visible) requestPaint()
    onColorsChanged: if (visible) requestPaint()
    onWidthChanged: if (visible) requestPaint()
    onHeightChanged: if (visible) requestPaint()
    onCornerRadiusChanged: if (visible) requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        if (!colors.length)
            return
        const radius = Math.min(cornerRadius, width / 2, height / 2)
        ctx.save()
        ctx.beginPath()
        ctx.roundedRect(0, 0, width, height, radius, radius)
        ctx.clip()

        const reach = width * 0.50
        for (let i = 0; i < colors.length; i++) {
            const x = width * ((i % 3) + 0.5) / 3
            const y = height * (i < 3 ? 0.04 : 0.84)
            const tone = Qt.tint("#18191f", Qt.alpha(colors[i], 0.70))
            const light = ctx.createRadialGradient(x, y, 0, x, y, reach)
            light.addColorStop(0, tone)
            light.addColorStop(0.45, Qt.alpha(tone, 0.64))
            light.addColorStop(1, Qt.alpha(tone, 0))
            ctx.fillStyle = light
            ctx.fillRect(0, 0, width, height)
        }
        ctx.restore()
    }
}
