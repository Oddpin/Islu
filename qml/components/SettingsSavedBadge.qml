pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property bool active: false
    property string fontFamily: ""

    property real t: 0
    property real fade: 0

    readonly property color accent: "#7CF0B4"
    property string label: "Saved"

    implicitWidth: contentRow.implicitWidth + 32
    implicitHeight: 36
    width: implicitWidth
    height: implicitHeight

    function clamp01(v) { return Math.max(0, Math.min(1, v)) }
    function seg(a, b) { return clamp01((t - a) / (b - a)) }
    function easeOutCubic(x) { return 1 - Math.pow(1 - x, 3) }
    function easeInOutCubic(x) { return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2 }

    onActiveChanged: {
        if (active) {
            anim.stop()
            t = 0
            fade = 1
            anim.start()
        } else {
            anim.stop()
            fade = 0
        }
    }

    Component.onCompleted: {
        if (active) {
            fade = 1
            anim.start()
        }
    }

    Behavior on fade { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    NumberAnimation {
        id: anim
        target: root
        property: "t"
        from: 0
        to: 1
        duration: 1000
        easing.type: Easing.Linear
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 9
        opacity: root.fade

        Item {
            id: icon
            width: 18
            height: 18
            anchors.verticalCenter: parent.verticalCenter
            scale: 1 + 0.12 * Math.sin(Math.PI * root.seg(0.5, 0.78))
            transformOrigin: Item.Center

            property real ringP: root.easeInOutCubic(root.seg(0.04, 0.46))
            property real checkP: root.easeOutCubic(root.seg(0.34, 0.62))

            onRingPChanged: canvas.requestPaint()
            onCheckPChanged: canvas.requestPaint()

            Canvas {
                id: canvas
                anchors.fill: parent
                antialiasing: true

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const w = width, h = height
                    const cx = w / 2, cy = h / 2
                    const r = w / 2 - 1.4

                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    ctx.strokeStyle = root.accent

                    if (icon.ringP > 0.001) {
                        ctx.lineWidth = 1.6
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, -Math.PI / 2,
                                -Math.PI / 2 + Math.PI * 2 * icon.ringP, false)
                        ctx.stroke()
                    }

                    if (icon.checkP > 0.001) {
                        const ax = w * 0.29, ay = h * 0.52
                        const bx = w * 0.45, by = h * 0.68
                        const dx = w * 0.72, dy = h * 0.36
                        const l1 = Math.hypot(bx - ax, by - ay)
                        const l2 = Math.hypot(dx - bx, dy - by)
                        const d = icon.checkP * (l1 + l2)

                        ctx.lineWidth = 1.9
                        ctx.beginPath()
                        ctx.moveTo(ax, ay)
                        if (d <= l1) {
                            const k = d / l1
                            ctx.lineTo(ax + (bx - ax) * k, ay + (by - ay) * k)
                        } else {
                            const m = (d - l1) / l2
                            ctx.lineTo(bx, by)
                            ctx.lineTo(bx + (dx - bx) * m, by + (dy - by) * m)
                        }
                        ctx.stroke()
                    }
                }
            }
        }

        Row {
            id: letters
            spacing: 0.4
            anchors.verticalCenter: parent.verticalCenter
            readonly property real stagger: Math.min(0.05, 0.30 / Math.max(1, root.label.length - 1))

            Repeater {
                model: root.label.length

                Text {
                    required property int index

                    property real p: root.easeOutCubic(root.seg(0.36 + index * letters.stagger,
                                                               0.64 + index * letters.stagger))

                    text: root.label.charAt(index)
                    color: "#F4F4F4"
                    font.family: root.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                    opacity: p
                    y: (1 - p) * 7
                    scale: 0.92 + 0.08 * p
                    transformOrigin: Item.Bottom
                }
            }
        }
    }
}
