pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import "../components" as Ui

Item {
    id: demo

    required property bool playing
    required property real closingProgress
    required property string fontFamily
    required property string compactFontFamily
    required property color accent
    required property int islandTop
    required property int restingOffset
    required property int restingWidth
    required property int restingHeight
    required property int expandedWidth
    required property int expandedHeight
    required property string compactText
    required property string homeTime
    required property string homePeriod
    required property real panelOpacity
    required property string homeDate
    signal played()

    property bool ready: false
    property bool revealed: false
    property real openness: revealed ? 1 : 0
    property real speechTime: 0
    readonly property real stageHeight: pill.y + pill.height + 3
    readonly property string caption: ready && !revealed ? "Hover to open" : ""
    readonly property var speechWords: revealed
        ? ["Yeah", "there’s", "a", "whole", "thing", "in", "there"]
        : ["Hey", "I’m", "Islu"]
    readonly property var wordTimes: revealed
        ? [[0.08, 0.4], [0.48, 0.64], [0.72, 0.8], [0.88, 1.12], [1.2, 1.36], [1.44, 1.52], [1.64, 1.84]]
        : [[0.05, 0.53], [0.61, 0.69], [0.77, 1.25]]
    readonly property int wordIndex: wordTimes.findIndex(range => speechTime >= range[0] && speechTime < range[1])

    function reveal(): void {
        if (ready && !revealed && playing) {
            revealed = true
            speechTime = 0
            replyTimer.start()
        }
    }

    Behavior on openness { NumberAnimation { duration: 410; easing.type: Easing.OutQuint } }

    Timer {
        interval: 1450
        running: demo.playing && !demo.ready
        onTriggered: {
            demo.ready = true
            if (hover.hovered)
                demo.reveal()
            else
                keyboardTarget.forceActiveFocus()
        }
    }

    Timer {
        id: replyTimer
        interval: 280
        onTriggered: if (demo.playing) reply.running = true
    }

    Ui.WelcomeAudio {
        path: decodeURIComponent(Qt.resolvedUrl("../../assets/audio/hello.ogg").toString().replace(/^file:\/\//, ""))
        running: demo.playing && !demo.revealed
        onStarted: speech.restart()
    }

    Ui.WelcomeAudio {
        id: reply
        path: decodeURIComponent(Qt.resolvedUrl("../../assets/audio/reveal.ogg").toString().replace(/^file:\/\//, ""))
        onStarted: speech.restart()
        onExited: if (demo.playing) demo.played()
    }

    onPlayingChanged: {
        if (!playing) {
            replyTimer.stop()
            reply.running = false
            speech.stop()
        }
    }

    NumberAnimation {
        id: speech
        target: demo
        property: "speechTime"
        from: 0
        to: 2
        duration: 2000
    }

    Rectangle {
        id: pill

        readonly property real openness: demo.openness * (1 - demo.closingProgress)
        readonly property real clockExpansion: openness * openness * (3 - 2 * openness)

        anchors.top: parent.top
        anchors.topMargin: demo.islandTop + demo.restingOffset * (1 - openness)
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(demo.width, demo.restingWidth + (demo.expandedWidth - demo.restingWidth) * openness)
        height: demo.restingHeight + (demo.expandedHeight - demo.restingHeight) * openness
        radius: 20 + 8 * openness
        color: "transparent"
        clip: true

        HoverHandler {
            id: hover
            onHoveredChanged: if (hovered) demo.reveal()
        }

        Controls.Button {
            id: keyboardTarget
            anchors.fill: parent
            visible: !demo.revealed
            enabled: demo.ready
            opacity: 0
            Accessible.name: "Open Islu clock"
            Keys.onReturnPressed: demo.reveal()
            Keys.onEnterPressed: demo.reveal()
            onClicked: demo.reveal()
        }

        Ui.IslandSurface {
            anchors.fill: parent
            panelOpacity: demo.panelOpacity
            cornerRadius: pill.radius
            expansion: pill.clockExpansion
            motion: 4 * pill.openness * (1 - pill.openness)
        }

        Ui.HomeFace {
            anchors.fill: parent
            fontFamily: demo.fontFamily
            compactFontFamily: demo.compactFontFamily
            compactTime: demo.compactText
            time: demo.homeTime
            dayPeriod: demo.homePeriod
            date: demo.homeDate
            expansion: pill.clockExpansion
            panelOpacity: demo.panelOpacity
            showDate: demo.homeDate !== ""
            showWeather: true
            temperature: "7°C"
            hasTemperature: true
            showBattery: true
            batteryLevel: 0.67
            batteryStatus: "Battery"
        }
    }

    WelcomeGuide {
        width: Math.min(125, demo.width * 0.4)
        height: width * 0.87
        x: Math.max(0, (demo.width - Math.min(demo.width, demo.restingWidth)) / 2
            - width * 0.64 + demo.openness * 7)
        y: -height * 0.12
        scale: 1 - 0.65 * demo.closingProgress
        opacity: 1 - demo.closingProgress
        accent: demo.accent
        mood: demo.revealed ? "goodbye" : "hello"
        animate: demo.playing
        speaking: demo.wordIndex >= 0
        wordBeat: demo.wordIndex
        spokenWord: demo.speechWords[demo.wordIndex] ?? ""
        acting: true
        glance: demo.ready ? (1 - demo.openness) * 0.7 : 0
        squash: Math.sin(Math.PI * demo.openness) * -0.1
        lean: Math.sin(Math.PI * demo.openness) * 12
    }
}
