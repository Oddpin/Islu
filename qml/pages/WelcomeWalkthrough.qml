pragma ComponentBehavior: Bound

import QtQuick
import "../components" as Ui
import "../services" as Services

Item {
    id: demo

    required property bool playing
    required property real finishProgress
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
    required property real availableHeight
    required property string compactText
    required property string homeTime
    required property string homePeriod
    required property real panelOpacity
    required property string homeDate
    signal played()

    readonly property var chapters: [
        { key: "home", start: 0, color: "#c9d5ff", reaction: "hello", lines: [
            { text: "Hey, I’m Islu.", times: [[0.28, 0.62], [0.62, 0.74], [0.74, 1.46]] },
            { text: "Here, watch this.", times: [[1.81, 2.15], [2.15, 2.45], [2.45, 2.90]] },
            { text: "This is Home.", times: [[3.38, 3.80], [3.80, 3.91], [3.91, 4.55]] },
            { text: "Hover for the time, date, and battery.", times: [[4.96, 5.42], [5.42, 5.46], [5.46, 5.65], [5.65, 6.27], [6.27, 6.39], [6.39, 6.72], [6.72, 7.24]] },
            { text: "Scroll to switch tabs.", times: [[7.58, 8.00], [8.00, 8.11], [8.11, 8.76], [8.76, 8.97]] }
        ] },
        { key: "spotify", start: 9.35, color: "#bde2d0", reaction: "curious", press: 2.78, lines: [
            { text: "This is Media.", times: [[0.39, 0.80], [0.80, 0.89], [0.89, 1.58]] },
            { text: "Spotify shows up here when it’s open.", times: [[1.92, 2.38], [2.38, 2.59], [2.59, 2.70], [2.70, 3.16], [3.16, 3.24], [3.24, 3.38], [3.38, 3.81]] }
        ] },
        { key: "focus", start: 13.46, color: "#d7caff", reaction: "deadpan", press: 3.11, lines: [
            { text: "This is Focus.", times: [[0.47, 0.91], [0.91, 1.05], [1.05, 1.83]] },
            { text: "I’ll start a timer.", times: [[2.18, 2.36], [2.36, 2.60], [2.60, 2.65], [2.65, 3.04]] },
            { text: "The focusing part is still on you, unfortunately.", times: [[3.45, 3.63], [3.63, 4.13], [4.13, 4.39], [4.39, 4.80], [4.80, 4.85], [4.85, 4.94], [4.94, 5.24], [5.24, 6.29]] }
        ] },
        { key: "notes", start: 20.39, color: "#f2d0b1", reaction: "curious", press: 3.7, lines: [
            { text: "And this is To-Do.", times: [[0.48, 0.92], [0.92, 1.10], [1.10, 1.28], [1.28, 1.94]] },
            { text: "I’ll write that down before I pretend I’ll remember.", times: [[2.28, 2.43], [2.43, 2.73], [2.73, 2.78], [2.78, 2.96], [2.96, 3.23], [3.23, 3.61], [3.61, 3.65], [3.65, 4.02], [4.02, 4.63]] }
        ] },
        { key: "settings", start: 25.69, color: "#c9d5ff", reaction: "goodbye", press: 4.15, lines: [
            { text: "Last stop, Settings.", times: [[0.48, 0.91], [0.91, 1.16], [1.16, 1.97]] },
            { text: "I’m going with 24-hour time.", times: [[2.34, 2.52], [2.52, 2.82], [2.82, 3.06], [3.06, 3.68], [3.68, 4.14]] },
            { text: "You can change it.", times: [[4.48, 4.56], [4.56, 4.82], [4.82, 4.93], [4.93, 5.15]] },
            { text: "I’ll get over it.", times: [[5.46, 5.63], [5.63, 5.74], [5.74, 5.96], [5.96, 6.16]] },
            { text: "Alright, I’ll give you your screen back.", times: [[7.59, 8.24], [8.25, 8.37], [8.59, 8.92], [8.92, 9.17], [9.17, 9.50], [9.50, 9.91], [9.91, 10.05]] },
            { text: "Most of it.", times: [[10.60, 11.03], [11.03, 11.22], [11.22, 11.32]] }
        ] }
    ]

    property real time: 0
    property bool focusStarted: false
    property bool noteAdded: false
    property bool formatChanged: false
    property bool timelineReady: false
    readonly property string narration: decodeURIComponent(
        Qt.resolvedUrl("../../assets/audio/welcome.ogg").toString().replace(/^file:\/\//, ""))
    property string clockFormat: "12"
    readonly property string note: "Star Islu on GitHub. I’ll act surprised."
    readonly property int durationMs: 37390
    readonly property bool complete: time >= durationMs / 1000
    readonly property var chapter: {
        const next = chapters.findIndex(item => item.start > time)
        return chapters[next === -1 ? chapters.length - 1 : Math.max(0, next - 1)]
    }
    readonly property real localTime: time - chapter.start
    readonly property int cueIndex: Math.max(0, chapter.lines.filter(item => item.times[0][0] <= localTime).length - 1)
    readonly property var cue: chapter.lines[cueIndex]
    readonly property var words: cue.text.split(" ")
    readonly property int wordIndex: cue.times.findIndex(range => localTime >= range[0] && localTime < range[1])
    readonly property int spokenWords: cue.times.filter(range => localTime >= range[1]).length
    readonly property string word: words[wordIndex] ?? ""
    readonly property string caption: farewell && localTime < 7.59 ? "" : cue.text
    readonly property bool home: chapter.key === "home"
    readonly property bool showingSettings: chapter.key === "settings"
    readonly property bool farewell: showingSettings && localTime >= 6.52
    readonly property real farewellHome: farewell ? easeOut(progress(9.38, 10.19)) : 0
    readonly property real farewellSigh: Math.sin(Math.PI * progress(6.57, 7.06))
    readonly property real farewellReach: progress(8.65, 9.20) * (1 - progress(9.91, 10.24))
    readonly property real pillGlance: progress(9.93, 10.18) * (1 - progress(10.38, 10.66))
    readonly property real roomGlance: progress(6.94, 7.43) * (1 - progress(7.77, 8.40))
    readonly property real sideEye: progress(10.40, 10.66) * (1 - progress(11.05, 11.48))
    readonly property bool hasDemoAction: !home
    readonly property real pressAt: chapter.press ?? 4.84
    readonly property real opening: home ? easeOut(progress(2.7, 3.43)) : 1
    readonly property real settingsExpand: showingSettings ? easeOut(progress(0.12, 0.8)) : 0
    readonly property real approach: hasDemoAction ? progress(pressAt - 1.46, pressAt - 0.36) : 0
    readonly property real retreat: hasDemoAction ? progress(pressAt + 0.20, pressAt + 1.06) : 0
    readonly property real anticipation: Math.sin(Math.PI * progress(pressAt - 1.81, pressAt - 1.46))
    readonly property real landing: Math.sin(Math.PI * progress(pressAt - 0.36, pressAt - 0.09))
    readonly property real tap: hasDemoAction ? progress(pressAt - 0.38, pressAt)
        * (1 - progress(pressAt + 0.08, pressAt + 0.33)) : 0
    readonly property real pulse: progress(pressAt, pressAt + 0.51)
    readonly property real stageHeight: island.y + island.height + 3
    readonly property point action: chapter.key === "spotify" ? music.recordCenter
        : chapter.key === "focus" ? focusExample.primaryActionCenter
        : chapter.key === "notes" ? notes.addCenter
        : showingSettings ? settings.twentyFourHourCenter : Qt.point(0, 0)

    function progress(from: real, to: real): real {
        return Math.max(0, Math.min(1, (localTime - from) / (to - from)))
    }

    function easeOut(amount: real): real {
        return 1 - Math.pow(1 - amount, 3)
    }

    function mix(from: real, to: real, amount: real): real {
        return from + (to - from) * amount
    }

    NumberAnimation on time {
        from: 0
        to: demo.durationMs / 1000
        duration: demo.durationMs
        running: demo.playing && demo.timelineReady
    }

    onTimeChanged: {
        if (chapter.key === "notes" && !noteAdded) {
            notes.draftText = note.slice(0, Math.floor(note.length * progress(pressAt - 1.48, pressAt - 0.18)))
        }
        if (localTime < pressAt)
            return

        switch (chapter.key) {
        case "focus":
            if (!focusStarted) {
                focusStarted = true
                rehearsal.primaryAction()
            }
            break
        case "notes":
            if (!noteAdded) {
                noteAdded = true
                notes.addTask()
            }
            break
        case "settings":
            if (!formatChanged) {
                formatChanged = true
                clockFormat = "24"
            }
            break
        }
    }

    onCompleteChanged: if (complete) played()
    onPlayingChanged: if (!playing) timelineReady = false

    Ui.WelcomeAudio {
        path: demo.narration
        running: demo.playing
        onStarted: demo.timelineReady = true
    }

    Services.FocusTimer {
        id: rehearsal
        focusMinutes: 25
        breakMinutes: 5
        persistent: false
    }

    QtObject {
        id: sampleVolume
        readonly property var browserTarget: null
        readonly property var browserItems: []
        readonly property bool available: false
        readonly property real level: 0
    }

    Rectangle {
        id: island

        readonly property real homeBlend: demo.home ? 1 : Math.max(demo.farewellHome, demo.finishProgress)
        readonly property real settingsBlend: demo.settingsExpand * (1 - homeBlend)
        readonly property real openWidth: demo.mix(demo.expandedWidth, 460, settingsBlend)
        readonly property real openHeight: demo.mix(demo.expandedHeight,
            Math.max(demo.expandedHeight, Math.min(436, demo.availableHeight - 178)), settingsBlend)
        readonly property real openness: demo.opening * (1 - demo.closingProgress)
        readonly property real clockExpansion: openness * openness * (3 - 2 * openness)

        anchors.top: parent.top
        anchors.topMargin: demo.mix(demo.islandTop + demo.restingOffset, demo.islandTop, openness)
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(demo.width, demo.mix(demo.restingWidth, openWidth, openness))
        height: demo.mix(demo.restingHeight, openHeight, openness)
        radius: demo.mix(20, 28, openness)
        color: Qt.alpha("#14121a", 1 - homeBlend)
        border.color: Qt.alpha("#342f41", 1 - homeBlend)
        clip: true

        Item {
            anchors.fill: parent
            opacity: island.homeBlend
            visible: opacity > 0

            Ui.IslandSurface {
                anchors.fill: parent
                panelOpacity: demo.panelOpacity
                cornerRadius: island.radius
                expansion: island.clockExpansion
                motion: 4 * island.openness * (1 - island.openness)
            }
        }

        Ui.HomeFace {
            anchors.fill: parent
            opacity: island.homeBlend
            visible: opacity > 0
            fontFamily: demo.fontFamily
            compactFontFamily: demo.compactFontFamily
            compactTime: demo.compactText
            time: demo.homeTime
            dayPeriod: demo.homePeriod
            date: demo.homeDate
            expansion: island.clockExpansion
            panelOpacity: demo.panelOpacity
            showDate: demo.homeDate !== ""
            showWeather: true
            temperature: "7°C"
            hasTemperature: true
            showBattery: true
            batteryLevel: 0.67
            batteryStatus: "Battery"
        }

        MediaPage {
            id: music
            anchors.fill: parent
            visible: demo.chapter.key === "spotify"
            enabled: false
            opacity: demo.progress(0, 0.35)
            player: null
            emptyTitle: "Spotify"
            volumeService: sampleVolume
            fontFamily: demo.fontFamily
        }

        FocusPage {
            id: focusExample
            anchors.fill: parent
            visible: demo.chapter.key === "focus"
            enabled: false
            opacity: demo.progress(0, 0.35)
            session: rehearsal
            fontFamily: demo.fontFamily
        }

        TasksPage {
            id: notes
            anchors.fill: parent
            visible: demo.chapter.key === "notes"
            enabled: false
            opacity: demo.progress(0, 0.35)
            persistent: false
            fontFamily: demo.fontFamily
        }

        SettingsPage {
            id: settings
            anchors.fill: parent
            visible: demo.showingSettings
            enabled: false
            opacity: demo.progress(0.15, 0.5) * (1 - island.homeBlend)
            fontFamily: demo.fontFamily
            showDate: true
            showWeather: true
            showBattery: true
            backgroundOpacity: 100
            batteryAlertThreshold: 15
            focusMinutes: 25
            breakMinutes: 5
            focusChimeEnabled: true
            maxSessionMinutes: 180
            clockFormat: demo.clockFormat
            temperatureUnit: "C"
            currentCity: ""
            manualCityLocation: false
            cityReady: false
            citySaving: false
            citySaveFailed: false
            notificationsEnabled: false
        }

        Rectangle {
            x: demo.action.x - width / 2
            y: demo.action.y - height / 2
            width: demo.mix(24, 62, demo.pulse)
            height: width
            radius: width / 2
            color: "transparent"
            border.color: demo.accent
            opacity: demo.hasDemoAction && demo.pulse > 0 ? (1 - demo.pulse) * 0.8 : 0
        }
    }

    WelcomeGuide {
        id: guide
        width: Math.min(125, demo.width * 0.4)
        height: width * 0.87
        x: {
            const left = island.x - width * 0.62 - demo.anticipation * 8
            const button = island.x + demo.action.x - width * 0.84
            const away = Math.min(demo.width - width, island.x + island.width - width * 0.50)
            return demo.mix(demo.mix(left, button, demo.approach), away, demo.easeOut(demo.retreat))
        }
        y: {
            const ledge = Math.max(-height * 0.14, island.y - height * 0.60)
            const button = island.y + demo.action.y - height * 0.76
            return demo.mix(demo.mix(ledge, button, demo.approach), ledge + 14, demo.retreat)
                - Math.sin(Math.PI * demo.approach) * 45 - Math.sin(Math.PI * demo.retreat) * 29
        }
        z: 2
        scale: 1 - 0.72 * demo.closingProgress
        opacity: Math.max(0, 1 - 1.6 * demo.closingProgress)
        transform: Translate {
            x: (island.x + island.width / 2 - guide.x - guide.width / 2) * demo.closingProgress
            y: (island.y + island.height / 2 - guide.y - guide.height / 2) * demo.closingProgress
                - 28 * Math.sin(Math.PI * demo.closingProgress)
        }
        accent: demo.accent
        mood: {
            if (demo.farewell) {
                if (demo.localTime < 6.96)
                    return "calm"
                if (demo.localTime < 10.02)
                    return "curious"
                return demo.localTime < 10.62 ? "deadpan" : "smirk"
            }
            if (demo.home)
                return demo.cueIndex === 0 ? "hello" : "curious"
            return demo.localTime < demo.pressAt ? "curious" : demo.chapter.reaction
        }
        animate: demo.playing
        speaking: demo.word !== ""
        wordBeat: demo.wordIndex
        spokenWord: demo.word
        acting: true
        reactToMood: !demo.farewell
        glance: demo.farewell ? demo.roomGlance - demo.pillGlance + 0.5 * demo.sideEye
            : demo.hasDemoAction ? demo.progress(demo.pressAt - 2.04, demo.pressAt - 1.54)
            * (1 - demo.progress(demo.pressAt + 0.06, demo.pressAt + 0.86))
            : demo.progress(2.1, 2.45) * (1 - demo.progress(3.8, 4.4))
        glanceDown: demo.farewell ? 0.8 * demo.pillGlance + 0.28 * demo.farewellSigh : glance
        squash: demo.farewell ? 0.12 * demo.farewellSigh
            : demo.anticipation * 0.19 + demo.landing * 0.17 - Math.sin(Math.PI * demo.approach) * 0.12
        lean: demo.farewell ? 8 * demo.farewellReach - 7 * demo.pillGlance + 4 * demo.farewellSigh
            : demo.anticipation * -13 + Math.sin(Math.PI * demo.approach) * 15 - demo.tap * 9
        gesture: demo.farewell ? demo.farewellReach : demo.tap
        wave: demo.home ? Math.sin(Math.PI * demo.progress(0.53, 1.68))
            : Math.sin(Math.PI * demo.finishProgress)
    }
}
