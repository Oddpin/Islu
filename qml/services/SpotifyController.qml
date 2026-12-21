import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Scope {
    id: desktop

    readonly property var player: Mpris.players.values.find(item =>
        /^org\.mpris\.MediaPlayer2\.(?:spotify|com\.spotify\.Client)(?:\.(?:instance)?\d+)?$/i.test(item.dbusName)) ?? null
    readonly property bool canResume: !!player?.canPlay
    readonly property bool playing: player?.isPlaying ?? false
    readonly property bool canOpen: !!player?.canControl && (player.supportedUriSchemes ?? []).includes("spotify")
    readonly property bool hasTrack: !!player?.canControl && (player.isPlaying || !!player.trackTitle.trim())
    readonly property string mediaUrl: String(player?.metadata?.["xesam:url"] || "")
    readonly property bool adPlaying: /^(?:spotify:ad:|https?:\/\/open\.spotify\.com\/(?:intl-[a-zA-Z-]+\/)?ad\/)/i.test(mediaUrl)
    property bool adStalled: false
    property bool adRecoveryTried: false
    readonly property bool adRecoveryPending: adRecovery.running
    property real lastAdPosition: -1
    property int adUnchangedSamples: 0
    property int adEndedSamples: 0

    function resetAdObservation(): void {
        lastAdPosition = -1
        adUnchangedSamples = 0
        adEndedSamples = 0
        adStalled = false
    }

    function observeAdPlayback(): void {
        if (!adPlaying || !playing || !player || !player.positionSupported) {
            resetAdObservation()
            return
        }
        player.positionChanged()
        const position = player.position
        const length = player.length
        if (!Number.isFinite(position))
            return
        adUnchangedSamples = lastAdPosition >= 0 && Math.abs(position - lastAdPosition) < 0.08
            ? adUnchangedSamples + 1 : 0
        lastAdPosition = position
        const atEnd = player.lengthSupported && Number.isFinite(length) && length > 0 && position >= length - 0.15
        adEndedSamples = atEnd ? adEndedSamples + 1 : 0
        adStalled = adEndedSamples >= 3 || adUnchangedSamples >= 6
        if (adEndedSamples >= 3 && !adRecoveryTried && !adRecoveryPending)
            recoverStalledAd()
    }

    function recoverStalledAd(): void {
        if (!player || !adPlaying || adRecovery.running || !player.canPlay)
            return
        adRecoveryTried = true
        adRecovery.targetPlayer = player
        adRecovery.targetUri = mediaUrl
        if (player.canPause)
            player.pause()
        adRecovery.restart()
    }

    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: desktop.adPlaying && desktop.playing
        onTriggered: desktop.observeAdPlayback()
    }

    Timer {
        id: adRecovery
        interval: 600
        property var targetPlayer: null
        property string targetUri: ""
        onTriggered: {
            if (desktop.player && desktop.player === targetPlayer && desktop.mediaUrl === targetUri && desktop.player.canPlay)
                desktop.player.play()
            targetPlayer = null
            targetUri = ""
        }
    }

    onMediaUrlChanged: {
        resetAdObservation()
        adRecoveryTried = false
        adRecovery.stop()
    }
    readonly property string likedSongs: "spotify:collection:tracks"
    property bool libraryRequest: false
    property string libraryTargetUri: ""
    readonly property bool libraryPlaybackActive: libraryRequest
        && (!!pendingReplay || (libraryTargetUri === likedSongs && likedPlayback.running) || !!favoriteStatus)
    function playLibraryItem(uri: string): void {
        cancelFavorite()
        libraryRequest = true
        libraryTargetUri = uri
        pendingReplay = uri
        favoriteStatus = player ? "" : "Starting Spotify…"
        if (!player)
            backgroundLaunch.running = true
        tryReplay()
    }

    Process {
        id: likedPlayback
        onExited: code => {
            if (desktop.libraryTargetUri === desktop.likedSongs)
                desktop.favoriteStatus = code === 0 ? "" : "Couldn’t play Liked Songs. Check Spotify sign-in."
        }
    }

    property string pendingReplay: ""
    property string launchError: ""
    function requestReplay(uri: string): void {
        if (pendingReplay === uri) {
            pendingReplay = ""
            return
        }
        cancelFavorite()
        libraryRequest = false
        libraryTargetUri = ""
        launchError = ""
        pendingReplay = spotifyUri(uri)
        if (pendingReplay && !player)
            backgroundLaunch.running = true
        tryReplay()
    }
    Process {
        id: backgroundLaunch
        command: ["python3", "-I", "-B",
            decodeURIComponent(Qt.resolvedUrl("../../spotify/background.py").toString().replace(/^file:\/\//, "")), "start"]
        onExited: code => {
            if (code !== 0 && desktop.pendingReplay) {
                desktop.pendingReplay = ""
                desktop.launchError = "Couldn’t start Spotify · Tap to retry"
                if (desktop.libraryRequest) desktop.favoriteStatus = desktop.launchError
            }
        }
    }
    function tryReplay(): void {
        if (!pendingReplay || !player)
            return
        if (pendingReplay === likedSongs && canOpen) {
            favoriteStatus = "Starting Liked Songs…"
            pendingReplay = ""
            if (!likedPlayback.running) {
                likedPlayback.command = ["python3", "-I", "-B",
                    decodeURIComponent(Qt.resolvedUrl("../../spotify/liked_songs.py").toString().replace(/^file:\/\//, "")), player.dbusName]
                likedPlayback.running = true
            }
        } else if (currentTrackUri() === pendingReplay && canResume) {
            pendingReplay = ""
            if (!player.isPlaying)
                player.play()
        } else if (canOpen) {
            const uri = pendingReplay
            pendingReplay = ""
            openFavorite(uri)
        }
    }
    Timer {
        interval: 60000
        running: desktop.pendingReplay !== ""
        onTriggered: {
            desktop.pendingReplay = ""
            desktop.launchError = "Spotify didn’t connect · Tap to retry"
            if (desktop.libraryRequest) desktop.favoriteStatus = desktop.launchError
        }
    }
    onCanOpenChanged: Qt.callLater(tryReplay)
    onCanResumeChanged: Qt.callLater(tryReplay)

    property string openedFavorite: ""
    property string previousTrack: ""
    property string favoriteStatus: ""
    property var artworkTargets: []
    property var artwork: ({})
    property var attemptedCovers: []
    property string pendingPlaylistUri: ""
    signal playlistMetadataResolved(string uri, string title, bool requested)

    readonly property var lastTrack: {
        try {
            const track = JSON.parse(history.track)
            return track?.title && spotifyUri(track?.uri ?? "").startsWith("spotify:track:") ? track : null
        } catch (error) {
            return null
        }
    }
    readonly property string observedTrack: {
        const title = player?.trackTitle?.trim()
        const uri = currentTrackUri()
        return title && uri.startsWith("spotify:track:") ? JSON.stringify({
            title: title, artist: player.trackArtist || "", art: String(player.trackArtUrl || ""), uri: uri
        }) : ""
    }
    function rememberTrack(): void {
        if (observedTrack && observedTrack !== history.track) {
            history.track = observedTrack
            history.setValue("track", observedTrack)
            history.sync()
        }
    }
    onObservedTrackChanged: {
        Qt.callLater(rememberTrack)
        finishPlayingFavorite()
    }
    onPlayingChanged: {
        if (!playing)
            resetAdObservation()
        finishPlayingFavorite()
    }
    Component.onCompleted: Qt.callLater(rememberTrack)

    Settings {
        id: history
        location: "file://" + Quickshell.statePath("spotify-last-track.ini")
        property string track: ""
    }

    function spotifyUri(link: string): string {
        const value = link.trim()
        const uri = /^spotify:(track|album|playlist):([A-Za-z0-9]{22})$/.exec(value)
        if (uri)
            return value
        const url = /^https:\/\/open\.spotify\.com\/(?:intl-[a-zA-Z-]+\/)?(track|album|playlist)\/([A-Za-z0-9]{22})\/?(?:[?#].*)?$/.exec(value)
        return url ? "spotify:" + url[1] + ":" + url[2] : ""
    }

    function openFavorite(uri: string): void {
        if (!canOpen || !spotifyUri(uri))
            return

        previousTrack = currentTrackUri()
        openedFavorite = uri
        favoriteStatus = "Opening in Spotify…"
        playbackCheck.restart()
        player.openUri(uri)
    }

    function favoriteTrackMatched(): bool {
        if (!openedFavorite)
            return false
        const track = currentTrackUri()
        return openedFavorite.startsWith("spotify:track:") ? track === openedFavorite
            : !!track && track !== previousTrack
    }

    function finishPlayingFavorite(): void {
        if (playing && favoriteTrackMatched())
            cancelFavorite()
    }

    function cancelFavorite(): void {
        openedFavorite = ""
        favoriteStatus = ""
        playbackCheck.stop()
    }

    onPlayerChanged: {
        resetAdObservation()
        adRecoveryTried = false
        adRecovery.stop()
        cancelFavorite()
        Qt.callLater(tryReplay)
    }

    function requestPlaylistMetadata(uri: string): void {
        if (pendingPlaylistUri || !uri.startsWith("spotify:playlist:") || spotifyUri(uri) !== uri)
            return
        pendingPlaylistUri = uri
        fetchArtwork()
    }

    function fetchArtwork(): void {
        if (coverLookup.running)
            return
        const target = pendingPlaylistUri
            || artworkTargets.find(uri => !artwork[uri] && !attemptedCovers.includes(uri) && spotifyUri(uri))
        if (!target)
            return
        const parts = target.split(":")
        if (!attemptedCovers.includes(target))
            attemptedCovers = attemptedCovers.concat(target)
        coverLookup.uri = target
        coverLookup.command = ["curl", "--fail", "--silent", "--max-time", "7", "--get",
            "--data-urlencode", "url=https://open.spotify.com/" + parts[1] + "/" + parts[2],
            "https://open.spotify.com/oembed"]
        coverLookup.running = true
    }

    onArtworkTargetsChanged: {
        attemptedCovers = attemptedCovers.filter(uri => artworkTargets.includes(uri))
        fetchArtwork()
    }

    function currentTrackUri(): string {
        return spotifyUri(mediaUrl)
    }

    Process {
        id: coverLookup
        property string uri: ""
        stdout: StdioCollector { id: coverResponse }
        onExited: code => {
            const completedUri = uri
            let cover = ""
            let title = ""
            if (code === 0) {
                try {
                    const metadata = JSON.parse(coverResponse.text)
                    const url = metadata?.thumbnail_url || ""
                    if (/^https:\/\/[a-z0-9.-]+\.(?:scdn\.co|spotifycdn\.com|spotifycdn\.net)\//i.test(url))
                        cover = url
                    if (typeof metadata?.title === "string")
                        title = metadata.title.trim()
                } catch (error) {
                }
            }
            if (cover) {
                const updated = Object.assign({}, desktop.artwork)
                updated[completedUri] = cover
                desktop.artwork = updated
            }
            const requested = desktop.pendingPlaylistUri === completedUri
            if (requested)
                desktop.pendingPlaylistUri = ""
            if (completedUri.startsWith("spotify:playlist:") && (requested || title))
                desktop.playlistMetadataResolved(completedUri, title, requested)
            Qt.callLater(desktop.fetchArtwork)
        }
    }

    Timer {
        id: playbackCheck
        interval: 1300
        onTriggered: {
            const matched = desktop.favoriteTrackMatched()
            if (matched && desktop.canResume && !desktop.player.isPlaying)
                desktop.player.play()
            desktop.favoriteStatus = matched ? "" : "If playback hasn’t started, open Spotify."
            desktop.openedFavorite = ""
        }
    }
}
