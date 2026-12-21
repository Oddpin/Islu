pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell.Io
import "../components" as Ui
import "../services" as Services

Item {
    id: page

    required property var player
    required property string fontFamily
    property var volumeService: null
    readonly property var appVolume: volumeService ?? fallbackVolume
    property real backgroundOpacity: 1
    property real backdropOffset: 0
    property var rememberedTrack: null
    property bool advertisement: false
    property string emptyTitle: "Now Playing"
    property string playbackHint: ""
    property bool canReplay: false
    property bool keepPausedControls: false
    property bool playbackStalled: false
    property bool retryingPlayback: false
    signal replayRequested()
    signal recoverPlaybackRequested()
    property bool shortcutHovered: false
    property real shortcutTextInset: 0
    readonly property point recordCenter: Qt.point(platter.x + platter.width * platter.scale / 2,
        platter.y + platter.height * platter.scale / 2)
    readonly property var browserTrack: appVolume.browserTarget
    readonly property bool playing: !playbackStalled && !retryingPlayback
        && (browserTrack?.playing ?? page.player?.isPlaying ?? false)
    readonly property bool hasLiveMetadata: !!page.player?.trackTitle?.trim()
    readonly property bool nativeMatchesBrowserTrack: {
        if (!browserTrack)
            return false
        const nativeTitle = cleanBrowserTitle(player?.trackTitle)
        const matches = appVolume.browserItems.filter(item => cleanBrowserTitle(item.title) === nativeTitle)
        return nativeTitle !== "" && matches.length === 1 && matches[0].token === browserTrack.token
    }
    readonly property bool useNativeTransport: !browserTrack || nativeMatchesBrowserTrack
    readonly property string wantTitle: browserTrack ? cleanBrowserTitle(browserTrack.title) || "Video"
        : hasLiveMetadata ? page.player.trackTitle : advertisement ? "Advertisement" : rememberedTrack?.title || emptyTitle
    readonly property string wantArtist: browserTrack
        ? browserTrack.artist || (nativeMatchesBrowserTrack ? player?.trackArtist || "" : "")
        : hasLiveMetadata ? page.player.trackArtist || "" : advertisement ? "" : rememberedTrack?.artist || ""
    readonly property string trackKey: JSON.stringify([page.player?.dbusName,
        browserTrack?.token ?? page.player?.uniqueId ?? rememberedTrack?.uri, wantTitle])

    readonly property string artUrl: {
        const raw = browserTrack ? browserTrack.art || (nativeMatchesBrowserTrack ? String(player?.trackArtUrl || "") : "")
            : hasLiveMetadata || advertisement ? String(page.player?.trackArtUrl || "") : rememberedTrack?.art || ""
        return raw.startsWith("/") ? "file://" + raw : raw
    }
    // Bust the cache when a player reuses the cover path.
    readonly property string artSource: artUrl.startsWith("file:")
        ? artUrl + (artUrl.includes("#") ? "&" : "#") + encodeURIComponent(trackKey) : artUrl

    property string shownTitle: ""
    property string shownArtist: ""

    property real mix: playing ? 1 : 0

    property color artworkTint: "#292a30"
    property color accent: "#b9bccb"

    property real bloom: 0

    readonly property bool onTab: page.visible && page.opacity > 0.5
    property real cornerRadius: 28
    readonly property color ink: blend("#b9bccb", accent, bloom)

    property bool controlsOn: false
    readonly property bool showControls: controlsOn || canReplay || keepPausedControls || playbackStalled || retryingPlayback
    property real controlsTransition: showControls ? 1 : 0
    readonly property real layoutEnd: 0.72
    readonly property real lay: easeStep(controlsTransition / layoutEnd)
    readonly property real reveal: easeStep((controlsTransition - layoutEnd) / (1 - layoutEnd))
    readonly property bool holding: prevButton.down || playButton.down || nextButton.down
        || volumeSlider.pressed || shortcutHovered

    property bool pointerKnown: false
    property real lastX: 0
    property real lastY: 0

    Behavior on mix { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on controlsTransition {
        NumberAnimation { duration: 480 }
    }
    Behavior on artworkTint { ColorAnimation { duration: 1400; easing.type: Easing.InOutSine } }
    Behavior on accent { ColorAnimation { duration: 1400; easing.type: Easing.InOutSine } }

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    function cleanBrowserTitle(title: var): string {
        return String(title ?? "").replace(/^\(\d+\)\s*/, "").replace(/\s+-\s+YouTube$/i, "").trim()
    }

    function easeStep(value: real): real {
        const t = clamp(value, 0, 1)
        return t * t * (3 - 2 * t)
    }

    function mix2(a, b) { return a + (b - a) * lay }

    function blend(a, b, t) {
        var x = Qt.color(a)
        var y = Qt.color(b)
        return Qt.rgba(x.r + (y.r - x.r) * t, x.g + (y.g - x.g) * t, x.b + (y.b - x.b) * t, 1)
    }

    function applyPalette(color: color): void {
        const saturation = clamp(color.hslSaturation, 0, 1)
        artworkTint = Qt.hsla(color.hslHue, 0.22 + 0.24 * saturation, 0.30, 1)
        accent = Qt.hsla(color.hslHue, 0.10 + 0.15 * saturation, 0.79, 1)
    }

    function neutralPalette(): void {
        artworkTint = "#292a30"
        accent = "#b9bccb"
    }

    function poke() {
        if (!onTab)
            return
        controlsOn = true
        idleTimer.restart()
    }

    function pointerMoved(x, y) {
        if (!pointerKnown) {
            pointerKnown = true
            lastX = x
            lastY = y
            return
        }
        var dx = x - lastX
        var dy = y - lastY
        if (dx * dx + dy * dy < (controlsOn ? 1 : 16))
            return
        lastX = x
        lastY = y
        poke()
    }

    onHoldingChanged: {
        if (holding)
            idleTimer.stop()
        else if (controlsOn)
            idleTimer.restart()
    }

    onPlayingChanged: progress.refresh()
    onTrackKeyChanged: {
        progress.sampledPosition = NaN
        progress.refresh()
    }

    onOnTabChanged: {
        pointerKnown = false
        if (onTab) {
            fadeOut.stop()
            grow.restart()
            progress.refresh()
        } else {
            updateTrackDetails()
            idleTimer.stop()
            controlsOn = false
            grow.stop()
            fadeOut.restart()
        }
    }

    NumberAnimation {
        id: grow

        target: page
        property: "bloom"
        to: 1
        duration: 950
        easing.type: Easing.InOutSine
    }

    NumberAnimation {
        id: fadeOut

        target: page
        property: "bloom"
        to: 0
        duration: 500
        easing.type: Easing.OutCubic
    }

    Component.onCompleted: {
        shownTitle = wantTitle
        shownArtist = wantArtist
        sampler.refresh()
        if (onTab)
            grow.restart()
    }

    function updateTrackDetails(): void {
        if (!onTab) {
            swap.stop()
            shownTitle = wantTitle
            shownArtist = wantArtist
            info.opacity = 1
            info.shift = 0
        } else if (shownTitle !== wantTitle || shownArtist !== wantArtist) {
            swap.restart()
        }
    }

    onWantTitleChanged: {
        Qt.callLater(updateTrackDetails)
        progress.refresh()
    }
    onWantArtistChanged: Qt.callLater(updateTrackDetails)

    Services.MediaVolume {
        id: fallbackVolume

        player: page.volumeService ? null : page.player
    }

    // Keep clicks and wheel events free.
    HoverHandler {
        enabled: page.onTab
        onPointChanged: page.pointerMoved(point.position.x, point.position.y)
        onHoveredChanged: if (!hovered) page.pointerKnown = false
    }

    TapHandler {
        enabled: page.onTab
        onTapped: page.poke()
    }

    Timer {
        id: idleTimer

        interval: 1200
        onTriggered: {
            if (!page.holding)
                page.controlsOn = false
        }
    }

    SequentialAnimation {
        id: swap

        ParallelAnimation {
            NumberAnimation { target: info; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InQuad }
            NumberAnimation { target: info; property: "shift"; to: -3; duration: 90; easing.type: Easing.InQuad }
        }
        ScriptAction {
            script: {
                page.shownTitle = page.wantTitle
                page.shownArtist = page.wantArtist
                info.shift = 3
            }
        }
        ParallelAnimation {
            NumberAnimation { target: info; property: "opacity"; to: 1; duration: 210; easing.type: Easing.OutCubic }
            NumberAnimation { target: info; property: "shift"; to: 0; duration: 210; easing.type: Easing.OutCubic }
        }
    }

    Canvas {
        id: sampler

        property string src: page.artSource
        property string prev: ""

        x: 0
        y: 0
        width: 24
        height: 24
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate

        function refresh() {
            if (!available || src === prev)
                return
            if (prev !== "")
                unloadImage(prev)
            prev = src
            if (src === "") {
                backdrop.replaceColors([])
                page.neutralPalette()
                return
            }
            loadImage(src)
            if (isImageLoaded(src))
                requestPaint()
        }

        onSrcChanged: refresh()
        onAvailableChanged: if (available) refresh()
        onImageLoaded: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (src === "" || !isImageLoaded(src))
                return

            ctx.drawImage(src, 0, 0, width, height)
            var data = ctx.getImageData(0, 0, width, height).data
            ctx.clearRect(0, 0, width, height)

            // Sample six regions to preserve color placement.
            const regions = Array.from({length: 6}, () => [0, 0, 0, 0])
            for (let y = 0; y < height; y++) {
                for (let x = 0; x < width; x++) {
                    const index = 4 * (y * width + x)
                    const alpha = data[index + 3] / 255
                    const region = regions[Math.floor(y * 2 / height) * 3 + Math.floor(x * 3 / width)]
                    region[0] += data[index] * alpha
                    region[1] += data[index + 1] * alpha
                    region[2] += data[index + 2] * alpha
                    region[3] += alpha
                }
            }
            backdrop.replaceColors(regions.map(([r, g, b, weight]) => weight
                ? Qt.rgba(r / (255 * weight), g / (255 * weight), b / (255 * weight), 1)
                : Qt.color("#18191f")))

            var BINS = 12
            var wSum = [], rSum = [], gSum = [], bSum = []
            for (var k = 0; k < BINS; k++) {
                wSum.push(0); rSum.push(0); gSum.push(0); bSum.push(0)
            }

            for (var i = 0; i < data.length; i += 4) {
                var r = data[i] / 255
                var g = data[i + 1] / 255
                var b = data[i + 2] / 255
                if (data[i + 3] < 200)
                    continue

                var mx = Math.max(r, g, b)
                var mn = Math.min(r, g, b)
                var l = (mx + mn) / 2
                var d = mx - mn
                if (l < 0.12 || l > 0.93 || d < 0.08)
                    continue

                var s = d / (1 - Math.abs(2 * l - 1))
                var h
                if (mx === r)
                    h = ((g - b) / d + 6) % 6
                else if (mx === g)
                    h = (b - r) / d + 2
                else
                    h = (r - g) / d + 4
                h /= 6

                var bin = Math.min(BINS - 1, Math.floor(h * BINS))
                var w = s * s * (1 - Math.abs(l - 0.5))
                wSum[bin] += w
                rSum[bin] += r * w
                gSum[bin] += g * w
                bSum[bin] += b * w
            }

            var total = 0
            var best = 0
            for (var j = 0; j < BINS; j++) {
                total += wSum[j]
                if (wSum[j] > wSum[best])
                    best = j
            }

            if (total < 3) {
                page.neutralPalette()
                return
            }

            page.applyPalette(Qt.rgba(
                rSum[best] / wSum[best], gSum[best] / wSum[best], bSum[best] / wSum[best], 1))
        }
    }

    Item {
        // Keep the backdrop fixed while the record slides.
        x: page.backdropOffset
        width: page.width
        height: page.height
        visible: opacity > 0.002
        opacity: page.bloom * page.backgroundOpacity

        Rectangle {
            anchors.fill: parent
            radius: page.cornerRadius
            color: "#18191f"
        }

        Item {
            id: backdrop

            anchors.fill: parent
            property var previousColors: []
            property var targetColors: []
            property real paletteProgress: 1

            function replaceColors(colors: var): void {
                if (colors.length === targetColors.length
                        && colors.every((color, index) => String(color) === String(targetColors[index])))
                    return
                const current = paletteProgress >= 1 ? targetColors : Array.from({length: 6}, (_, index) =>
                    page.blend(previousColors[index] ?? "#18191f", targetColors[index] ?? "#18191f", paletteProgress))
                paletteFade.stop()
                previousColors = current
                targetColors = colors
                if (!page.onTab) {
                    paletteProgress = 1
                    return
                }
                paletteProgress = 0
                paletteFade.start()
            }

            NumberAnimation {
                id: paletteFade
                target: backdrop
                property: "paletteProgress"
                to: 1
                duration: 460
                easing.type: Easing.InOutSine
            }

            Ui.MediaPalette {
                anchors.fill: parent
                cornerRadius: page.cornerRadius
                colors: backdrop.previousColors
                opacity: 1 - backdrop.paletteProgress
            }

            Ui.MediaPalette {
                anchors.fill: parent
                cornerRadius: page.cornerRadius
                colors: backdrop.targetColors
                opacity: backdrop.paletteProgress
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: page.cornerRadius

            gradient: Gradient {
                GradientStop { position: 0; color: "#40090a0f" }
                GradientStop { position: 0.48; color: "#76090a0f" }
                GradientStop { position: 1; color: "#e0090a0f" }
            }
        }
    }

    component Glyph: Shape {
        id: glyph

        property string d: ""
        property color fill: "#e9eaf0"

        width: 18
        height: 18
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            strokeWidth: 1.6
            strokeColor: glyph.fill
            fillColor: glyph.fill
            joinStyle: ShapePath.RoundJoin

            PathSvg { path: glyph.d }
        }
    }

    component TransportButton: Controls.Button {
        id: button

        // enabled also tracks whether the dock is open.
        property bool usable: true
        property bool primary: false
        property color colIdle: Qt.rgba(1, 1, 1, 0)
        property color colHover: Qt.rgba(1, 1, 1, 0.09)
        property color colDown: Qt.rgba(1, 1, 1, 0.15)

        padding: 0
        hoverEnabled: true
        opacity: usable ? 1 : 0.35
        scale: down ? (primary ? 0.92 : 0.96) : 1
        Accessible.name: text

        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }

        background: Item {
            Rectangle {
                anchors.centerIn: parent
                width: button.primary ? parent.width : Math.min(parent.width, 72)
                height: button.primary ? parent.height : 34
                radius: height / 2
                color: button.down ? button.colDown : button.hovered ? button.colHover : button.colIdle

                Behavior on color { ColorAnimation { duration: 140 } }
            }
        }
    }

    component ArmParts: Item {
        id: parts

        property bool shadow: false
        property color shadowColor: "#46000000"
        readonly property string tube: "M0 -8 V18 C0 25 -0.1 29 -2.6 35"

        Shape {
            ShapePath {
                strokeWidth: 2.65
                strokeColor: parts.shadow ? parts.shadowColor : "#514e58"
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathSvg { path: parts.tube }
            }
            ShapePath {
                strokeWidth: 1.05
                strokeColor: parts.shadow ? "transparent" : "#d9d6df"
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathSvg { path: parts.tube }
            }
        }

        Rectangle {
            x: -2.55
            y: -11
            width: 5.1
            height: 6
            radius: 1.65
            antialiasing: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: parts.shadow ? parts.shadowColor : "#35333b" }
                GradientStop { position: 0.44; color: parts.shadow ? parts.shadowColor : "#a09ba9" }
                GradientStop { position: 1; color: parts.shadow ? parts.shadowColor : "#4a4652" }
            }
        }

        Item {
            x: -2.45
            y: 34
            rotation: 17

            Rectangle {
                x: -1.65
                width: 3.3
                height: 5.5
                radius: 0.9
                antialiasing: true
                color: parts.shadow ? parts.shadowColor : "#2a2831"
                border.width: parts.shadow ? 0 : 0.55
                border.color: "#918b9a"
            }

            Rectangle {
                x: -0.45
                y: 5.1
                width: 0.9
                height: 2
                radius: 0.45
                antialiasing: true
                color: parts.shadow ? parts.shadowColor : "#e5dbe8"
            }
        }
    }

    Item {
        id: platter

        readonly property real centeredSize: 86
        readonly property real size: 74
        readonly property real xA: (page.width - centeredSize) / 2
        readonly property real xB: 24
        readonly property real yA: (page.height - (centeredSize + info.discGap + info.blockA)) / 2
        readonly property real yB: 17

        x: page.mix2(xA, xB)
        y: page.mix2(yA, yB)
        width: size
        height: size
        scale: page.mix2(centeredSize / size, 1)
        transformOrigin: Item.TopLeft

        property real angle: 0
        property real speed: page.onTab && page.playing ? 1 : 0

        Behavior on speed {
            NumberAnimation {
                duration: page.playing ? 750 : 980
                easing.type: Easing.InOutSine
            }
        }

        FrameAnimation {
            running: page.onTab && platter.speed > 0.001
            onTriggered: platter.angle = (platter.angle + 68 * platter.speed * Math.min(frameTime, 0.05)) % 360
        }

        Shape {
            x: platter.size / 2 - 50
            y: platter.size / 2 + 3 - 50
            width: 100
            height: 100

            ShapePath {
                strokeWidth: -1
                startX: 0
                startY: 0

                fillGradient: RadialGradient {
                    centerX: 50
                    centerY: 50
                    centerRadius: 50
                    focalX: 50
                    focalY: 50

                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.42) }
                    GradientStop { position: 0.74; color: Qt.rgba(0, 0, 0, 0.24) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0) }
                }

                PathLine { x: 100; y: 0 }
                PathLine { x: 100; y: 100 }
                PathLine { x: 0; y: 100 }
                PathLine { x: 0; y: 0 }
            }
        }

        // Rotate the cached artwork layer.
        Item {
            id: disc

            anchors.fill: parent
            rotation: platter.angle

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                antialiasing: true
                gradient: Gradient {
                    GradientStop { position: 0.0; color: page.blend("#1d1e26", page.artworkTint, 0.32 * page.bloom) }
                    GradientStop { position: 1.0; color: page.blend("#101116", page.artworkTint, 0.16 * page.bloom) }
                }
            }

            Shape {
                id: note

                anchors.centerIn: parent
                width: 24
                height: 24
                scale: 1.35
                opacity: artwork.hasArtwork ? 0 : 0.8
                visible: opacity > 0.01
                layer.enabled: true
                layer.samples: 4

                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                ShapePath {
                    strokeWidth: 1.8
                    strokeColor: page.ink
                    fillColor: "transparent"
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.RoundCap

                    PathSvg { path: "M10 17.5 V6.2 L19 4.2 V15.5" }
                }

                ShapePath {
                    strokeWidth: -1
                    fillColor: page.ink

                    PathSvg {
                        path: "M4 17.5 A3 2.6 0 1 0 10 17.5 A3 2.6 0 1 0 4 17.5 Z M13 15.5 A3 2.6 0 1 0 19 15.5 A3 2.6 0 1 0 13 15.5 Z"
                    }
                }
            }

            Rectangle {
                id: artworkMask

                anchors.fill: parent
                radius: width / 2
                antialiasing: true
                visible: false
                layer.enabled: true
                layer.smooth: true
            }

            Image {
                id: artwork

                property bool hasArtwork: false
                anchors.fill: parent
                source: page.artSource
                asynchronous: true
                retainWhileLoading: !page.advertisement
                sourceSize: Qt.size(160, 160)
                fillMode: Image.PreserveAspectCrop
                clip: true
                smooth: true
                opacity: hasArtwork ? 1 : 0
                layer.enabled: hasArtwork || opacity > 0
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: artworkMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }

                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                onStatusChanged: {
                    if (status === Image.Ready) {
                        hasArtwork = true
                    } else if (status === Image.Null || status === Image.Error || (status === Image.Loading && page.advertisement)) {
                        hasArtwork = false
                        backdrop.replaceColors([])
                        page.neutralPalette()
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            antialiasing: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.12) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.12) }
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 5
            height: width
            radius: width / 2
            color: "#14151a"
            border.width: 0.5
            border.color: Qt.rgba(1, 1, 1, 0.35)
        }

        Item {
            id: pivot

            x: platter.size + 11
            y: 16
            width: 0
            height: 0

            Rectangle {
                x: -5.5
                y: -5.5
                width: 11
                height: width
                radius: width / 2
                antialiasing: true
                border.width: 0.7
                border.color: "#77717f"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#44414c" }
                    GradientStop { position: 1; color: "#24222a" }
                }
            }

            Item {
                id: tonearm

                readonly property real restAngle: -10
                readonly property real playAngle: 34

                property real swing: page.playing ? 1 : 0
                property real lift: page.playing ? 0 : 1

                width: 0
                height: 0
                rotation: restAngle + (playAngle - restAngle) * swing
                scale: 1 + 0.045 * lift

                // Lift before swinging out. Lower after swinging in.
                Behavior on swing {
                    SequentialAnimation {
                        PauseAnimation { duration: page.playing ? 0 : 160 }
                        NumberAnimation { duration: 900; easing.type: Easing.InOutCubic }
                    }
                }

                Behavior on lift {
                    SequentialAnimation {
                        PauseAnimation { duration: page.playing ? 640 : 0 }
                        NumberAnimation { duration: page.playing ? 280 : 200; easing.type: Easing.OutCubic }
                    }
                }

                ArmParts {
                    x: 1.2 + 3.0 * tonearm.lift
                    y: 1.6 + 3.6 * tonearm.lift
                    shadow: true
                    shadowColor: Qt.rgba(0, 0, 0, 0.26 - 0.1 * tonearm.lift)
                }

                ArmParts {}
            }

            Rectangle {
                x: -2.2
                y: -2.2
                width: 4.4
                height: width
                radius: width / 2
                antialiasing: true
                gradient: Gradient {
                    GradientStop { position: 0; color: "#d4cfd9" }
                    GradientStop { position: 1; color: "#77717e" }
                }
            }
        }
    }

    Item {
        id: info

        property real shift: 0

        readonly property real discGap: 9
        readonly property real artistGap: 2
        readonly property real progressGap: 6
        readonly property real leftB: platter.xB + platter.size + 32
        readonly property real maxW: page.mix2(page.width - 48,
            Math.max(0, page.width - leftB - Math.max(24, page.shortcutTextInset)))

        readonly property real hTitle: titleText.implicitHeight
        readonly property real hArtist: artistText.text.length > 0 ? artistText.implicitHeight + artistGap : 0
        readonly property real hBar: progress.available ? progress.height + progressGap : 0
        readonly property real detailsHeight: hTitle + hArtist
        readonly property real blockA: detailsHeight + hBar

        readonly property real topA: platter.yA + platter.centeredSize + discGap
        readonly property real topB: platter.yB + platter.size / 2 - detailsHeight / 2

        x: 0
        y: 0
        width: page.width
        height: page.height

        Ui.IslandLabel {
            id: titleText

            panelOpacity: page.backgroundOpacity
            width: Math.min(implicitWidth, info.maxW)
            x: page.mix2((page.width - width) / 2, info.leftB)
            y: page.mix2(info.topA, info.topB) + info.shift
            elide: Text.ElideRight
            maximumLineCount: 1
            text: page.shownTitle
            color: "#f4f4f8"
            font.family: page.fontFamily
            font.pixelSize: 16
            font.variableAxes: ({ "wght": 720 })
        }

        Ui.IslandLabel {
            id: artistText

            panelOpacity: page.backgroundOpacity
            width: Math.min(implicitWidth, info.maxW)
            x: page.mix2((page.width - width) / 2, info.leftB)
            y: page.mix2(info.topA, info.topB) + info.hTitle + info.artistGap + info.shift
            visible: text.length > 0
            elide: Text.ElideRight
            maximumLineCount: 1
            text: page.playbackHint || page.shownArtist
            color: page.blend("#b4b5c1", page.accent, 0.3 * page.bloom)
            font.family: page.fontFamily
            font.pixelSize: 11
            font.variableAxes: ({ "wght": 500 })
        }

        Item {
            id: progress

            readonly property real length: page.player?.length ?? 0
            property real sampledPosition: NaN
            readonly property real position: Number.isFinite(sampledPosition)
                ? sampledPosition : page.player?.position ?? 0
            readonly property bool available: page.useNativeTransport && (page.player?.lengthSupported ?? false)
                && (page.player?.positionSupported ?? false)
                && Number.isFinite(length) && length > 1 && Number.isFinite(position)
            readonly property real fraction: available ? page.clamp(position / length, 0, 1) : 0

            function refresh(): void {
                if (!visible || !page.onTab)
                    return
                page.player?.positionChanged()
                if (positionQuery.running || !page.player?.dbusName)
                    return

                positionQuery.requestedTrack = page.trackKey
                positionQuery.command = ["busctl", "--user", "--timeout=1s", "get-property",
                    page.player.dbusName, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Position"]
                positionQuery.running = true
            }

            // Read the actual position when a player misses a seek signal.
            Process {
                id: positionQuery
                property string requestedTrack: ""
                stdout: StdioCollector { id: positionResult }
                onExited: code => {
                    if (requestedTrack !== page.trackKey) {
                        Qt.callLater(progress.refresh)
                        return
                    }
                    const match = positionResult.text.trim().match(/^x\s+(-?\d+)$/)
                    if (code === 0 && match)
                        progress.sampledPosition = Math.max(0, Number(match[1]) / 1000000)
                }
            }

            width: Math.min(page.mix2(164, 74), info.maxW)
            height: 4
            x: page.mix2((page.width - width) / 2, info.leftB)
            y: page.mix2(info.topA, info.topB)
                + info.hTitle + info.hArtist + info.progressGap + info.shift
            opacity: 1 - page.lay
            visible: available && opacity > 0
            onVisibleChanged: refresh()

            Timer {
                interval: Math.round(page.clamp(progress.length * 1000 / 180, 600, 1500))
                repeat: true
                running: progress.visible && page.onTab
                onTriggered: progress.refresh()
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1.5
                radius: 1
                color: Qt.rgba(1, 1, 1, 0.12)

                Rectangle {
                    width: parent.width * progress.fraction
                    height: parent.height
                    radius: 1
                    color: Qt.rgba(page.ink.r, page.ink.g, page.ink.b, 0.56)

                    Behavior on width { NumberAnimation { duration: 375; easing.type: Easing.OutCubic } }
                }
            }
        }
    }

    Item {
        id: controls

        anchors.fill: parent
        opacity: page.reveal
        visible: page.reveal > 0.004
        enabled: page.showControls && page.reveal >= 0.6

        Rectangle {
            id: dock

            x: 24
            y: 111
            width: page.width - 48
            height: 34
            radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.055)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.075)

            TransportButton {
                id: prevButton

                x: 0
                width: (dock.width - playButton.width) / 2
                height: dock.height
                text: "Previous track"
                usable: page.useNativeTransport && (page.player?.canGoPrevious ?? false)
                enabled: usable
                onClicked: page.player?.previous()

                contentItem: Item {
                    Glyph {
                        anchors.centerIn: parent
                        scale: 1.15
                        fill: prevButton.hovered ? "#ffffff" : "#cfd0dc"
                        d: "M3.6 5 H4.8 V13 H3.6 Z M14 5 L6.6 9 L14 13 Z"
                    }
                }
            }

            TransportButton {
                id: playButton

                primary: true
                anchors.centerIn: parent
                width: 28
                height: width
                text: page.playing ? "Pause" : "Play"
                colIdle: page.blend("#ededf2", page.accent, 0.40 * page.bloom)
                colHover: page.blend("#ffffff", page.accent, 0.26 * page.bloom)
                colDown: page.blend("#c5c7d2", page.accent, 0.42 * page.bloom)
                usable: !page.retryingPlayback && (page.playbackStalled ? !!page.player?.canPlay
                    : page.canReplay || !!page.browserTrack?.canToggle
                    || (page.useNativeTransport && (page.player?.canTogglePlaying ?? false)))
                enabled: usable
                onClicked: {
                    if (page.playbackStalled)
                        page.recoverPlaybackRequested()
                    else if (page.canReplay)
                        page.replayRequested()
                    else if (page.browserTrack?.canToggle)
                        page.appVolume.toggleBrowserPlayback()
                    else if (page.useNativeTransport)
                        page.player?.togglePlaying()
                }

                contentItem: Item {
                    Glyph {
                        anchors.centerIn: parent
                        fill: "#14151a"
                        opacity: 1 - page.mix
                        scale: 1.1 * (0.8 + 0.2 * (1 - page.mix))
                        d: "M6.6 4.6 L14 9 L6.6 13.4 Z"
                    }

                    Glyph {
                        anchors.centerIn: parent
                        fill: "#14151a"
                        opacity: page.mix
                        scale: 1.1 * (0.8 + 0.2 * page.mix)
                        d: "M5.4 4.6 H7.4 V13.4 H5.4 Z M10.6 4.6 H12.6 V13.4 H10.6 Z"
                    }
                }
            }

            TransportButton {
                id: nextButton

                x: dock.width - width
                width: (dock.width - playButton.width) / 2
                height: dock.height
                text: "Next track"
                usable: page.useNativeTransport && (page.player?.canGoNext ?? false)
                enabled: usable
                onClicked: page.player?.next()

                contentItem: Item {
                    Glyph {
                        anchors.centerIn: parent
                        scale: 1.15
                        fill: nextButton.hovered ? "#ffffff" : "#cfd0dc"
                        d: "M14.4 5 H13.2 V13 H14.4 Z M4 5 L11.4 9 L4 13 Z"
                    }
                }
            }
        }

        Item {
            id: volumeRow

            x: dock.x + 7
            y: 146
            width: dock.width - 14
            height: 20
            opacity: appVolume.available ? 1 : 0.45

            Shape {
                id: speaker

                readonly property bool muted: appVolume.available && volumeSlider.value === 0

                width: 16
                height: 16
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                ShapePath {
                    strokeWidth: 1.2
                    strokeColor: page.ink
                    fillColor: "transparent"
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.RoundCap
                    PathSvg {
                        path: "M2 6 H4.5 L8 3.5 V12.5 L4.5 10 H2 Z " + (speaker.muted
                            ? "M10.5 6.25 L14 9.75 M14 6.25 L10.5 9.75"
                            : "M10.5 6 Q12.5 8 10.5 10 M12.5 4.5 Q16 8 12.5 11.5")
                    }
                }
            }

            Text {
                id: volumeLabel

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 35
                horizontalAlignment: Text.AlignRight
                text: appVolume.available ? Math.round(volumeSlider.value) + "%" : "—"
                color: page.ink
                font.family: page.fontFamily
                font.pixelSize: 10
            }

            Controls.Slider {
                id: volumeSlider

                property var dragPlayer: null
                property string dragTarget: ""
                readonly property bool sameTarget: dragPlayer === page.player && dragTarget === appVolume.targetToken

                anchors.left: speaker.right
                anchors.leftMargin: 9
                anchors.right: volumeLabel.left
                anchors.rightMargin: 9
                height: parent.height
                padding: 4
                from: 0
                to: 100
                stepSize: 1
                wheelEnabled: false
                enabled: appVolume.available
                Accessible.name: "Player volume"
                onPressedChanged: {
                    dragPlayer = pressed ? page.player : null
                    dragTarget = pressed ? appVolume.targetToken : ""
                }
                onMoved: {
                    if (!pressed || sameTarget)
                        appVolume.setLevel(Math.round(value))
                }

                Binding on value {
                    when: !volumeSlider.pressed || !volumeSlider.sameTarget
                    value: Math.min(100, Math.round(appVolume.level * 100))
                    restoreMode: Binding.RestoreNone
                }

                background: Rectangle {
                    x: volumeSlider.leftPadding
                    y: (volumeSlider.height - height) / 2
                    width: volumeSlider.availableWidth
                    height: 3
                    radius: height / 2
                    color: Qt.rgba(1, 1, 1, 0.14)

                    Rectangle {
                        width: parent.width * volumeSlider.visualPosition
                        height: parent.height
                        radius: parent.radius
                        color: page.ink
                    }
                }

                handle: Rectangle {
                    width: 8
                    height: 8
                    x: volumeSlider.leftPadding + volumeSlider.availableWidth * volumeSlider.visualPosition - width / 2
                    y: (volumeSlider.height - height) / 2
                    radius: width / 2
                    color: volumeSlider.pressed ? "#ffffff" : page.ink
                    visible: appVolume.available
                }
            }
        }
    }
}
