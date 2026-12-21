import QtQuick

Canvas {
    id: outline

    required property real elapsed
    required property real cornerRadius
    required property color accent
    required property bool singleSweep

    readonly property int gutter: 10

    antialiasing: true
    onElapsedChanged: requestPaint()
    onCornerRadiusChanged: requestPaint()
    onAccentChanged: requestPaint()
    onSingleSweepChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function sweep(start: real, end: real): real {
        const t = Math.max(0, Math.min(1, (elapsed - start) / (end - start)))
        return t * t * (3 - 2 * t)
    }

    function stroke(ctx: var, width: real, alpha: real): void {
        ctx.lineWidth = width
        ctx.strokeStyle = Qt.rgba(accent.r, accent.g, accent.b, alpha)
        ctx.stroke()
    }

    function pointAt(track: var, perimeter: real, distance: real): point {
        let d = ((distance % perimeter) + perimeter) % perimeter
        for (const part of track) {
            if (d <= part.length) {
                if (part.angle !== undefined) {
                    const angle = part.angle + d / part.radius
                    return Qt.point(part.x + part.radius * Math.cos(angle),
                                    part.y + part.radius * Math.sin(angle))
                }
                return Qt.point(part.x + part.dx * d, part.y + part.dy * d)
            }
            d -= part.length
        }
        return Qt.point(track[0].x, track[0].y)
    }

    function trail(ctx: var, track: var, perimeter: real, head: real,
                   direction: int, length: real, brightness: real): void {
        if (brightness <= 0 || length < 1)
            return

        const sections = 12
        let start = pointAt(track, perimeter, head - direction * length)
        for (let i = 1; i <= sections; i++) {
            const fraction = i / sections
            const end = pointAt(track, perimeter, head - direction * length * (1 - fraction))
            const alpha = brightness * fraction * fraction
            ctx.beginPath()
            ctx.moveTo(start.x, start.y)
            ctx.lineTo(end.x, end.y)
            stroke(ctx, 7, 0.055 * alpha)
            stroke(ctx, 3.5, 0.16 * alpha)
            stroke(ctx, 1.15, 0.9 * alpha)
            start = end
        }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        if (elapsed <= 0 || width <= 2 * gutter || height <= 2 * gutter)
            return

        const left = gutter + 0.65
        const top = left
        const right = width - left
        const bottom = height - top
        const r = Math.min(cornerRadius, (right - left) / 2, (bottom - top) / 2)
        const horizontal = right - left - 2 * r
        const vertical = bottom - top - 2 * r
        const arc = r * Math.PI / 2
        const perimeter = 2 * (horizontal + vertical) + 4 * arc

        const base = sweep(0, 175)
        const pulse = singleSweep ? 0 : sweep(490, 570) * (1 - sweep(570, 760))
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        ctx.beginPath()
        ctx.roundedRect(left, top, right - left, bottom - top, r, r)
        stroke(ctx, 10, base * 0.035 + pulse * 0.035)
        stroke(ctx, 5, base * 0.06 + pulse * 0.075)
        stroke(ctx, 2.5, base * 0.055 + pulse * 0.065)
        stroke(ctx, 0.95, base * (singleSweep ? 0.40 : 0.44) + pulse * 0.28)

        const visibility = singleSweep
            ? sweep(20, 175) * (1 - sweep(930, 1170))
            : sweep(15, 95) * (1 - sweep(480, 650))
        if (visibility <= 0)
            return

        const track = [
            { x: left + r, y: top, dx: 1, dy: 0, length: horizontal },
            { x: right - r, y: top + r, radius: r, angle: -Math.PI / 2, length: arc },
            { x: right, y: top + r, dx: 0, dy: 1, length: vertical },
            { x: right - r, y: bottom - r, radius: r, angle: 0, length: arc },
            { x: right - r, y: bottom, dx: -1, dy: 0, length: horizontal },
            { x: left + r, y: bottom - r, radius: r, angle: Math.PI / 2, length: arc },
            { x: left, y: bottom - r, dx: 0, dy: -1, length: vertical },
            { x: left + r, y: top + r, radius: r, angle: Math.PI, length: arc }
        ]
        const start = horizontal / 2 + perimeter / 2
        if (singleSweep) {
            const travel = perimeter * sweep(30, 1080)
            trail(ctx, track, perimeter, start + travel, 1, Math.min(travel, 80), 0.86 * visibility)
        } else {
            const travel = perimeter / 2 * sweep(0, 555)
            const length = Math.min(travel, 43)
            trail(ctx, track, perimeter, start + travel, 1, length, visibility)
            trail(ctx, track, perimeter, start - travel, -1, length, visibility)
        }
    }
}
