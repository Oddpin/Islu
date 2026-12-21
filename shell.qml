import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import "qml/components" as Ui
import "qml/pages" as Pages
import "qml/services" as Services

ShellRoot {
    id: root

    readonly property var islandScreen: Quickshell.screens.find(output => output.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0] ?? null
    readonly property int islandTop: 25
    readonly property int restingOffset: 2
    readonly property int restingWidth: 148
    readonly property int restingHeight: 42
    readonly property int expandedWidth: 320
    readonly property int expandedHeight: 172
    readonly property int homeWidth: 336
    readonly property int homeHeight: 180
    readonly property bool alarmEditorOpen: expanded && selectedTab === "focus" && focusPage.alarmEditing
    readonly property int spotifyPlaylistLimit: 5
    readonly property int quickAppLimit: 4
    readonly property real minimumBackgroundOpacity: 0.5
    readonly property real effectiveBackgroundOpacity: minimumBackgroundOpacity
        + (1 - minimumBackgroundOpacity) * preferences.backgroundOpacity / 100
    readonly property string idleHomeTheme: preferences.homeThemeMode === "auto" ? homeTheme : "amoled"
    readonly property string expandedHomeTheme: preferences.homeThemeMode === "amoled" ? "" : homeTheme
    readonly property string homeTheme: {
        const hour = clock.hour
        if (hour < 5) return "midnight"
        if (hour < 7) return "earlyMorning"
        if (hour < 12) return "morning"
        if (hour < 17) return "afternoon"
        if (hour < 20) return "evening"
        return "night"
    }
    readonly property bool windowBehind: overlap.covered
    readonly property bool islandInteractive: alarmClock.ringing || alarmEditorOpen || !windowBehind || edgeRevealed
    readonly property color microphoneColor: "#f3ad68"
    readonly property int microphoneFooterHeight: 26
    property bool existingUser: false
    property bool welcomeChecked: false
    property bool legacyWelcomeChecked: false
    property bool legacyWelcomeSeen: false
    property bool welcomeSeen: false
    property bool welcomeOpen: false
    property bool welcomePreview: false
    property string welcomeStartupPreview: ""
    property bool welcomeInteractive: false
    property var welcomeScreen: null
    property int welcomeWorkspace: 0
    property string previousWelcomeWorkspace: ""

    readonly property string welcomeState: {
        const stateHome = Quickshell.env("XDG_STATE_HOME") ?? ""
        const directory = stateHome.startsWith("/") ? stateHome : Quickshell.env("HOME") + "/.local/state"
        return directory + "/islu/welcome"
    }

    function focusWelcomeWorkspace(selector: string): void {
        Hyprland.dispatch(Hyprland.usingLua
            ? "hl.dsp.focus({ workspace = " + JSON.stringify(selector) + " })"
            : "workspace " + selector)
    }

    function openWelcome(preview: bool, interactive: bool, startupPreview: string): bool {
        if (!islandScreen || welcomeOpen || welcomeWorkspaceQuery.phase !== "")
            return false
        welcomePreview = preview
        welcomeStartupPreview = startupPreview
        welcomeInteractive = interactive
        welcomeScreen = islandScreen
        if (Hyprland.focusedMonitor?.name === welcomeScreen.name) {
            welcomeWorkspaceQuery.phase = "enter"
            welcomeWorkspaceQuery.running = true
        } else {
            showWelcome()
        }
        return true
    }

    function rememberWelcome(): void {
        welcomeSeen = true
        welcomeFile.setText("seen\n")
    }

    function showWelcome(): void {
        welcomeOpen = true
        if (!welcomePreview)
            rememberWelcome()
    }

    function dismissWelcome(): void {
        if (!welcomeOpen)
            return
        welcomeOpen = false
        if (previousWelcomeWorkspace !== "") {
            welcomeWorkspaceQuery.phase = "leave"
            welcomeWorkspaceQuery.running = true
        } else {
            finishWelcome()
        }
    }

    function finishWelcome(): void {
        welcomeWorkspace = 0
        previousWelcomeWorkspace = ""
    }

    property bool expanded: false
    property bool edgeRevealed: false
    property string selectedTab: "clock"
    readonly property bool hasFocusSession: alarmClock.ringing || focus.inSession || focus.finished
    property bool spotifyViewOpen: false
    property var spotifyStandbyTrack: null
    readonly property bool spotifyPlaying: desktopSpotify.player?.isPlaying ?? false
    property bool desktopSpotifySelected: false
    property bool spotifyStartedFromIsland: false
    property bool spotifyObservedPlaying: false
    readonly property bool spotifyPauseGraceActive: !spotifyPlaying
        && (spotifyStartedFromIsland || spotifyObservedPlaying || spotifyPauseTimeout.running)
    readonly property bool keepSpotifySelected: desktopSpotifySelected || spotifyPauseGraceActive
    property bool mediaSourcesOpen: false
    property string mediaSourceName: ""
    property string mediaVideoToken: ""
    readonly property bool spotifyOnTab: spotifyViewOpen && expanded && selectedTab === "media"
    readonly property bool settingsOpen: selectedTab === "settings"
    readonly property var availableTabs: ["clock", "media", "focus", "todo", "settings"]
    property string completionMonitor: ""
    property string completedMode: "focus"
    readonly property string completionLabel: completedMode === "timer" ? "Timer complete" : "Focus complete"
    readonly property bool focusNoticeVisible: focusNoticeTimer.running
    readonly property bool showingFocusNotice: focusNoticeVisible || pill.focusNoticeProgress > 0
    property string batteryNoticeKind: ""
    property string pendingBatteryNotice: ""
    property string batteryNoticeMonitor: ""
    property int batteryNoticePercent: -1
    readonly property bool batteryNoticesEnabled: displayPreferencesLoaded && preferences.showBattery && hasBattery
    readonly property bool batteryNoticeApplies: batteryNoticeRelevant(batteryNoticeKind)
    readonly property bool showingBatteryNotice: batteryNoticeTimer.running || pill.batteryNoticeProgress > 0
    readonly property var volumeSink: Pipewire.defaultAudioSink
    readonly property var volumeAudio: volumeSink?.ready ? volumeSink.audio : null
    readonly property int outputPercent: volumeAudio && Number.isFinite(volumeAudio.volume)
        ? Math.max(0, Math.round(volumeAudio.volume * 100)) : -1
    readonly property bool outputMuted: volumeAudio?.muted ?? false
    property var previousVolumeSink: null
    property int previousOutputPercent: -1
    property bool previousOutputMuted: false
    property string controlKind: "volume"
    property int controlLevel: 0
    property bool controlMuted: false
    property double lastVolumeFeedbackAt: 0
    property int fallbackVolumeLevel: 0
    readonly property bool canShowControlNotice: !showingFocusNotice && !showingBatteryNotice
        && (!expanded || (!settingsOpen && !todoPage.editing && !spotifyOnTab && !alarmEditorOpen))
        && !savedDelay.running && !savedVisible && pill.savedProgress === 0
    readonly property bool showingIslandNotice: !alarmClock.ringing && (showingFocusNotice || showingBatteryNotice
        || controlNoticeTimer.running || pill.controlNoticeProgress > 0
        || appNotifications.active || pill.appNoticeProgress > 0)
    readonly property bool canShowBatteryNotice: batteryNoticesEnabled && Number.isFinite(batteryLevel) && !showingFocusNotice
        && !settingsOpen && !alarmEditorOpen && !savedDelay.running && !savedVisible && pill.savedProgress === 0
    readonly property var islandTargetScreen: {
        if (alarmClock.ringing)
            return islandScreen
        const name = showingFocusNotice ? completionMonitor : showingBatteryNotice ? batteryNoticeMonitor : ""
        return Quickshell.screens.find(output => output.name === name) ?? islandScreen
    }
    property var recentMediaPlayers: []
    readonly property var mediaPlayers: Mpris.players.values.filter(player => player.canControl
        && player.dbusName !== "org.mpris.MediaPlayer2.playerctld"
        && player.playbackState !== MprisPlaybackState.Stopped
        && (player.isPlaying || player.trackTitle.trim()))
    readonly property bool retainSpotifyPlayback: !mediaSourceName && keepSpotifySelected
        && (!!desktopSpotify.player || !!desktopSpotify.lastTrack)
    readonly property var mediaPlayer: mediaPlayers.find(player => player.dbusName === mediaSourceName)
        ?? (retainSpotifyPlayback ? desktopSpotify.player : selectMediaPlayer(mediaPlayers))
    readonly property bool showSpotifyLibraryPlayback: !mediaSourceName && desktopSpotify.libraryPlaybackActive
        && (desktopSpotifySelected || spotifyPauseGraceActive)
    readonly property bool musicIdle: !spotifyStandbyTrack && !showSpotifyLibraryPlayback && !retainSpotifyPlayback && (!mediaPlayer
        || (mediaPlayer === desktopSpotify.player && !spotifyPlaying && !keepSpotifySelected
            && !mediaSourceName && !!desktopSpotify.lastTrack))
    property var mediaVolumes: []
    readonly property var selectedMediaVolume: mediaVolumes.find(volume => volume.player === mediaPlayer) ?? null
    readonly property var mediaSourceChoices: {
        const sources = []
        for (const player of mediaPlayers) {
            const volume = mediaVolumes.find(service => service.player === player)
            const items = volume?.browserItems ?? []
            if (items.length) {
                for (const item of items)
                    sources.push({ player, item })
            } else {
                sources.push({ player, item: null })
            }
        }
        return sources
    }
    readonly property bool hasMediaSourceChoices: mediaSourceChoices.length > 1
    readonly property var previewPlayer: selectMediaPlayer(mediaPlayers.filter(isMusicPlayer))
    readonly property var musicPlayerIds: [
        "spotify", "spotifyd", "ncspot", "spot", "audacious", "amarok", "amberol", "clementine",
        "cmus", "deadbeef", "elisa", "g4music", "gnomemusic", "lollypop", "mpd", "music",
        "musicpod", "quodlibet", "rhythmbox", "strawberry", "tauon", "tauonmusicbox"
    ]

    function selectMediaPlayer(players: var): var {
        const recent = recentMediaPlayers.map(name => players.find(player => player.dbusName === name)).filter(Boolean)
        return recent.find(player => player.isPlaying) ?? players.find(player => player.isPlaying)
            ?? recent[0] ?? players[0] ?? null
    }

    function tapSpotifyShortcut(): void {
        if (!displayPreferencesLoaded)
            return
        if (!desktopSpotify.lastTrack) {
            spotifyViewOpen = true
            return
        }
        spotifyStandbyTrack = desktopSpotify.lastTrack
    }

    function playSpotifyStandby(): void {
        if (!spotifyStandbyTrack && retainSpotifyPlayback && !desktopSpotify.player)
            spotifyStandbyTrack = desktopSpotify.lastTrack
        if (!spotifyStandbyTrack)
            return
        const uri = spotifyStandbyTrack.uri
        if (desktopSpotify.pendingReplay === uri) {
            desktopSpotify.requestReplay(uri)
            endIslandSpotifyPlayback()
            return
        }
        mediaSourceName = ""
        mediaVideoToken = ""
        beginIslandSpotifyPlayback()
        desktopSpotify.requestReplay(uri)
    }

    function beginIslandSpotifyPlayback(): void {
        desktopSpotifySelected = true
        spotifyStartedFromIsland = true
        if (spotifyPlaying) {
            spotifyPauseTimeout.stop()
        } else {
            // Allow Spotify time to connect before playback has started.
            spotifyPauseTimeout.interval = 60000
            spotifyPauseTimeout.restart()
        }
    }

    function endIslandSpotifyPlayback(): void {
        spotifyPauseTimeout.stop()
        spotifyStartedFromIsland = false
        desktopSpotifySelected = false
    }

    Timer {
        id: spotifyPauseTimeout
        onTriggered: root.endIslandSpotifyPlayback()
    }

    function chooseMediaSource(name: string, token: string): void {
        if (name && !mediaSourceChoices.some(source => source.player.dbusName === name
                && (source.item?.token ?? "") === token))
            return

        spotifyStandbyTrack = null
        desktopSpotifySelected = false
        mediaSourceName = name
        mediaVideoToken = token
        mediaSourcesOpen = false
    }

    function pinSpotifyFavorite(link: string): void {
        const uri = desktopSpotify.spotifyUri(link)
        const favorites = preferences.spotifyFavorites
        if (!uri.startsWith("spotify:playlist:")) {
            spotifyPanel.favoriteMessage = "Enter a valid Spotify playlist link."
        } else if (favorites.some(entry => entry.uri === uri)) {
            spotifyPanel.favoriteMessage = "That link is already pinned."
        } else if (favorites.length < spotifyPlaylistLimit) {
            spotifyPanel.favoriteMessage = ""
            desktopSpotify.requestPlaylistMetadata(uri)
        } else {
            spotifyPanel.favoriteMessage = "Remove a playlist to free up a slot."
        }
    }

    function acceptSpotifyPlaylistMetadata(uri: string, title: string, requested: bool): void {
        const favorites = preferences.spotifyFavorites
        const existing = favorites.find(entry => entry.uri === uri)
        if (existing) {
            if (title && existing.title !== title) {
                preferences.spotifyFavorites = favorites.map(entry => entry.uri === uri ? {title, uri} : entry)
                saveDisplayPreferences()
            }
            if (requested) spotifyPanel.finishPin()
        } else if (requested) {
            if (!title) {
                spotifyPanel.favoriteMessage = "Couldn’t load playlist. Check link or retry."
            } else if (favorites.length >= spotifyPlaylistLimit) {
                spotifyPanel.favoriteMessage = "Remove a playlist to free up a slot."
            } else {
                preferences.spotifyFavorites = favorites.concat({title, uri})
                spotifyPanel.finishPin()
                saveDisplayPreferences()
            }
        }
    }

    function clearSpotifySelection(): void {
        if (!spotifyStandbyTrack || desktopSpotify.pendingReplay !== spotifyStandbyTrack.uri)
            spotifyStandbyTrack = null
        desktopSpotifySelected = false
    }

    onSelectedTabChanged: {
        if (selectedTab !== "media") {
            mediaSourcesOpen = false
            if (pill.mediaProgress === 0)
                clearSpotifySelection()
        }
    }

    onSpotifyPlayingChanged: {
        if (spotifyPlaying) {
            spotifyObservedPlaying = true
            spotifyStandbyTrack = null
            spotifyPauseTimeout.stop()
        } else if (spotifyStartedFromIsland || spotifyObservedPlaying) {
            spotifyPauseTimeout.interval = 5 * 60 * 1000
            spotifyPauseTimeout.restart()
            spotifyObservedPlaying = false
        }
    }

    Connections {
        target: desktopSpotify
        function onPendingReplayChanged() {
            if (!desktopSpotify.pendingReplay && (!root.expanded || root.selectedTab !== "media"))
                root.spotifyStandbyTrack = null
        }
    }

    onMediaPlayersChanged: {
        if (mediaSourceName && !mediaPlayers.some(player => player.dbusName === mediaSourceName))
            chooseMediaSource("", "")
    }

    onHasMediaSourceChoicesChanged: {
        if (!hasMediaSourceChoices)
            mediaSourcesOpen = false
    }

    Instantiator {
        model: ScriptModel { values: root.mediaPlayers }

        delegate: Services.MediaVolume {
            required property var modelData
            player: modelData
            selectedBrowserToken: player.dbusName === root.mediaSourceName ? root.mediaVideoToken : ""
            controlStreams: player === root.mediaPlayer
            watchBrowser: root.selectedTab === "media"
        }

        onObjectAdded: (_, service) => root.mediaVolumes = root.mediaVolumes.concat(service)
        onObjectRemoved: (_, service) => root.mediaVolumes = root.mediaVolumes.filter(item => item !== service)
    }

    function isMusicPlayer(player: var): bool {
        const ids = [player.dbusName, player.desktopEntry].map(name => String(name ?? "").toLowerCase()
            .replace(/\.(?:instance)?\d+$/, "").replace(/\.desktop$/, "").split(".").pop()
            .replace(/[^a-z0-9]/g, ""))
        const url = String(player.metadata?.["xesam:url"] ?? "")
        return ids.some(id => musicPlayerIds.includes(id))
            && !/\.(?:mkv|mov|mp4|m4v|avi|webm)(?:[?#]|$)/i.test(url)
    }

    // Hold one snapshot while artwork loads.
    readonly property string mediaTrackKey: previewPlayer?.trackTitle?.trim()
        ? JSON.stringify([previewPlayer.dbusName, previewPlayer.uniqueId, previewPlayer.trackTitle]) : ""
    readonly property bool canPreviewTrack: !expanded && !focus.inSession && !showingIslandNotice && !savedVisible
    property bool trackPreviewReady: false
    property string lastPreviewKey: ""
    property var previewTrackDetails: null

    function updatePreviewDetails(): void {
        const art = String(previewPlayer?.trackArtUrl || "")
        previewTrackDetails = {
            key: mediaTrackKey,
            title: previewPlayer?.trackTitle?.trim() || "",
            artwork: art.startsWith("/") ? "file://" + art : art
        }
    }

    function previewTrack(): void {
        if (!trackPreviewReady || !previewPlayer?.isPlaying || !mediaTrackKey || mediaTrackKey === lastPreviewKey)
            return
        if (previewPlayer === desktopSpotify.player && desktopSpotify.adPlaying)
            return

        lastPreviewKey = mediaTrackKey
        if (!canPreviewTrack)
            return

        updatePreviewDetails()
        trackPreviewTimer.restart()
    }

    onMediaTrackKeyChanged: Qt.callLater(previewTrack)
    onCanPreviewTrackChanged: if (!canPreviewTrack) trackPreviewTimer.stop()

    Connections {
        target: root.previewPlayer
        function onIsPlayingChanged(): void { Qt.callLater(root.previewTrack) }
        function onTrackArtUrlChanged(): void {
            if (trackPreviewTimer.running && root.mediaTrackKey === root.previewTrackDetails?.key)
                root.updatePreviewDetails()
        }
    }

    Timer {
        interval: 750
        running: true
        onTriggered: {
            root.lastPreviewKey = root.mediaTrackKey
            root.trackPreviewReady = true
        }
    }

    Timer {
        id: trackPreviewTimer
        interval: 3400
    }

    Instantiator {
        model: Mpris.players

        delegate: Connections {
            required property MprisPlayer modelData

            target: modelData

            function onIsPlayingChanged(): void {
                if (!modelData.isPlaying)
                    return

                const name = modelData.dbusName
                const connected = Mpris.players.values.map(player => player.dbusName)
                root.recentMediaPlayers = [name].concat(root.recentMediaPlayers
                    .filter(previous => previous !== name && connected.includes(previous)))
            }
        }
    }
    property bool cityPreferenceReady: false
    property bool citySaveFailed: false
    property bool cityWritePending: false
    property string previousCitySetting: ""
    property bool checkSavedAfterCollapse: false
    property bool savedVisible: false
    property string openingDisplaySettings: ""
    property string openingCityKey: ""
    property bool displayPreferencesLoaded: false
    property bool displaySaveFailed: false
    property bool focusChimePending: false
    property string savedDisplaySettings: ""
    property string writingDisplaySettings: ""
    readonly property int maxSessionMinutes: 180

    readonly property string displaySettings: JSON.stringify({
        showDate: preferences.showDate,
        showWeather: preferences.showWeather,
        showBattery: preferences.showBattery,
        batteryAlertThreshold: preferences.batteryAlertThreshold,
        focusMinutes: preferences.focusMinutes,
        focusChimeEnabled: preferences.focusChimeEnabled,
        backgroundOpacity: preferences.backgroundOpacity,
        homeThemeMode: preferences.homeThemeMode,
        timeFormat: preferences.timeFormat,
        temperatureUnit: preferences.temperatureUnit,
        spotifyFavorites: preferences.spotifyFavorites,
        quickAppIds: preferences.quickAppIds,
        notificationsEnabled: preferences.notificationsEnabled
    }, null, 4) + "\n"
    readonly property string cityKey: manualLocation
        ? manualLocation.latitude + "," + manualLocation.longitude : ""
    readonly property bool settingsChanged: openingDisplaySettings !== ""
        && (displaySettings !== openingDisplaySettings || cityKey !== openingCityKey)

    readonly property var manualLocation: {
        try {
            const place = JSON.parse(cityPreference.selection || "null")
            return place?.city && Number.isFinite(place.latitude) && Math.abs(place.latitude) <= 90
                && Number.isFinite(place.longitude) && Math.abs(place.longitude) <= 180 ? place : null
        } catch (error) {
            return null
        }
    }

    onWindowBehindChanged: {
        edgeDelay.stop()
        edgeClose.stop()
        if (alarmClock.ringing || alarmEditorOpen) {
            edgeRevealed = windowBehind
            return
        }

        if (windowBehind) {
            expandDelay.stop()
            collapseDelay.stop()
            if (expanded && (bodyHover.hovered || homeFace.appFolder.launchHovered
                    || settingsPage.editing || todoPage.editing)) {
                edgeRevealed = true
            } else {
                edgeRevealed = false
                expanded = false
            }
        } else {
            edgeRevealed = false
            if (expanded && !bodyHover.hovered && !homeFace.appFolder.launchHovered)
                collapseDelay.restart()
        }
    }

    onAlarmEditorOpenChanged: {
        if (alarmEditorOpen) {
            collapseDelay.stop()
            edgeClose.stop()
        } else if (expanded && !alarmClock.ringing) {
            if (windowBehind)
                edgeRevealed = true
            if (!bodyHover.hovered && !edgeHover.hovered) {
                if (windowBehind) edgeClose.restart()
                else collapseDelay.restart()
            }
        }
    }

    onExpandedChanged: {
        if (expanded) {
            if (hasFocusSession && pill.progress <= 0.001)
                selectedTab = "focus"
            if (pill.progress <= 0.001 || openingDisplaySettings === "") {
                openingDisplaySettings = displaySettings
                openingCityKey = cityKey
            }
            savedDelay.stop()
            checkSavedAfterCollapse = false
            savedVisible = false
        } else {
            pill.tabScrollDirection = 0
            pill.scrollingList = false
            settingsPage.finishEditing()
            if (settingsChanged || writingDisplaySettings !== "" || cityWritePending)
                savedDelay.restart()
        }
    }

    onShowingIslandNoticeChanged: {
        if (alarmClock.ringing || showingIslandNotice || !expanded || bodyHover.hovered)
            return
        if (!windowBehind) {
            collapseDelay.restart()
        } else if (edgeRevealed && !edgeHover.hovered) {
            edgeClose.interval = 520
            edgeClose.restart()
        }
    }

    function openNotificationLink(url: string): void {
        if (/^https?:\/\//i.test(url))
            Quickshell.execDetached([
                decodeURIComponent(Qt.resolvedUrl("scripts/open-browser").toString().replace(/^file:\/\//, "")), url
            ])
    }

    function showControlNotice(kind: string, level: int, muted: bool, forceFeedback: bool): void {
        if (!canShowControlNotice)
            return
        const repeated = controlNoticeTimer.running && controlKind === kind
            && controlLevel === level && controlMuted === muted
        if (!repeated || forceFeedback) {
            controlKind = kind
            controlLevel = level
            controlMuted = muted
            if (kind === "volume")
                lastVolumeFeedbackAt = Date.now()
        }
        controlNoticeTimer.restart()
    }

    function checkOutputVolume(): void {
        const changed = volumeSink === previousVolumeSink && previousOutputPercent >= 0 && outputPercent >= 0
            && (outputMuted !== previousOutputMuted || outputPercent !== previousOutputPercent)
        if ((volumeSink !== previousVolumeSink || outputPercent < 0) && controlKind === "volume")
            controlNoticeTimer.stop()
        previousVolumeSink = volumeSink
        previousOutputPercent = outputPercent
        previousOutputMuted = outputMuted
        if (changed)
            showControlNotice("volume", outputPercent, outputMuted, false)
    }

    onVolumeAudioChanged: Qt.callLater(checkOutputVolume)
    onOutputPercentChanged: Qt.callLater(checkOutputVolume)
    onOutputMutedChanged: Qt.callLater(checkOutputVolume)
    onCanShowControlNoticeChanged: if (!canShowControlNotice) controlNoticeTimer.stop()

    PwObjectTracker {
        objects: root.volumeSink ? [root.volumeSink] : []
    }

    Timer { id: controlNoticeTimer; interval: 1450 }

    Process {
        running: true
        command: ["python3", "-u", decodeURIComponent(Qt.resolvedUrl("scripts/watch-backlight").toString().replace(/^file:\/\//, ""))]
        stdout: SplitParser {
            onRead: line => {
                const level = Number(line)
                if (line.trim() && Number.isInteger(level) && level >= 0 && level <= 100)
                    root.showControlNotice("brightness", level, false, false)
            }
        }
    }

    Services.NotificationInbox {
        id: appNotifications
        notificationsEnabled: preferences.notificationsEnabled
        ready: root.displayPreferencesLoaded
        held: appNoticeHover.hovered
        noticeVisible: pill.appNoticeProgress > 0
        onControlChanged: (control, level, muted, keyEvent) => {
            if (keyEvent && level !== null) {
                root.showControlNotice(control, level, control === "volume" && muted, true)
            } else if (control === "brightness" && level !== null)
                root.showControlNotice(control, level, false, false)
            else if (control === "volume" && root.outputPercent < 0) {
                if (level !== null)
                    root.fallbackVolumeLevel = level
                root.showControlNotice(control, root.fallbackVolumeLevel, muted, false)
            } else if (control === "volume" && level === root.outputPercent
                    && (level === 0 || level === 100) && Date.now() - root.lastVolumeFeedbackAt >= 80) {
                root.showControlNotice("volume", root.outputPercent, root.outputMuted, true)
            }
        }
        canPresent: !root.expanded && root.canShowControlNotice
            && !controlNoticeTimer.running && pill.controlNoticeProgress === 0
    }

    function batteryNoticeRelevant(kind: string): bool {
        if (!batteryNoticesEnabled)
            return false

        return kind === "charging" ? !UPower.onBattery
            : kind === "low" && UPower.onBattery
                && (!Number.isFinite(batteryLevel)
                    || Math.round(batteryLevel * 100) <= preferences.batteryAlertThreshold)
    }

    function presentBatteryNotice(): void {
        if (!canShowBatteryNotice || !pendingBatteryNotice)
            return

        const kind = pendingBatteryNotice
        pendingBatteryNotice = ""
        if (!batteryNoticeRelevant(kind))
            return

        batteryNoticePercent = Math.round(batteryLevel * 100)
        batteryNoticeKind = kind
        batteryNoticeMonitor = Hyprland.focusedMonitor?.name ?? ""
        batteryNoticeTimer.restart()
    }

    onCanShowBatteryNoticeChanged: {
        if (canShowBatteryNotice) {
            Qt.callLater(presentBatteryNotice)
        } else if (batteryNoticeTimer.running) {
            if (!pendingBatteryNotice && batteryNoticeApplies)
                pendingBatteryNotice = batteryNoticeKind
            batteryNoticeTimer.stop()
        }
    }

    onBatteryNoticesEnabledChanged: {
        if (!batteryNoticesEnabled)
            pendingBatteryNotice = ""
    }

    onBatteryNoticeAppliesChanged: {
        if (!batteryNoticeApplies)
            batteryNoticeTimer.stop()
    }

    onSettingsOpenChanged: {
        if (settingsOpen) {
            loginStartup.refresh()
        } else {
            settingsPage.finishEditing()
            if (opacitySaveDelay.running) {
                opacitySaveDelay.stop()
                saveDisplayPreferences()
            }
        }
    }

    function sessionMinutes(value: var, fallback: int): int {
        return Number.isInteger(value) && value >= 1 && value <= maxSessionMinutes ? value : fallback
    }

    function restoreDisplaySettings(contents: string): void {
        let saved
        try {
            saved = JSON.parse(contents)
        } catch (error) {
            saved = null
        }

        preferences.showDate = saved?.showDate !== false
        preferences.showWeather = saved?.showWeather !== false
        preferences.showBattery = saved?.showBattery !== false
        const threshold = saved?.batteryAlertThreshold
        preferences.batteryAlertThreshold = Number.isFinite(threshold)
            ? Math.max(1, Math.min(100, Math.round(threshold))) : 15
        preferences.focusMinutes = sessionMinutes(saved?.focusMinutes, 25)
        preferences.focusChimeEnabled = saved?.focusChimeEnabled !== false
        const format = saved?.timeFormat
        preferences.timeFormat = format === "12" || (format == null && saved?.use24Hour === false)
            ? "12" : "24"
        preferences.temperatureUnit = saved?.temperatureUnit === "F" ? "F" : "C"
        preferences.spotifyFavorites = Array.isArray(saved?.spotifyFavorites)
            ? saved.spotifyFavorites.filter(entry =>
                typeof entry?.title === "string" && entry.title.trim()
                && typeof entry?.uri === "string" && entry.uri && desktopSpotify.spotifyUri(entry.uri) === entry.uri).slice(0, 6)
            : []
        preferences.quickAppIds = Array.isArray(saved?.quickAppIds)
            ? [...new Set(saved.quickAppIds.filter(id => typeof id === "string" && id.trim()))].slice(0, quickAppLimit)
            : null
        // Carry over permission to show previews.
        preferences.notificationsEnabled = typeof saved?.notificationsEnabled === "boolean"
            ? saved.notificationsEnabled
            : saved?.notificationPreviews === true && appNotifications.hadEnabledCategory(saved?.notificationCategories)
        preferences.homeThemeMode = ["auto", "hover", "amoled"].includes(saved?.homeThemeMode)
            ? saved.homeThemeMode : "auto"
        const opacity = saved?.backgroundOpacity
        preferences.backgroundOpacity = Number.isFinite(opacity)
            ? Math.max(0, Math.min(100, Math.round(opacity))) : 100
    }

    function loadDisplayPreferences(contents: string): void {
        if (!displayPreferencesLoaded) {
            existingUser = contents.trim() !== ""
            restoreDisplaySettings(contents)
            savedDisplaySettings = displaySettings
            displayPreferencesLoaded = true
            if (focusChimePending) {
                focusChimePending = false
                playFocusChime()
            }
            if (expanded)
                openingDisplaySettings = displaySettings
        }
    }

    function saveDisplayPreferences(): void {
        if (!displayPreferencesLoaded || writingDisplaySettings !== "" || displaySettings === savedDisplaySettings)
            return

        writingDisplaySettings = displaySettings
        preferenceFile.setText(writingDisplaySettings)
    }

    function playFocusChime(): void {
        if (!displayPreferencesLoaded) {
            focusChimePending = true
        } else if (preferences.focusChimeEnabled && !focusChime.running) {
            focusChime.running = true
        }
    }

    function flushDisplaySave(): void {
        saveDisplayPreferences()
        finishSaveConfirmation()
    }

    function finishSaveConfirmation(): void {
        if (!checkSavedAfterCollapse || expanded || writingDisplaySettings !== ""
                || displaySettings !== savedDisplaySettings || cityWritePending)
            return

        checkSavedAfterCollapse = false
        if (settingsChanged) {
            savedVisible = true
            savedDuration.restart()
        }
    }

    function selectWeatherCity(place: var): void {
        if (!settingsOpen || !cityPreferenceReady || cityWritePending)
            return

        const selection = place === null ? "" : JSON.stringify({
            city: place.name,
            region: place.admin1 || place.country || "",
            latitude: place.latitude,
            longitude: place.longitude
        })
        if (selection === cityPreference.selection) {
            settingsPage.cityEditing = false
            return
        }

        previousCitySetting = cityPreference.selection
        citySaveFailed = false
        cityWritePending = true
        cityPreference.selection = selection
        cityFile.writeAdapter()
    }

    readonly property string fontFamily: clockFont.status === FontLoader.Ready ? "Nunito" : "Noto Sans"
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.ready && battery.isPresent
    readonly property bool batteryPluggedIn: hasBattery && !UPower.onBattery
    readonly property bool batteryCharging: batteryPluggedIn && battery.state === UPowerDeviceState.Charging
    readonly property real batteryLevel: {
        const level = hasBattery ? battery.percentage : NaN
        return Number.isFinite(level) && level >= 0 && level <= 1 ? level : NaN
    }
    readonly property string batteryStatus: {
        if (!hasBattery)
            return ""

        const pluggedIn = batteryPluggedIn
        const charging = batteryCharging
        if (pluggedIn && battery.state === UPowerDeviceState.FullyCharged)
            return "Full"

        const seconds = charging ? battery.timeToFull
            : !pluggedIn && battery.state === UPowerDeviceState.Discharging ? battery.timeToEmpty : 0
        if (!Number.isFinite(seconds) || seconds <= 0)
            return charging ? "Charging" : pluggedIn ? "Plugged in" : "Battery"

        const minutes = Math.max(1, Math.round(seconds / 60))
        const hours = Math.floor(minutes / 60)
        const remainder = minutes % 60
        const estimate = [hours ? hours + "h" : "", remainder ? remainder + "m" : ""].filter(Boolean).join(" ")
        return "~" + estimate + (charging ? " to full" : " left")
    }
    readonly property bool showBattery: preferences.showBattery && Number.isFinite(batteryLevel)

    IpcHandler {
        target: "preview"

        function track(): bool {
            if (!root.canPreviewTrack || alarmClock.ringing)
                return false
            root.updatePreviewDetails()
            const details = root.previewTrackDetails
            root.previewTrackDetails = {
                key: "preview:" + Date.now(),
                title: details.title || "SHARMEELI",
                artwork: details.artwork
            }
            trackPreviewTimer.restart()
            return true
        }

        function setMode(mode: string): bool {
            if (mode !== "compact" && mode !== "expanded")
                return false
            root.expanded = mode === "expanded"
            return true
        }

        function state(): string {
            if (!root.expanded)
                return "compact"
            return root.selectedTab === "clock" ? "expanded" : root.selectedTab
        }
    }

    IpcHandler {
        target: "welcome"

        function open(): bool { return root.openWelcome(true, false, "") }
        function tryInteractive(): bool { return root.openWelcome(true, true, "") }
        function tryStartup(): bool { return root.openWelcome(true, false, "prompt") }
        function tryFull(): bool { return root.openWelcome(true, false, "tour") }
        function dismiss(): void { root.dismissWelcome() }
    }

    FileView {
        id: welcomeFile
        path: root.welcomeState
        printErrors: false
        blockWrites: true
        onLoaded: {
            root.welcomeSeen = text().trim() === "seen"
            root.welcomeChecked = true
        }
        onLoadFailed: root.welcomeChecked = true
        onSaveFailed: error => console.warn("Couldn't save welcome state:", error)
    }

    FileView {
        path: Quickshell.statePath("welcome")
        printErrors: false
        onLoaded: {
            root.legacyWelcomeSeen = text().trim() === "seen"
            root.legacyWelcomeChecked = true
        }
        onLoadFailed: root.legacyWelcomeChecked = true
    }

    Timer {
        interval: 650
        running: root.displayPreferencesLoaded && root.welcomeChecked && root.legacyWelcomeChecked
            && !root.welcomeSeen && !root.welcomeOpen && welcomeWorkspaceQuery.phase === "" && !!root.islandScreen
        onTriggered: {
            if (root.existingUser || root.legacyWelcomeSeen)
                root.rememberWelcome()
            else
                root.openWelcome(false, false, "")
        }
    }

    Timer {
        id: welcomeWorkspaceWait
        interval: 250
        onTriggered: welcomeWorkspaceQuery.running = true
    }

    Process {
        id: welcomeWorkspaceQuery
        property string phase: ""
        command: ["hyprctl", "-j", "activeworkspace"]
        stdout: StdioCollector { id: activeWelcomeWorkspace }

        onExited: code => {
            let workspace = null
            try {
                if (code === 0)
                    workspace = JSON.parse(activeWelcomeWorkspace.text)
            } catch (error) {}

            if (phase === "enter" && workspace?.name && workspace.monitor === root.welcomeScreen?.name) {
                const existing = Hyprland.workspaces.values.map(item => item.id)
                let number = 90
                while (number === workspace.id || existing.includes(number))
                    number++
                root.previousWelcomeWorkspace = workspace.id > 0 ? String(workspace.id) : "name:" + workspace.name
                root.welcomeWorkspace = number
                phase = "confirm"
                root.focusWelcomeWorkspace(String(number))
                welcomeWorkspaceWait.restart()
                return
            }

            if (phase === "leave") {
                if (workspace?.id === root.welcomeWorkspace)
                    root.focusWelcomeWorkspace(root.previousWelcomeWorkspace)
                root.finishWelcome()
            } else {
                root.showWelcome()
            }
            phase = ""
        }
    }

    Services.LoginStartup {
        id: loginStartup
        onChangeFinished: success => welcomeTour.startupChangeFinished(success)
    }

    Pages.WelcomeTour {
        id: welcomeTour
        screen: Quickshell.screens.includes(root.welcomeScreen) ? root.welcomeScreen : root.islandScreen
        opened: root.welcomeOpen
        interactive: root.welcomeInteractive
        startupPreview: root.welcomeStartupPreview === "prompt"
        offerStartup: root.welcomeStartupPreview !== "" || (!root.welcomePreview && loginStartup.ready && loginStartup.available && !loginStartup.enabledAtLogin)
        startupBusy: root.welcomeStartupPreview === "" && loginStartup.busy
        startupError: root.welcomeStartupPreview !== "" ? "" : loginStartup.error
        islandTop: root.islandTop
        restingOffset: root.restingOffset
        restingWidth: root.restingWidth
        restingHeight: root.restingHeight
        expandedWidth: root.expandedWidth
        expandedHeight: root.expandedHeight
        compactText: focus.inSession ? focus.displayTime : clock.digits
        homeTime: clock.digits
        homePeriod: clock.use24Hour ? "" : clock.dayPeriod
        panelOpacity: root.effectiveBackgroundOpacity
        homeDate: preferences.showDate ? clock.dateLabel : ""
        fontFamily: root.fontFamily
        compactFontFamily: compactClockFont.status === FontLoader.Ready ? "Inter" : root.fontFamily
        onStartupAccepted: {
            if (root.welcomeStartupPreview !== "")
                startupChangeFinished(true)
            else
                loginStartup.setEnabled(true)
        }
        onDismissed: completed => {
            if (completed) {
                root.expanded = false
                root.selectedTab = "clock"
            }
            root.dismissWelcome()
        }
    }

    QtObject {
        id: preferences

        property bool showDate: true
        property bool showWeather: true
        property bool showBattery: true
        property int batteryAlertThreshold: 15
        property int focusMinutes: 25
        property bool focusChimeEnabled: true
        property int backgroundOpacity: 100
        property string homeThemeMode: "auto"
        property string timeFormat: "24"
        property string temperatureUnit: "C"
        property var spotifyFavorites: []
        property var quickAppIds: null
        property bool notificationsEnabled: false
    }

    FileView {
        id: preferenceFile

        path: Quickshell.statePath("preferences.json")
        printErrors: false
        onLoaded: root.loadDisplayPreferences(text())
        onLoadFailed: root.loadDisplayPreferences("")
        onSaved: {
            root.displaySaveFailed = false
            root.savedDisplaySettings = root.writingDisplaySettings
            root.writingDisplaySettings = ""
            Qt.callLater(root.flushDisplaySave)
        }
        onSaveFailed: {
            root.displaySaveFailed = true
            const failed = root.writingDisplaySettings
            root.writingDisplaySettings = ""
            if (root.displaySettings === failed)
                root.restoreDisplaySettings(root.savedDisplaySettings)
            Qt.callLater(root.flushDisplaySave)
        }
    }

    FileView {
        id: cityFile

        path: Quickshell.statePath("weather-location.json")
        printErrors: false
        onLoaded: {
            if (root.expanded)
                root.openingCityKey = root.cityKey
            root.cityPreferenceReady = true
        }
        onLoadFailed: root.cityPreferenceReady = true
        onSaved: {
            root.cityWritePending = false
            settingsPage.cityEditing = false
            root.finishSaveConfirmation()
        }
        onSaveFailed: {
            cityPreference.selection = root.previousCitySetting
            root.cityWritePending = false
            root.citySaveFailed = true
            root.finishSaveConfirmation()
        }

        JsonAdapter {
            id: cityPreference
            property string selection: ""
        }
    }

    Timer {
        id: opacitySaveDelay
        interval: 180
        onTriggered: root.saveDisplayPreferences()
    }

    Timer {
        id: savedDelay
        interval: 365
        onTriggered: {
            root.checkSavedAfterCollapse = true
            root.finishSaveConfirmation()
        }
    }

    Timer {
        id: savedDuration
        interval: 1000
        onTriggered: root.savedVisible = false
    }

    Services.MicrophoneActivity { id: microphone }

    Services.SpotifyController {
        id: desktopSpotify

        artworkTargets: root.spotifyOnTab
            ? preferences.spotifyFavorites.slice(0, root.spotifyPlaylistLimit).map(entry => entry.uri) : []
        onPlaylistMetadataResolved: (uri, title, requested) => root.acceptSpotifyPlaylistMetadata(uri, title, requested)
    }

    property var installedQuickApps: []
    property var defaultQuickAppIds: []
    readonly property var quickAppIds: preferences.quickAppIds ?? defaultQuickAppIds
    property var homeApps: []
    readonly property var quickAppCatalog: installedQuickApps.filter(Boolean).map(app => ({
        id: app.id,
        name: app.name,
        genericName: app.genericName,
        keywords: app.keywords,
        iconUrl: Quickshell.iconPath(app.icon || "application-x-executable", true),
        available: true
    }))
    readonly property var selectedQuickApps: quickAppIds.map(id => quickAppCatalog.find(app => app.id === id)
        ?? {id, name: id, genericName: "", iconUrl: "", available: false})

    function sameQuickApps(first: var, second: var): bool {
        return first.length === second.length && first.every((entry, index) => entry === second[index])
    }

    function refreshSelectedHomeApps(): void {
        const selected = quickAppIds.map(id => installedQuickApps.find(app => app?.id === id)).filter(Boolean)
        if (!sameQuickApps(homeApps, selected))
            homeApps = selected
    }

    onInstalledQuickAppsChanged: refreshSelectedHomeApps()
    onQuickAppIdsChanged: refreshSelectedHomeApps()

    function refreshHomeApps(): void {
        const installed = DesktopEntries.applications.values.filter(app => app?.id && app.name
            && !app.noDisplay && !app.runInTerminal)
            .sort((a, b) => a.name.localeCompare(b.name) || a.id.localeCompare(b.id))
        if (!sameQuickApps(installedQuickApps, installed))
            installedQuickApps = installed
        const groups = [
            ["code", "com.visualstudio.code", "codium", "org.gnome.TextEditor", "org.kde.kate"],
            ["spotify-launcher", "spotify", "com.spotify.Client", "rhythmbox", "org.gnome.Rhythmbox3"],
            ["brave-browser", "firefox", "org.mozilla.firefox", "google-chrome", "chromium"],
            ["thunar", "org.gnome.Nautilus", "org.kde.dolphin", "org.lxde.pcmanfm-qt", "nemo"]
        ]
        const defaults = groups.map(group => group.map(id => DesktopEntries.byId(id))
            .find(entry => entry && !entry.noDisplay && !entry.runInTerminal)).filter(Boolean).map(app => app.id)
        if (!sameQuickApps(defaultQuickAppIds, defaults))
            defaultQuickAppIds = defaults
    }

    function addQuickApp(id: string): void {
        if (quickAppIds.length >= quickAppLimit || quickAppIds.includes(id)
                || !installedQuickApps.some(app => app?.id === id))
            return
        preferences.quickAppIds = quickAppIds.concat(id)
        saveDisplayPreferences()
    }

    function removeQuickApp(id: string): void {
        if (!quickAppIds.includes(id))
            return
        preferences.quickAppIds = quickAppIds.filter(appId => appId !== id)
        saveDisplayPreferences()
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() { root.refreshHomeApps() }
    }

    Component.onCompleted: {
        spotifyObservedPlaying = spotifyPlaying
        refreshHomeApps()
    }

    Services.CpuTemperature {
        id: cpu
        active: root.expanded && root.selectedTab === "clock"
    }

    Services.WeatherService {
        id: weather
        active: root.expanded && root.selectedTab === "clock" && root.cityPreferenceReady && preferences.showWeather
        detectLocation: root.cityPreferenceReady && !root.manualLocation
        manualLocation: root.manualLocation
        temperatureUnit: preferences.temperatureUnit
    }

    Services.RegionalClock {
        id: clock
        location: weather.automaticLocation
        format: preferences.timeFormat
    }

    Services.FocusTimer {
        id: focus
        focusMinutes: preferences.focusMinutes
        preciseDisplay: root.expanded && root.selectedTab === "focus" && !focusPage.alarmMode && !root.showingIslandNotice
        onCompleted: {
            root.completionMonitor = settingsPage.editing ? root.islandScreen?.name ?? "" : Hyprland.focusedMonitor?.name ?? ""
            root.completedMode = focus.mode
            focusNoticeTimer.restart()
            root.playFocusChime()
        }
    }

    Services.AlarmClock {
        id: alarmClock
        onRingingChanged: Qt.callLater(root.syncAlarmRing)
    }

    function syncAlarmRing(): void {
        if (alarmClock.ringing) {
            expandDelay.stop()
            collapseDelay.stop()
            edgeClose.stop()
            if (windowBehind)
                edgeRevealed = true
            root.spotifyViewOpen = false
            root.mediaSourcesOpen = false
            root.selectedTab = "focus"
            root.expanded = true
        } else {
            alarmSound.running = false
            if (!bodyHover.hovered && !edgeHover.hovered) {
                if (windowBehind && edgeRevealed) {
                    edgeClose.interval = 260
                    edgeClose.restart()
                } else {
                    collapseDelay.restart()
                }
            }
        }
    }

    Process {
        id: alarmSound
        readonly property string soundPath: decodeURIComponent(Qt.resolvedUrl("assets/audio/alarm-chime.ogg").toString().replace(/^file:\/\//, ""))
        readonly property real volume: 0.30
        command: ["sh", "-c", `
            [ -r "$1" ] || exit 0
            if command -v pw-play >/dev/null; then
                exec pw-play --media-role=Notification --volume="$2" "$1"
            fi
            if command -v paplay >/dev/null; then
                exec paplay --volume="$3" "$1"
            fi
        `, "islu-alarm", alarmSound.soundPath, String(alarmSound.volume), String(Math.round(alarmSound.volume * 65536))]
    }

    Timer {
        interval: 5000
        repeat: true
        triggeredOnStart: true
        running: alarmClock.ringing
        onTriggered: if (!alarmSound.running) alarmSound.running = true
    }

    Process {
        id: focusChime
        command: ["sh", "-c", `
            sound=/usr/share/sounds/freedesktop/stereo/complete.oga
            [ -r "$sound" ] || exit 0
            if command -v pw-play >/dev/null && pw-play --media-role=Notification --volume=0.4 "$sound"; then
                exit 0
            fi
            if command -v paplay >/dev/null; then
                exec paplay --volume=26214 "$sound"
            fi
        `]
    }

    Timer {
        id: focusNoticeTimer
        interval: 3800
    }

    Services.BatteryAlerts {
        enabled: root.batteryNoticesEnabled
        level: root.batteryLevel
        onBattery: UPower.onBattery
        threshold: preferences.batteryAlertThreshold

        onNotice: kind => {
            root.pendingBatteryNotice = kind
            root.presentBatteryNotice()
        }
    }

    Timer {
        id: batteryNoticeTimer
        interval: root.batteryNoticeKind === "low" ? 4200 : 2900
    }

    FontLoader {
        id: clockFont
        source: "assets/fonts/Nunito.ttf"
    }

    FontLoader {
        id: compactClockFont
        source: "assets/fonts/Inter.ttf"
    }

    Services.WindowCoverage {
        id: overlap

        screen: root.islandScreen
        footprint: screen
            ? Qt.rect(screen.x + (screen.width - root.restingWidth) / 2,
                screen.y + root.islandTop + root.restingOffset,
                root.restingWidth, root.restingHeight)
            : Qt.rect(0, 0, 0, 0)
    }

    Timer {
        id: edgeDelay

        interval: 175
        onTriggered: {
            if (root.windowBehind && edgeHover.hovered) {
                root.edgeRevealed = true
                root.expanded = true
            }
        }
    }

    Timer {
        id: edgeClose

        onTriggered: {
            if (root.windowBehind && !alarmClock.ringing && !root.alarmEditorOpen
                    && !root.showingIslandNotice && !edgeHover.hovered && !bodyHover.hovered && !homeFace.appFolder.launchHovered) {
                root.expanded = false
                root.edgeRevealed = false
            }
        }
    }

    PanelWindow {
        id: edgePanel
        anchors.top: true
        screen: root.islandScreen
        visible: !root.welcomeOpen && root.windowBehind && root.islandScreen !== null
        implicitWidth: 88
        implicitHeight: 6
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "islu-edge"
        // Keep the handle above fullscreen transitions.
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        property bool lightBackground: false
        property bool sampleKnown: false
        property string sampledScreen: ""

        Timer {
            interval: 1800
            repeat: true
            running: edgePanel.visible
            triggeredOnStart: true
            onTriggered: {
                if (!edgePanel.screen || edgeColorSample.running)
                    return
                const screen = edgePanel.screen
                edgePanel.sampledScreen = screen.name
                edgeColorSample.command = ["python3", decodeURIComponent(Qt.resolvedUrl("scripts/sample-edge-color").toString().replace(/^file:\/\//, "")),
                    String(Math.floor(screen.x + screen.width / 2 - 32)), String(Math.round(screen.y) + 4)]
                edgeColorSample.running = true
            }
        }

        Process {
            id: edgeColorSample
            stdout: StdioCollector { id: edgeColorResult }
            onExited: code => {
                if (code !== 0 || !edgePanel.visible || edgePanel.sampledScreen !== edgePanel.screen?.name)
                    return
                const raw = edgeColorResult.text.trim()
                const brightness = Number(raw)
                if (!raw || !Number.isFinite(brightness) || brightness < 0 || brightness > 255)
                    return
                if (!edgePanel.sampleKnown) {
                    edgePanel.lightBackground = brightness >= 128
                    edgePanel.sampleKnown = true
                } else if (brightness >= 142) {
                    edgePanel.lightBackground = true
                } else if (brightness <= 114) {
                    edgePanel.lightBackground = false
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1
            width: 26
            height: 2
            radius: height / 2
            property real hoverAmount: edgeHover.hovered ? 1 : 0
            color: edgePanel.lightBackground ? "#303035" : "#e1e1e5"
            opacity: 0.48 + 0.28 * hoverAmount
            antialiasing: true

            Behavior on hoverAmount { NumberAnimation { duration: 140 } }
            Behavior on color { ColorAnimation { duration: 170 } }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: 19
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -1
            width: 4
            height: width
            radius: width / 2
            color: root.microphoneColor
            visible: microphone.active && !root.edgeRevealed
        }

        HoverHandler {
            id: edgeHover

            onHoveredChanged: {
                if (hovered) {
                    edgeClose.stop()
                    if (!root.edgeRevealed)
                        edgeDelay.restart()
                } else {
                    edgeDelay.stop()
                    if (root.windowBehind && root.edgeRevealed && !bodyHover.hovered) {
                        // Allow time to cross the hover gap.
                        edgeClose.interval = 520
                        edgeClose.restart()
                    }
                }
            }
        }
    }

    PanelWindow {
        id: panel

        anchors.top: true
        implicitWidth: Math.ceil(Math.max(root.homeWidth + 2 * (homeFace.appFolder.sideGap + homeFace.appFolder.railWidth + 4),
            pill.settingsWidth + 15, pill.alarmEditorWidth + 15, pill.appWidthLimit + 15))
        implicitHeight: Math.ceil(Math.max(224, Math.max(pill.settingsHeight, pill.alarmEditorHeight) + 12 + root.microphoneFooterHeight))
            + completionOutline.gutter
        screen: root.islandTargetScreen
        visible: (!root.welcomeOpen || alarmClock.ringing) && root.islandTargetScreen !== null && pill.presentation > 0
        margins.top: root.islandTop - completionOutline.gutter
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "islu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: settingsPage.editing || todoPage.editing || root.spotifyOnTab
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        mask: Region {
            item: appNotifications.active || (root.islandInteractive && !root.showingIslandNotice) ? pill : null
            Region {
                item: homeFace.appFolder.opened && homeFace.appFolder.launchVisible
                    ? homeFace.appFolder.launchArea : null
            }

        }

        HyprlandFocusGrab {
            windows: [panel]
            active: settingsPage.editing || todoPage.editing
            onCleared: {
                settingsPage.finishEditing()
                todoPage.finishEditing()
            }
        }

        Item {
            id: pill

            property real presentation: root.islandInteractive || root.savedVisible || savedProgress > 0
                || root.showingIslandNotice || trackPreviewTimer.running || trackPreviewProgress > 0 ? 1 : 0
            property real progress: root.expanded ? 1 : 0
            property real focusNoticeProgress: root.focusNoticeVisible && !alarmClock.ringing ? 1 : 0
            property real batteryNoticeProgress: batteryNoticeTimer.running && !alarmClock.ringing ? 1 : 0
            readonly property real appWidthLimit: Math.max(0, Math.min(560, (panel.screen?.width ?? 584) - 24))
            readonly property var systemNoticeEvent: appNotifications.current?.systemNotice ?? null
            readonly property real appCompactWidth: Math.min(264, appWidthLimit)
            readonly property real appDetailWidth: Math.min(appWidthLimit,
                Math.max(appCompactWidth, systemNotice.detailWidth))
            readonly property real appCompactHeight: 54
            readonly property real appHeightLimit: Math.max(appCompactHeight,
                Math.min(168, Math.floor((panel.screen?.height ?? 720) * 0.28)))
            readonly property real appDetailHeight: Math.min(appHeightLimit, systemNotice.detailHeight)
            property real appDetailProgress: appNoticeProgress >= 0.9
                && appNotifications.held && appNotifications.current?.message ? 1 : 0
            property real appNoticeProgress: appNotifications.active && !alarmClock.ringing ? 1 : 0
            property real controlNoticeProgress: controlNoticeTimer.running && !alarmClock.ringing ? 1 : 0
            property real trackPreviewProgress: trackPreviewTimer.running && !alarmClock.ringing ? 1 : 0
            readonly property real clockProgress: tabsBlend.weights[0]
            readonly property real mediaProgress: tabsBlend.weights[1]
            readonly property real focusProgress: tabsBlend.weights[2]
            readonly property real todoProgress: tabsBlend.weights[3]
            readonly property real settingsProgress: tabsBlend.weights[4]
            readonly property real sharedTabSize: clockProgress + mediaProgress + focusProgress + todoProgress
            readonly property real mediaContentOffset: 14 * tabsBlend.offset(1)
            property real spotifyProgress: root.spotifyViewOpen && root.selectedTab === "media" ? 1 : 0
            property real sourceProgress: root.mediaSourcesOpen ? 1 : 0
            property real musicIdleProgress: root.musicIdle ? 1 : 0
            readonly property real mediaTabOpacity: mediaProgress * textProgress
            readonly property real mediaMainOpacity: mediaTabOpacity * (1 - spotifyProgress) * (1 - sourceProgress)

            Ui.TabBlend {
                id: tabsBlend
                count: root.availableTabs.length
                destination: root.availableTabs.indexOf(root.selectedTab)
                animated: pill.textProgress > 0
            }

            onMediaProgressChanged: {
                if (mediaProgress === 0 && root.selectedTab !== "media")
                    root.clearSpotifySelection()
            }

            onSettingsProgressChanged: {
                if (settingsProgress === 0 && !root.settingsOpen)
                    settingsPage.closeQuickApps()
            }

            property bool settingsReachedTopInGesture: false
            property int tabScrollDirection: 0
            property bool scrollingList: false
            property real tabScrollRemaining: tabScrollStart
            readonly property real tabScrollStart: 8
            readonly property real tabScrollStep: 42
            property real savedProgress: root.savedVisible && !alarmClock.ringing ? 1 : 0
            property real clockPresence: root.islandInteractive ? 1 : 0
            property real microphonePresence: microphone.active ? 1 : 0
            readonly property real settingsWidth: Math.min(460, (panel.screen?.width ?? 484) - 24)
            readonly property real settingsHeight: Math.min(436, (panel.screen?.height ?? 506) - 44
                - root.microphoneFooterHeight)
            readonly property real alarmEditorWidth: Math.min(432, (panel.screen?.width ?? 456) - 24)
            readonly property real alarmEditorHeight: Math.min(360, (panel.screen?.height ?? 430) - 44
                - root.microphoneFooterHeight)
            property real alarmEditorProgress: root.alarmEditorOpen ? 1 : 0
            readonly property real alarmRingWidth: 272
            readonly property real alarmRingHeight: 88
            property real alarmRingProgress: alarmClock.ringing ? 1 : 0
            readonly property real alarmRingSizeMix: alarmClock.ringing && progress < 0.98 ? 1 : alarmRingProgress
            readonly property real expandedPanelWidth: root.expandedWidth
                + (root.homeWidth - root.expandedWidth) * sharedTabSize
                + (alarmEditorWidth - root.homeWidth) * alarmEditorProgress * focusProgress
                + (settingsWidth - root.expandedWidth) * settingsProgress
            readonly property real expandedPanelHeight: root.expandedHeight
                + (root.homeHeight - root.expandedHeight) * sharedTabSize
                + (alarmEditorHeight - root.homeHeight) * alarmEditorProgress * focusProgress
                + (settingsHeight - root.expandedHeight) * settingsProgress

            Behavior on alarmEditorProgress {
                NumberAnimation { duration: 280; easing.type: Easing.InOutCubic }
            }
            Behavior on alarmRingProgress {
                NumberAnimation { duration: 240; easing.type: Easing.InOutCubic }
            }
            readonly property real textProgress: {
                const fraction = Math.max(0, Math.min(1, progress))
                return fraction * fraction * (3 - 2 * fraction)
            }
            readonly property real motion: Math.max(0, 4 * progress * (1 - progress))
            readonly property real batteryLayoutProgress: batteryNoticeProgress * (1 - focusNoticeProgress)
            readonly property real controlLayoutProgress: controlNoticeProgress
                * (1 - focusNoticeProgress - batteryLayoutProgress)
            readonly property real appLayoutProgress: appNoticeProgress
                * (1 - focusNoticeProgress - batteryLayoutProgress - controlLayoutProgress)
            readonly property real noticeProgress: focusNoticeProgress + batteryLayoutProgress
                + controlLayoutProgress + appLayoutProgress
            readonly property real layoutProgress: progress * (1 - noticeProgress)
            readonly property real savedLayoutProgress: savedProgress * (1 - textProgress) * (1 - noticeProgress)
            readonly property real trackLayoutProgress: trackPreviewProgress * (1 - textProgress)
                * (1 - noticeProgress) * (1 - savedProgress)
            readonly property real popupProgress: Math.min(1, noticeProgress + savedLayoutProgress + trackLayoutProgress)
            // Drop first when opening from hidden.
            readonly property real popupSeed: (1 - clockPresence) * Math.max(0, 1 - layoutProgress)
            readonly property real popupRemaining: 1 - popupProgress
            readonly property real popupWidthMix: popupProgress * (3 - 2 * popupProgress)
            readonly property real popupSpread: popupProgress * popupWidthMix
            readonly property real popupStretch: 52 * popupSeed * popupProgress * popupRemaining * popupRemaining
            // Fade text in once it fits.
            readonly property real appContent: popupContent((appLayoutProgress - 0.62) / 0.38)
            readonly property real microphoneFooter: root.microphoneFooterHeight * microphonePresence
                * Math.min(1, layoutProgress)

            function popupContent(position: real): real {
                const reveal = Math.max(0, Math.min(1, (position - 0.22) / 0.56))
                return reveal * reveal * (3 - 2 * reveal)
            }

            anchors.horizontalCenter: parent.horizontalCenter
            y: completionOutline.gutter + root.restingOffset * (1 - layoutProgress)
                - 10 * popupSeed * popupRemaining
            width: root.restingWidth + (expandedPanelWidth - root.restingWidth
                + (alarmRingWidth - expandedPanelWidth) * alarmRingSizeMix) * layoutProgress
                + popupWidthMix * (
                    (Math.max(172, completionBadge.implicitWidth + 12) - root.restingWidth) * focusNoticeProgress
                    + (Math.max(root.restingWidth, batteryBadge.implicitWidth + 52) - root.restingWidth) * batteryLayoutProgress
                    + (appCompactWidth + (appDetailWidth - appCompactWidth) * appDetailProgress
                        - root.restingWidth) * appLayoutProgress
                    + (controlNotice.targetWidth - root.restingWidth) * controlLayoutProgress
                    + (trackPreview.targetWidth - root.restingWidth) * trackLayoutProgress
                    + 12 * savedLayoutProgress)
                - 132 * popupSeed * (1 - popupSpread)
            height: root.restingHeight + (expandedPanelHeight - root.restingHeight
                + (alarmRingHeight - expandedPanelHeight) * alarmRingSizeMix) * layoutProgress
                + (appCompactHeight - root.restingHeight
                    + (appDetailHeight - appCompactHeight) * appDetailProgress) * appLayoutProgress
                + 10 * (trackLayoutProgress + batteryLayoutProgress)
                + 6 * controlLayoutProgress + 4 * (focusNoticeProgress + savedLayoutProgress)
                + microphoneFooter - 23 * popupSeed * popupRemaining + popupStretch
            opacity: Math.min(presentation, Math.max(clockPresence, Math.min(1, 3 * popupProgress)))
            readonly property real radius: Math.min(width / 2, height / 2,
                20 + (8 - 4 * settingsProgress) * layoutProgress
                    + 6 * (trackLayoutProgress + batteryLayoutProgress)
                    + (appCompactHeight / 2 - 20 + 2 * appDetailProgress) * appLayoutProgress)

            Behavior on presentation {
                NumberAnimation { duration: 155; easing.type: Easing.OutCubic }
            }

            Behavior on microphonePresence {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            Behavior on progress {
                NumberAnimation {
                    duration: 360
                    easing.type: Easing.OutCubic
                }
            }

            onProgressChanged: {
                if (progress !== 0 || root.expanded)
                    return

                root.spotifyViewOpen = false
                root.mediaSourcesOpen = false
                root.clearSpotifySelection()
                spotifyPanel.finishPin()
                root.selectedTab = root.hasFocusSession ? "focus" : "clock"
            }

            Behavior on spotifyProgress {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }

            Behavior on sourceProgress {
                NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
            }

            Behavior on musicIdleProgress {
                NumberAnimation { duration: 170; easing.type: Easing.InOutSine }
            }

            Ui.NoticeAnimation on focusNoticeProgress {}
            Ui.NoticeAnimation on batteryNoticeProgress {}
            Ui.NoticeAnimation on appNoticeProgress {}
            Ui.NoticeAnimation on controlNoticeProgress {}
            Ui.NoticeAnimation on trackPreviewProgress {}
            Ui.NoticeAnimation on savedProgress {}

            Behavior on appDetailProgress {
                NumberAnimation { duration: 230; easing.type: Easing.InOutCubic }
            }

            Behavior on clockPresence {
                NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
            }

            function scrollWheel(delta: real, phase: int, position: point): void {
                if (phase === Qt.ScrollBegin || phase === Qt.ScrollEnd) {
                    wheelGesture.stop()
                    tabScrollDirection = 0
                    scrollingList = false
                }
                if (delta === 0 || phase === Qt.ScrollEnd)
                    return

                if (!root.expanded) {
                    if (!expandDelay.running || phase === Qt.ScrollMomentum)
                        return
                    expandDelay.stop()
                    root.expanded = true
                }

                const fresh = !wheelGesture.running && phase !== Qt.ScrollMomentum
                if (fresh) {
                    tabScrollDirection = 0
                    scrollingList = false
                }
                wheelGesture.restart()

                const listPage = root.selectedTab === "todo" ? todoPage
                    : root.selectedTab === "focus" && focusPage.alarmMode ? focusPage : null
                if (listPage) {
                    const overList = listPage.containsScrollPoint(listPage.mapFromItem(pill, position))
                    if (overList || (scrollingList && phase !== Qt.NoScrollPhase)) {
                        scrollingList = true
                        listPage.scrollBy(-delta)
                        tabScrollDirection = 0
                        return
                    }
                    scrollingList = false
                }

                if (root.settingsOpen) {
                    if (settingsPage.quickAppsOpen) {
                        settingsPage.scrollBy(-2 * delta)
                        return
                    }
                    if (delta < 0 || !settingsPage.atTop) {
                        settingsPage.scrollBy(-2 * delta)
                        settingsReachedTopInGesture = delta > 0 && settingsPage.atTop
                    } else if (phase !== Qt.ScrollMomentum && (fresh || !settingsReachedTopInGesture)) {
                        const tabs = root.availableTabs
                        root.selectedTab = tabs[tabs.indexOf("settings") - 1]
                    }
                    return
                }

                const direction = delta > 0 ? -1 : 1
                if (direction !== tabScrollDirection) {
                    tabScrollDirection = direction
                    tabScrollRemaining = tabScrollStart
                }
                tabScrollRemaining -= Math.abs(delta)

                const tabs = root.availableTabs
                while (tabScrollRemaining <= 0) {
                    const nextTab = tabs[tabs.indexOf(root.selectedTab) + direction]
                    if (!nextTab || nextTab === "settings" || (nextTab === "todo" && todoPage.scrollLimit > 0)) {
                        tabScrollDirection = 0
                        if (nextTab === "settings") {
                            settingsReachedTopInGesture = false
                            settingsPage.resetScroll()
                        }
                        if (nextTab)
                            root.selectedTab = nextTab
                        return
                    }
                    root.selectedTab = nextTab
                    tabScrollRemaining += tabScrollStep
                }
            }

            WheelHandler {
                id: tabWheel

                enabled: !alarmClock.ringing && !root.alarmEditorOpen && (root.expanded || expandDelay.running) && root.islandInteractive
                    && !root.spotifyOnTab && !root.mediaSourcesOpen && !root.showingIslandNotice
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                target: null

                onWheel: event => pill.scrollWheel(event.pixelDelta.y || event.angleDelta.y * pill.tabScrollStep / 120,
                    event.phase, tabWheel.point.position)
            }

            Timer {
                id: wheelGesture
                interval: 175
                onTriggered: pill.scrollingList = false
            }

            HoverHandler {
                id: bodyHover

                enabled: root.islandInteractive && !root.showingIslandNotice
                blocking: false
                onHoveredChanged: {
                    if (root.showingIslandNotice)
                        return
                    if (hovered) {
                        collapseDelay.stop()
                        edgeClose.stop()
                        if (!root.expanded)
                            expandDelay.restart()
                    } else {
                        expandDelay.stop()
                        if (root.windowBehind) {
                            if (root.edgeRevealed && !edgeHover.hovered) {
                                edgeClose.interval = root.settingsOpen ? 360 : 260
                                edgeClose.restart()
                            }
                        } else if (root.expanded) {
                            collapseDelay.restart()
                        }
                    }
                }
            }

            Connections {
                target: homeFace.appFolder
                function onLaunchHoveredChanged() {
                    if (homeFace.appFolder.launchHovered) {
                        collapseDelay.stop()
                        edgeClose.stop()
                    } else if (root.expanded && !bodyHover.hovered && !edgeHover.hovered) {
                        if (root.windowBehind)
                            edgeClose.restart()
                        else
                            collapseDelay.restart()
                    }
                }
            }

            Timer {
                id: expandDelay
                interval: 75
                onTriggered: if (bodyHover.hovered && root.islandInteractive && !root.showingIslandNotice)
                    root.expanded = true
            }

            Timer {
                id: collapseDelay
                interval: root.settingsOpen ? 360 : 160
                onTriggered: if (!alarmClock.ringing && !root.alarmEditorOpen && !root.showingIslandNotice
                        && !bodyHover.hovered && !edgeHover.hovered && !homeFace.appFolder.launchHovered)
                    root.expanded = false
            }

            Ui.IslandSurface {
                anchors.fill: parent
                panelOpacity: root.effectiveBackgroundOpacity
                cornerRadius: pill.radius
                expansion: pill.textProgress
                motion: pill.motion
                idleTint: (1 - pill.popupProgress)
                    * (preferences.homeThemeMode === "amoled" ? 1 : 1 - pill.textProgress)
                idleTheme: root.idleHomeTheme
            }

            Item {
                anchors.fill: parent
                anchors.bottomMargin: pill.microphoneFooter
                clip: !homeFace.appFolder.launchVisible
                opacity: 1 - pill.noticeProgress
                visible: opacity > 0

                // Keep the charcoal surface steady as the content crossfades.
                Rectangle {
                    anchors.fill: parent
                    radius: pill.radius
                    color: Qt.rgba(0.075, 0.070, 0.067, root.effectiveBackgroundOpacity)
                    opacity: (pill.focusProgress + pill.mediaProgress + pill.todoProgress + pill.settingsProgress) * pill.textProgress
                    visible: opacity > 0
                }

                Item {
                    width: parent.width
                    height: parent.height
                    opacity: (1 - pill.savedProgress) * pill.clockPresence
                        * (1 - Math.min(1, pill.trackPreviewProgress / 0.46))
                    visible: opacity > 0

                    Ui.HomeFace {
                        id: homeFace
                        contentOffset: -14 * (1 - pill.clockProgress)
                        folderEnabled: root.expanded && root.selectedTab === "clock" && !root.showingIslandNotice
                        quickApps: root.homeApps
                        cpuTemperature: cpu.celsius
                        homeTheme: root.expandedHomeTheme
                        surfaceRadius: Math.min(pill.radius, width / 2, height / 2)
                        weatherCondition: weather.condition
                        weatherCode: weather.code
                        weatherDaylight: weather.daylight
                        anchors.fill: parent
                        fontFamily: root.fontFamily
                        compactFontFamily: compactClockFont.status === FontLoader.Ready ? "Inter" : root.fontFamily
                        compactTime: focus.inSession ? focus.displayTime : clock.digits
                        compactCountdown: focus.inSession
                        compactColor: !focus.inSession ? "#f3f3f7"
                            : focus.phase === "paused" ? "#aaa6b3"
                            : "#ded6f6"
                        time: clock.digits
                        dayPeriod: clock.use24Hour ? "" : clock.dayPeriod
                        date: clock.dateLabel
                        expansion: pill.textProgress
                        detailsOpacity: pill.clockProgress
                        panelOpacity: root.effectiveBackgroundOpacity
                        savedProgress: pill.savedProgress
                        showDate: preferences.showDate
                        showWeather: preferences.showWeather
                        temperature: weather.temperatureLabel
                        hasTemperature: weather.hasTemperature
                        showBattery: root.showBattery
                        batteryLevel: root.batteryLevel
                        batteryStatus: root.batteryStatus
                        batteryPluggedIn: root.batteryPluggedIn
                        batteryCharging: root.batteryCharging
                    }
                }

                Ui.NowPlayingPreview {
                    id: trackPreview

                    anchors.fill: parent
                    opacity: pill.popupContent(pill.trackPreviewProgress)
                        * (1 - pill.textProgress) * (1 - pill.savedProgress)
                    visible: opacity > 0
                    reveal: Math.max(0, (pill.trackPreviewProgress - 0.40) / 0.60)
                    introReady: trackPreviewTimer.running && pill.trackLayoutProgress >= 0.78
                        && pill.opacity >= 0.9
                    title: root.previewTrackDetails?.title ?? ""
                    trackKey: root.previewTrackDetails?.key ?? ""
                    artwork: trackPreviewTimer.running || pill.trackPreviewProgress > 0
                        ? root.previewTrackDetails?.artwork ?? "" : ""
                    fontFamily: root.fontFamily
                    accent: root.previewPlayer === root.mediaPlayer ? mediaPage.accent : "#b6accd"
                    cornerRadius: pill.radius
                    backgroundOpacity: root.effectiveBackgroundOpacity
                }

                Pages.MediaPage {
                    id: mediaPage

                    x: pill.mediaContentOffset
                    width: parent.width
                    height: parent.height
                    opacity: pill.mediaMainOpacity * (1 - pill.musicIdleProgress)
                    visible: opacity > 0
                    enabled: !root.musicIdle && visible && root.selectedTab === "media" && root.expanded
                        && !root.spotifyOnTab && !root.mediaSourcesOpen
                    player: root.spotifyStandbyTrack ? null
                        : root.showSpotifyLibraryPlayback ? desktopSpotify.player : root.mediaPlayer
                    volumeService: player && player === root.mediaPlayer ? root.selectedMediaVolume : null
                    advertisement: !!player && player === desktopSpotify.player && desktopSpotify.adPlaying
                    rememberedTrack: advertisement ? null : root.spotifyStandbyTrack
                        ?? (root.retainSpotifyPlayback || (player && player === desktopSpotify.player)
                            ? desktopSpotify.lastTrack : null)
                    emptyTitle: root.showSpotifyLibraryPlayback || desktopSpotify.player ? "Spotify" : "Open Spotify to play"
                    canReplay: !!root.spotifyStandbyTrack || (root.retainSpotifyPlayback && !player
                        && !!desktopSpotify.lastTrack && !root.showSpotifyLibraryPlayback)
                    keepPausedControls: root.spotifyPauseGraceActive
                        && (root.retainSpotifyPlayback || (!!player && player === desktopSpotify.player))
                    playbackStalled: !!player && player === desktopSpotify.player && desktopSpotify.adStalled
                    retryingPlayback: !!player && player === desktopSpotify.player && desktopSpotify.adRecoveryPending
                    playbackHint: advertisement ? (retryingPlayback ? "Resuming Spotify…"
                        : playbackStalled ? "Playback stalled · Tap to retry"
                        : player?.isPlaying ? "Spotify ad playing" : "Spotify ad paused")
                        : canReplay ? (desktopSpotify.pendingReplay
                            ? "Starting Spotify… · Tap to cancel" : desktopSpotify.launchError)
                        : root.showSpotifyLibraryPlayback ? desktopSpotify.favoriteStatus || "Starting Spotify…" : ""
                    onReplayRequested: root.playSpotifyStandby()
                    onRecoverPlaybackRequested: desktopSpotify.recoverStalledAd()
                    fontFamily: root.fontFamily
                    backgroundOpacity: root.effectiveBackgroundOpacity
                    backdropOffset: -x
                    cornerRadius: pill.radius
                    shortcutTextInset: libraryShortcut.visible ? width + x - libraryShortcut.x + 6
                        : sourceShortcut.visible ? width + x - sourceShortcut.x + 6 : 0
                    shortcutHovered: !!root.mediaPlayer && (spotifyHover.hovered || sourceHover.hovered)
                }

                Ui.FlowMusicIdle {
                    id: flowMusicIdle
                    contentOffset: pill.mediaContentOffset
                    anchors.fill: parent
                    radius: pill.radius
                    panelOpacity: 0
                    opacity: pill.mediaMainOpacity * pill.musicIdleProgress
                    visible: opacity > 0
                    enabled: root.musicIdle && visible && root.expanded && root.selectedTab === "media"
                        && root.displayPreferencesLoaded && !root.spotifyOnTab && !root.mediaSourcesOpen
                    onOpenRequested: root.tapSpotifyShortcut()
                }

                Rectangle {
                    id: libraryShortcut

                    x: root.hasMediaSourceChoices
                        ? sourceShortcut.x - width - 6 : mediaPage.x + parent.width - width - 15
                    y: 10
                    width: 32
                    height: width
                    radius: 10
                    color: spotifyTap.pressed ? "#57302f35" : spotifyHover.hovered ? "#38ffffff" : "#21ffffff"
                    Behavior on color { ColorAnimation { duration: 120 } }
                    opacity: mediaPage.opacity * mediaPage.reveal
                    visible: opacity > 0 && (!!root.spotifyStandbyTrack
                        || (root.mediaPlayer === desktopSpotify.player && mediaPage.playing))
                    enabled: visible && opacity > 0.25 && root.expanded && root.selectedTab === "media"
                        && !root.spotifyOnTab && !root.mediaSourcesOpen
                    Accessible.role: Accessible.Button
                    Accessible.name: "Open Spotify library"
                    Accessible.onPressAction: root.spotifyViewOpen = true

                    HoverHandler { id: spotifyHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        id: spotifyTap
                        onTapped: root.spotifyViewOpen = true
                    }

                    Shape {
                        id: headphonesGlyph

                        anchors.centerIn: parent
                        width: 22
                        height: width
                        preferredRendererType: Shape.CurveRenderer
                        readonly property color ink: spotifyHover.hovered ? "#ffffff" : "#e9e6ef"

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: headphonesGlyph.ink
                            strokeWidth: 1.65
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg {
                                path: "M3.75 14 V10.5 A7.25 7.25 0 0 1 18.25 10.5 V14"
                            }
                        }

                        ShapePath {
                            fillColor: headphonesGlyph.ink
                            strokeColor: "transparent"
                            PathSvg {
                                path: "M5 11.75 A2.5 2.5 0 0 1 7.5 14.25 V16.5 A2.5 2.5 0 0 1 2.5 16.5 V14.25 A2.5 2.5 0 0 1 5 11.75 Z M17 11.75 A2.5 2.5 0 0 1 19.5 14.25 V16.5 A2.5 2.5 0 0 1 14.5 16.5 V14.25 A2.5 2.5 0 0 1 17 11.75 Z"
                            }
                        }
                    }
                }

                Rectangle {
                    id: sourceShortcut

                    x: mediaPage.x + parent.width - width - 19
                    y: 11
                    z: 1
                    width: 24
                    height: width
                    radius: 8
                    color: sourceHover.hovered ? "#34303d" : root.mediaSourcesOpen ? "#292531" : "#232129"
                    opacity: Math.max(mediaPage.opacity * mediaPage.reveal,
                        pill.mediaTabOpacity * (1 - pill.spotifyProgress) * pill.sourceProgress)
                    visible: !root.musicIdle && root.hasMediaSourceChoices && opacity > 0
                    enabled: visible && opacity > 0.25 && root.expanded
                        && root.selectedTab === "media" && !root.spotifyOnTab
                    Accessible.role: Accessible.Button
                    Accessible.name: root.mediaSourcesOpen ? "Close media sources" : "Choose media source"
                    Accessible.onPressAction: root.mediaSourcesOpen = !root.mediaSourcesOpen

                    HoverHandler { id: sourceHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.mediaSourcesOpen = !root.mediaSourcesOpen }

                    Shape {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: "#d7d0e4"
                            strokeWidth: 1.25
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg { path: "M3 5.2 H12.7 M10.3 2.8 L12.7 5.2 L10.3 7.6 M13 10.8 H3.3 M5.7 8.4 L3.3 10.8 L5.7 13.2" }
                        }
                    }
                }

                Pages.MediaSourcePicker {
                    anchors.fill: parent
                    opacity: pill.mediaTabOpacity * (1 - pill.spotifyProgress) * pill.sourceProgress
                    visible: opacity > 0
                    enabled: root.mediaSourcesOpen && root.expanded && root.selectedTab === "media"
                    sources: root.mediaSourceChoices
                    selectedName: root.mediaPlayer?.dbusName ?? ""
                    selectedToken: root.selectedMediaVolume?.targetToken ?? ""
                    fontFamily: compactClockFont.status === FontLoader.Ready ? compactClockFont.name : root.fontFamily
                    onSourceSelected: (name, token) => root.chooseMediaSource(name, token)
                }

                Pages.SpotifyLibrary {
                    id: spotifyPanel

                    anchors.fill: parent
                    fontFamily: root.fontFamily
                    favorites: preferences.spotifyFavorites
                    playlistLimit: root.spotifyPlaylistLimit
                    favoriteStatus: desktopSpotify.favoriteStatus
                    artwork: desktopSpotify.artwork
                    opacity: pill.mediaTabOpacity * pill.spotifyProgress
                    visible: opacity > 0
                    enabled: root.spotifyOnTab
                    pinningFavorite: !!desktopSpotify.pendingPlaylistUri
                    onFavoritePinRequested: link => root.pinSpotifyFavorite(link)
                    onFavoritePinCancelled: desktopSpotify.pendingPlaylistUri = ""
                    onFavoritePlayRequested: uri => {
                        root.spotifyStandbyTrack = null
                        root.mediaSourceName = ""
                        root.mediaVideoToken = ""
                        root.beginIslandSpotifyPlayback()
                        desktopSpotify.playLibraryItem(uri)
                        root.spotifyViewOpen = false
                    }
                    onFavoriteRemoveRequested: uri => {
                        preferences.spotifyFavorites = preferences.spotifyFavorites.filter(entry => entry.uri !== uri)
                        root.saveDisplayPreferences()
                    }
                    onCloseRequested: root.spotifyViewOpen = false
                }

                Pages.FocusPage {
                    id: focusPage
                    x: 14 * tabsBlend.offset(2)
                    width: parent.width
                    height: parent.height
                    opacity: pill.focusProgress * pill.textProgress
                    visible: opacity > 0
                    enabled: root.selectedTab === "focus" && root.expanded && pill.textProgress > 0.8
                    session: focus
                    alarm: alarmClock
                    use24Hour: clock.use24Hour
                    fontFamily: compactClockFont.status === FontLoader.Ready ? compactClockFont.name : root.fontFamily
                    panelOpacity: 0
                }

                Pages.TasksPage {
                    id: todoPage

                    x: 24 * tabsBlend.offset(3)
                    width: parent.width
                    height: parent.height
                    opacity: pill.todoProgress * pill.textProgress
                    visible: opacity > 0
                    enabled: root.selectedTab === "todo" && root.expanded && !root.showingIslandNotice
                        && pill.textProgress > 0.8
                    fontFamily: compactClockFont.status === FontLoader.Ready ? compactClockFont.name : root.fontFamily

                }

                Pages.SettingsPage {
                    id: settingsPage

                    x: 24 * tabsBlend.offset(4)
                    width: parent.width
                    height: parent.height
                    opacity: pill.settingsProgress * pill.textProgress
                    visible: opacity > 0
                    enabled: root.settingsOpen && root.expanded && root.displayPreferencesLoaded
                    fontFamily: compactClockFont.status === FontLoader.Ready ? compactClockFont.name : root.fontFamily
                    showDate: preferences.showDate
                    showWeather: preferences.showWeather
                    showBattery: preferences.showBattery
                    batteryAlertThreshold: preferences.batteryAlertThreshold
                    focusMinutes: preferences.focusMinutes
                    focusChimeEnabled: preferences.focusChimeEnabled
                    maxSessionMinutes: root.maxSessionMinutes
                    backgroundOpacity: preferences.backgroundOpacity
                    effectiveBackgroundOpacity: root.effectiveBackgroundOpacity
                    homeThemeMode: preferences.homeThemeMode
                    clockFormat: preferences.timeFormat
                    temperatureUnit: preferences.temperatureUnit
                    currentCity: weather.location?.city || ""
                    manualCityLocation: root.manualLocation !== null
                    cityReady: root.cityPreferenceReady
                    citySaving: root.cityWritePending
                    citySaveFailed: root.citySaveFailed
                    displaySaveFailed: root.displaySaveFailed
                    notificationsEnabled: preferences.notificationsEnabled
                    startupVisible: true
                    startupAvailable: loginStartup.available
                    startupEnabled: loginStartup.enabledAtLogin
                    startupBusy: loginStartup.busy || !loginStartup.ready
                    startupError: loginStartup.error
                    quickAppsAvailable: true
                    selectedQuickApps: root.selectedQuickApps
                    quickAppCatalog: root.quickAppCatalog
                    quickAppLimit: root.quickAppLimit
                    onQuickAppAdded: id => root.addQuickApp(id)
                    onQuickAppRemoved: id => root.removeQuickApp(id)

                    onStartupToggled: enabled => loginStartup.setEnabled(enabled)
                    onNotificationsToggled: enabled => {
                        preferences.notificationsEnabled = enabled
                        root.saveDisplayPreferences()
                    }

                    onCitySelected: place => root.selectWeatherCity(place)
                    onCitySearchEdited: root.citySaveFailed = false

                    onHomeThemeModeSelected: mode => {
                        preferences.homeThemeMode = mode
                        root.saveDisplayPreferences()
                    }
                    onBackgroundOpacityMoved: percent => {
                        preferences.backgroundOpacity = percent
                        opacitySaveDelay.restart()
                    }
                    onBatteryAlertThresholdMoved: percent => {
                        preferences.batteryAlertThreshold = percent
                        opacitySaveDelay.restart()
                    }
                    onFocusMinutesChangedByUser: minutes => {
                        preferences.focusMinutes = minutes
                        root.saveDisplayPreferences()
                    }
                    onFocusChimeToggled: enabled => {
                        preferences.focusChimeEnabled = enabled
                        root.saveDisplayPreferences()
                    }
                    onDateToggled: shown => {
                        preferences.showDate = shown
                        root.saveDisplayPreferences()
                    }
                    onWeatherToggled: shown => {
                        preferences.showWeather = shown
                        root.saveDisplayPreferences()
                    }
                    onTimeFormatChanged: format => {
                        preferences.timeFormat = format
                        root.saveDisplayPreferences()
                    }
                    onTemperatureUnitSelected: unit => {
                        preferences.temperatureUnit = unit
                        root.saveDisplayPreferences()
                    }
                    onBatteryToggled: shown => {
                        preferences.showBattery = shown
                        root.saveDisplayPreferences()
                    }
                }

                Ui.SettingsSavedBadge {
                    anchors.centerIn: parent
                    active: root.savedVisible
                    anchors.verticalCenterOffset: -5 * (1 - pill.savedProgress)
                    opacity: pill.popupContent(pill.savedProgress)
                    visible: root.savedVisible || pill.savedProgress > 0
                    fontFamily: root.fontFamily
                    Accessible.name: "Saved"
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 13
                y: 9
                width: 5
                height: width
                radius: width / 2
                color: root.microphoneColor
                opacity: pill.microphonePresence * (1 - pill.textProgress) * (1 - pill.noticeProgress)
                visible: opacity > 0
                Accessible.name: "Microphone in use"
            }

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: parent.width - 44
                height: root.microphoneFooterHeight
                opacity: pill.microphonePresence * Math.max(0, (pill.textProgress - 0.6) / 0.4)
                    * (1 - pill.noticeProgress)
                visible: opacity > 0

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5
                        height: width
                        radius: width / 2
                        color: root.microphoneColor
                    }

                    Text {
                        width: Math.min(implicitWidth, parent.parent.width - 11)
                        text: microphone.active ? "Mic · " + microphone.appNames : ""
                        elide: Text.ElideRight
                        color: "#edcfad"
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        Accessible.name: "Microphone in use by " + microphone.appNames
                    }
                }
            }

            Ui.NoticeOutline {
                anchors.fill: parent
                anchors.margins: -gutter
                elapsed: trackPreview.elapsed
                cornerRadius: pill.radius
                accent: trackPreview.accent
                singleSweep: true
                opacity: 0.64 * pill.popupContent(pill.trackLayoutProgress)
                visible: opacity > 0
            }

            Ui.NoticeOutline {
                id: completionOutline

                anchors.fill: parent
                anchors.margins: -gutter
                elapsed: completionBadge.elapsed
                cornerRadius: pill.radius
                accent: completionBadge.accent
                singleSweep: completionBadge.isBreak
                visible: root.showingFocusNotice && opacity > 0
                opacity: pill.popupContent(pill.focusNoticeProgress)
            }

            Ui.NoticeOutline {
                anchors.fill: parent
                anchors.margins: -gutter
                elapsed: batteryBadge.elapsed
                cornerRadius: pill.radius
                accent: batteryBadge.accent
                singleSweep: true
                opacity: 0.62 * pill.popupContent(pill.batteryLayoutProgress)
                visible: opacity > 0
            }

            Ui.ControlNotice {
                id: controlNotice
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -4 * (1 - pill.controlLayoutProgress)
                width: Math.min(180, pill.width)
                height: Math.min(40, pill.height)
                kind: root.controlKind
                level: root.controlLevel
                muted: root.controlMuted
                fontFamily: root.fontFamily
                opacity: pill.popupContent(pill.controlLayoutProgress)
                visible: opacity > 0
            }

            HoverHandler {
                id: appNoticeHover
                enabled: appNotifications.active
            }

            Rectangle {
                anchors.fill: parent
                radius: pill.radius
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(0.95, 0.94, 1, 0.10 - 0.035 * pill.appLayoutProgress)
                opacity: pill.popupContent(pill.popupProgress) * root.effectiveBackgroundOpacity
                visible: opacity > 0
            }

            Ui.SystemNotice {
                id: systemNotice
                width: parent.width
                height: parent.height
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -4 * (1 - pill.appLayoutProgress)
                detail: (appNotice && appNotifications.currentGroup.length > 1
                    ? appNotifications.currentGroup.length + (email ? " emails · " : " messages · ") : "") + (pill.systemNoticeEvent?.name ?? "")
                    + (Number.isFinite(pill.systemNoticeEvent?.battery) ? " · " + pill.systemNoticeEvent.battery + "%" : "")
                heading: pill.systemNoticeEvent?.sender ?? pill.systemNoticeEvent?.heading ?? ""
                sourceLabel: appNotice && heading !== appNotifications.current?.source
                    ? appNotifications.current?.source ?? "" : ""
                iconUrl: appNotifications.current?.iconUrl ?? ""
                desktopIconUrl: appNotifications.current?.desktopIconUrl ?? ""
                expandedDetail: appNotice
                    ? appNotifications.currentGroup.map(entry => entry.message).join("\n\n") : detail
                expandedRichText: appNotice
                    ? appNotifications.currentGroup.map(entry => appNotifications.messageWithLinks(entry.message)).join("<br><br>") : ""
                onLinkActivated: url => root.openNotificationLink(url)
                location: pill.systemNoticeEvent?.location ?? ""
                expansion: pill.appDetailProgress
                compactWidth: pill.appCompactWidth
                expandedWidth: pill.appDetailWidth
                expandedHeight: pill.appDetailHeight
                kind: pill.systemNoticeEvent?.kind ?? "wifi"
                connected: pill.systemNoticeEvent?.connected ?? false
                fontFamily: compactClockFont.status === FontLoader.Ready ? compactClockFont.name : root.fontFamily
                panelOpacity: root.effectiveBackgroundOpacity
                opacity: pill.systemNoticeEvent ? pill.appContent : 0
                visible: opacity > 0
            }

            Ui.BatteryNotice {
                id: batteryBadge

                anchors.centerIn: parent
                anchors.verticalCenterOffset: -5 * (1 - pill.batteryLayoutProgress)
                active: batteryNoticeTimer.running
                displayDuration: batteryNoticeTimer.interval
                kind: root.batteryNoticeKind
                level: Math.max(0, root.batteryNoticePercent) / 100
                charging: root.battery?.state === UPowerDeviceState.Charging
                fontFamily: root.fontFamily
                opacity: pill.popupContent(pill.batteryLayoutProgress)
                visible: opacity > 0
            }

            Ui.FocusCompletionBadge {
                id: completionBadge

                anchors.centerIn: parent
                anchors.verticalCenterOffset: -5 * (1 - pill.focusNoticeProgress)
                active: root.focusNoticeVisible
                mode: root.completedMode
                label: root.completionLabel
                fontFamily: root.fontFamily
                opacity: pill.popupContent(pill.focusNoticeProgress)
                visible: root.showingFocusNotice
                Accessible.name: label
            }
        }
    }
}
