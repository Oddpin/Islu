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
    readonly property bool canOpen: !!player?.canControl && (player.supportedUriSchemes ?? []).includes("spotify")
    readonly property bool hasTrack: !!player?.canControl && (player.isPlaying || !!player.trackTitle.trim())
    readonly property string mediaUrl: String(player?.metadata?.["xesam:url"] || "")
    readonly property bool adPlaying: /^(?:spotify:ad:|https?:\/\/open\.spotify\.com\/(?:intl-[a-zA-Z-]+\/)?ad\/)/i.test(mediaUrl)
    readonly property string likedSongs: "spotify:collection:tracks"
    property bool libraryRequest: false
    function playLibraryItem(uri: string): void {
        libraryRequest = true
        pendingReplay = uri
        favoriteStatus = player ? "" : "Starting Spotify…"
        if (!player)
            backgroundLaunch.running = true
        tryReplay()
    }

    Process {
        id: likedPlayback
        onExited: code => desktop.favoriteStatus = code === 0 ? "" : "Couldn’t play Liked Songs. Check Spotify sign-in."
    }

    property string pendingReplay: ""
    property string launchError: ""
    function requestReplay(uri: string): void {
        if (pendingReplay === uri) {
            pendingReplay = ""
            return
        }
        libraryRequest = false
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
    onObservedTrackChanged: Qt.callLater(rememberTrack)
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
        player.openUri(uri)
        favoriteStatus = "Opening in Spotify…"
        playbackCheck.restart()
    }

    function cancelFavorite(): void {
        openedFavorite = ""
        favoriteStatus = ""
        playbackCheck.stop()
    }

    onPlayerChanged: {
        cancelFavorite()
        Qt.callLater(tryReplay)
    }

    function fetchArtwork(): void {
        if (coverLookup.running)
            return
        const target = artworkTargets.find(uri => !artwork[uri] && !attemptedCovers.includes(uri) && spotifyUri(uri))
        if (!target)
            return
        const parts = target.split(":")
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
            let cover = ""
            if (code === 0) {
                try {
                    const url = JSON.parse(coverResponse.text)?.thumbnail_url || ""
                    if (/^https:\/\/[a-z0-9.-]+\.(?:scdn\.co|spotifycdn\.com|spotifycdn\.net)\//i.test(url))
                        cover = url
                } catch (error) {
                }
            }
            if (cover) {
                const updated = Object.assign({}, desktop.artwork)
                updated[uri] = cover
                desktop.artwork = updated
            }
            Qt.callLater(desktop.fetchArtwork)
        }
    }

    Timer {
        id: playbackCheck
        interval: 1300
        onTriggered: {
            const track = desktop.currentTrackUri()
            const openingTrack = desktop.openedFavorite.startsWith("spotify:track:")
            const matched = openingTrack ? track === desktop.openedFavorite : track && track !== desktop.previousTrack
            if (matched && desktop.canResume && !desktop.player.isPlaying)
                desktop.player.play()
            desktop.favoriteStatus = matched ? "" : "If playback hasn’t started, open Spotify."
            desktop.openedFavorite = ""
        }
    }
}
