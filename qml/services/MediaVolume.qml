pragma ComponentBehavior: Bound

import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Item {
    id: volume

    required property var player
    property bool controlStreams: true
    property bool watchBrowser: true
    readonly property string bridgePath:
        decodeURIComponent(Qt.resolvedUrl("../../browser/volume-bridge").toString().replace(/^file:\/\//, ""))

    readonly property string busName: (player?.dbusName ?? "").replace(/^org\.mpris\.MediaPlayer2\./, "")
    readonly property string instance: busName.match(/\.instance(?:\d+|(?:_\d+)+)$/)?.[0] ?? ""
    readonly property string instancePid: instance.match(/\d+$/)?.[0] ?? ""
    readonly property string appKey: instance ? busName.slice(0, -instance.length) : busName.replace(/\.\d+$/, "")
    readonly property var browserNames: ["brave", "chrome", "googlechrome", "chromium", "edge",
        "msedge", "microsoftedge", "vivaldi", "opera", "firefox", "firefoxesr"]
    readonly property bool chromiumIdentity: appName(appKey) === "chromium"
    readonly property string processName: instancePid && browserProcess.loaded ? appName(browserProcess.text().trim()) : ""
    // Spotify can also appear as "chromium".
    readonly property bool browserPlayer: chromiumIdentity && processName
        ? browserNames.includes(processName)
        : [appKey, player?.desktopEntry, player?.identity].map(appName).some(name => browserNames.includes(name))
    readonly property bool nativeVolume: !browserPlayer && !chromiumIdentity
        && (player?.canControl ?? false) && (player?.volumeSupported ?? false)
    readonly property string browserDirectory: Quickshell.env("XDG_RUNTIME_DIR") + "/islu-browser/" + instancePid
    readonly property var browserItems: {
        const items = browserPlayer ? (browserState?.items ?? []) : []
        // Old extensions send titles without tab IDs.
        const activeTitles = new Set(items.filter(item => item.playing && !Number.isInteger(item.tabId)
            && /\s[-–—]\sYouTube$/i.test(item.title ?? "")).map(item => item.title))
        return items.filter(item => item.playing || Number.isInteger(item.tabId) || !activeTitles.has(item.title))
    }
    readonly property var browserTarget: browserItems.find(item => item.token === selectedBrowserToken)
        ?? browserItems.find(item => item.token === browserState?.preferred) ?? browserItems[0] ?? null
    readonly property string targetToken: browserTarget?.token ?? ""
    property string selectedBrowserToken: ""
    property var browserState: null
    property string browserStateText: ""
    property var pendingBrowserLevel: null
    readonly property var outputs: controlStreams
        ? Pipewire.nodes.values.filter(node => node.type === PwNodeType.AudioOutStream) : []
    readonly property var streams: {
        if (!appKey || nativeVolume)
            return []

        const names = [appKey, player?.desktopEntry, player?.identity].map(appName).filter(Boolean)
        const candidates = outputs.filter(node => {
            if (!node.ready || !node.audio)
                return false
            const props = node.properties
            if (instancePid && String(props["application.process.id"]) === instancePid)
                return true
            return !browserPlayer && [props["application.id"], props["application.name"],
                props["application.process.binary"], node.name].some(name => names.includes(appName(name)))
        })
        if (!chromiumIdentity || candidates.length <= 1)
            return candidates

        const sameProcess = candidates.filter(node => instancePid &&
            String(node.properties["application.process.id"]) === instancePid)
        if (sameProcess.length === 1)
            return sameProcess

        const pool = sameProcess.length ? sameProcess : candidates
        const title = String(player?.trackTitle ?? "").trim().toLowerCase()
        const titled = pool.filter(node => title &&
            String(node.properties["media.name"] ?? "").trim().toLowerCase() === title)
        return titled.length === 1 ? titled : []
    }
    readonly property bool available: browserPlayer ? targetToken !== "" : nativeVolume || streams.length > 0
    readonly property real level: browserPlayer ? (browserTarget?.muted ? 0 : (browserTarget?.volume ?? 0) / 100)
        : nativeVolume ? player.volume : (streams[0]?.audio.volume ?? 0)

    function appName(value: var): string {
        return String(value ?? "").toLowerCase().replace(/\.desktop$/, "")
            .split(".").pop().replace(/[^a-z0-9]/g, "")
            .replace(/(?:browser(?:stable)?|stable|bin)$/, "")
    }

    function setLevel(percent: int): void {
        if (!available)
            return

        if (browserPlayer) {
            pendingBrowserLevel = { pid: instancePid, token: targetToken, level: percent }
            sendBrowserLevel()
        } else if (nativeVolume) {
            player.volume = percent / 100
        } else {
            for (const node of streams)
                node.audio.volume = percent / 100
        }
    }

    function sendBrowserLevel(): void {
        if (setBrowserLevel.running || !pendingBrowserLevel)
            return
        const change = pendingBrowserLevel
        pendingBrowserLevel = null
        if (!browserPlayer || change.pid !== instancePid || change.token !== targetToken)
            return
        setBrowserLevel.command = [bridgePath, "set", change.pid, change.token, String(change.level)]
        setBrowserLevel.running = true
    }

    function toggleBrowserPlayback(): void {
        if (browserTarget?.canToggle && !toggleBrowser.running) {
            toggleBrowser.command = [bridgePath, "toggle", instancePid, targetToken]
            toggleBrowser.running = true
        }
    }

    function clearLegacyBrowserLevel(): void {
        if (!browserPlayer || !targetToken || streams.length !== 1)
            return
        const saved = Number(savedLevels.value(appKey, -1))
        const audio = streams[0].audio
        // Reset only the gain Islu saved.
        if (!Number.isFinite(saved) || saved < 0 || saved > 100 || Math.round(audio.volume * 100) !== saved)
            return
        savedLevels.setValue(appKey, -1)
        savedLevels.sync()
        audio.volume = 1
    }

    FileView {
        id: browserProcess

        path: volume.chromiumIdentity && volume.instancePid ? "/proc/" + volume.instancePid + "/comm" : ""
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: browserVolume

        path: volume.browserPlayer && volume.instancePid ? volume.browserDirectory + "/volume.json" : ""
        printErrors: false
        onLoaded: {
            const raw = text()
            if (raw === volume.browserStateText)
                return
            volume.browserStateText = raw
            try {
                volume.browserState = volume.browserPlayer ? JSON.parse(raw) : null
            } catch (error) {
                volume.browserState = null
            }
        }
        onLoadFailed: {
            volume.browserStateText = ""
            volume.browserState = null
        }
    }

    Timer {
        running: volume.watchBrowser && volume.browserPlayer && volume.instancePid !== ""
        repeat: true
        triggeredOnStart: true
        interval: 250
        onTriggered: browserVolume.reload()
    }

    Process {
        id: setBrowserLevel
        onExited: Qt.callLater(volume.sendBrowserLevel)
    }

    Process { id: toggleBrowser }

    onPlayerChanged: {
        browserStateText = ""
        browserState = null
    }
    onTargetTokenChanged: clearLegacyBrowserLevel()
    onStreamsChanged: clearLegacyBrowserLevel()

    Settings {
        id: savedLevels

        location: "file://" + Quickshell.statePath("media-volume.ini")
    }

    PwObjectTracker { objects: volume.outputs }
}
