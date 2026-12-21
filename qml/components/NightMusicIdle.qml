import QtQuick
import QtQuick.Shapes

Rectangle {
    id: scene
    required property real panelOpacity
    readonly property bool skyActive: visible && enabled
    function between(low: real, high: real): real {
        return low + Math.random() * (high - low)
    }
    signal openRequested()
    color: Qt.rgba(0.073, 0.067, 0.065, panelOpacity)

    Canvas {
        anchors.fill: parent
        onPaint: {
            if (!width || !height) return
            const ctx = getContext("2d")
            ctx.reset()
            ctx.scale(width / 336, height / 180)
            const halo = ctx.createRadialGradient(257, 83, 5, 257, 83, 82)
            halo.addColorStop(0, "rgba(214,198,171,0.16)")
            halo.addColorStop(1, "rgba(214,198,171,0)")
            ctx.fillStyle = halo
            ctx.fillRect(160, 1, 174, 176)

            // Low, diffuse mist beneath the moon.
            ctx.save()
            ctx.translate(251, 153)
            ctx.scale(71, 16)
            const mist = ctx.createRadialGradient(0, 0, 0, 0, 0, 1)
            mist.addColorStop(0, "rgba(205,188,164,0.10)")
            mist.addColorStop(1, "rgba(205,188,164,0)")
            ctx.fillStyle = mist
            ctx.fillRect(-1, -1, 2, 2)
            ctx.restore()
        }
    }

    Repeater {
        // Scale positions from the 336 × 180 panel.
        model: [[169,17,3], [228,15,2], [248,8,2.5], [291,12,11],
                [303,28,3], [137,39,1.5], [191,57,10], [329,68,2.5],
                [147,90,1.5], [319,109,2], [177,118,2], [282,136,1.5],
                [202,147,2], [311,146,6], [302,157,2.5], [266,165,1.5]]
        delegate: Shape {
            id: star
            preferredRendererType: Shape.CurveRenderer
            required property var modelData
            width: modelData[2]
            height: width
            x: scene.width * modelData[0] / 336 - width / 2
            y: scene.height * modelData[1] / 180 - height / 2
            readonly property bool sparkle: width >= 6
            property real glint: 0
            opacity: sparkle ? 0.38 + 0.57 * glint : 0.30 + 0.48 * glint
            scale: sparkle ? 0.90 + 0.17 * glint : 1
            Timer {
                interval: scene.between(3000, 16500)
                running: scene.skyActive && !twinkle.running
                onTriggered: {
                    interval = scene.between(3000, 16500)
                    brighten.duration = scene.between(1600, 3800)
                    brighten.to = scene.between(0.45, 1)
                    soften.duration = scene.between(2100, 4900)
                    twinkle.start()
                }
            }
            SequentialAnimation {
                id: twinkle
                NumberAnimation { id: brighten; target: star; property: "glint"; easing.type: Easing.InOutSine }
                NumberAnimation { id: soften; target: star; property: "glint"; to: 0; easing.type: Easing.InOutSine }
            }
            ShapePath {
                strokeWidth: -1
                fillColor: "#dfd8cc"
                startX: star.width / 2; startY: 0
                PathQuad { x: star.width; y: star.height / 2; controlX: star.width * 0.58; controlY: star.height * 0.42 }
                PathQuad { x: star.width / 2; y: star.height; controlX: star.width * 0.58; controlY: star.height * 0.58 }
                PathQuad { x: 0; y: star.height / 2; controlX: star.width * 0.42; controlY: star.height * 0.58 }
                PathQuad { x: star.width / 2; y: 0; controlX: star.width * 0.42; controlY: star.height * 0.42 }
            }
        }
    }

    Item {
        id: meteor
        property real travel: 0
        property real startX
        property real startY
        property real deltaX
        property real deltaY
        width: 28
        height: 1.4
        x: startX + deltaX * travel - width
        y: startY + deltaY * travel
        transformOrigin: Item.Right
        rotation: Math.atan2(deltaY, deltaX) * 180 / Math.PI
        opacity: 0.78 * Math.sin(Math.PI * travel)
        visible: scene.skyActive && travel > 0 && travel < 1

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#00ded9cd" }
                GradientStop { position: 1; color: "#eee8db" }
            }
        }

        Timer {
            interval: scene.between(45000, 120000)
            running: scene.skyActive && !flight.running
            onTriggered: {
                interval = scene.between(45000, 120000)
                meteor.startX = scene.width * scene.between(0.23, 0.78)
                meteor.startY = scene.height * scene.between(0.10, 0.40)
                const direction = meteor.startX < scene.width / 2 ? 1 : -1
                meteor.deltaX = direction * scene.between(55, 96)
                meteor.deltaY = scene.between(16, 42)
                flight.duration = scene.between(580, 950)
                flight.start()
            }
        }
        NumberAnimation {
            id: flight
            target: meteor
            property: "travel"
            from: 0
            to: 1
        }
    }

    Shape {
        id: moon
        x: scene.width * 0.76 - width / 2
        y: scene.height * 0.5 - height / 2
        width: 100
        height: 100
        preferredRendererType: Shape.CurveRenderer
        SequentialAnimation on scale {
            running: scene.visible && scene.enabled
            loops: Animation.Infinite
            NumberAnimation { from: 1; to: 1.012; duration: 3500; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.012; to: 1; duration: 3500; easing.type: Easing.InOutSine }
        }
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 15; y1: 4; x2: 70; y2: 95
                GradientStop { position: 0; color: "#e4ddcf" }
                GradientStop { position: 1; color: "#c8bfaf" }
            }
            PathSvg { path: "M49 1 A49 49 0 1 0 96 72 A45 45 0 0 1 49 1 Z" }
        }
        Repeater {
            model: [[12,46,4.6], [18,66,7.6], [30,86,5.6]]
            Rectangle {
                required property var modelData
                x: modelData[0] - width / 2
                y: modelData[1] - height / 2
                width: modelData[2]
                height: width
                radius: width / 2
                color: "#23746854"
                antialiasing: true
            }
        }
    }

    MusicIdleControls {
        anchors.fill: parent
        onOpenRequested: scene.openRequested()
    }
}
