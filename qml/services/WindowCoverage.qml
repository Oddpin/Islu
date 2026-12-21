import QtQuick
import Quickshell
import Quickshell.Hyprland

Scope {
    id: tracker

    required property var screen
    required property rect footprint

    readonly property var monitor: Hyprland.monitors.values.find(output => output.name === screen?.name)
    readonly property var visibleWindows: {
        if (!monitor)
            return []

        const workspace = monitor.activeWorkspace ?? monitor.lastIpcObject.activeWorkspace
        const special = monitor.lastIpcObject.specialWorkspace
        return Hyprland.toplevels.values.map(window => window?.lastIpcObject).filter(window =>
            window?.mapped && !window.hidden && window.monitor === monitor.id
                && (window.pinned || (workspace && window.workspace?.name === workspace.name)
                    || (special?.name && window.workspace?.name === special.name)))
    }
    readonly property bool fullscreen: visibleWindows.some(window => (window.fullscreen & 2) !== 0)
    readonly property bool covered: fullscreen || visibleWindows.some(window => {
        const [left, top] = window.at ?? []
        const [width, height] = window.size ?? []
        const bounds = footprint
        return width > 0 && height > 0
            && left < bounds.x + bounds.width && left + width > bounds.x
            && top < bounds.y + bounds.height && top + height > bounds.y
    })

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (/^(workspacev2?|activewindowv2?|openwindow|closewindow|movewindowv2?|fullscreen|changefloatingmode|pin|togglegroup|activespecialv2?|moveworkspacev2?|configreloaded)$/.test(event.name))
                eventRefresh.restart()

            if (/^(activespecialv2?|moveworkspacev2?|configreloaded)$/.test(event.name))
                Hyprland.refreshMonitors()
        }
    }

    Timer {
        id: eventRefresh
        interval: 35
        onTriggered: Hyprland.refreshToplevels()
    }

    Timer {
        // Poll for moves and resizes Hyprland misses.
        running: tracker.visibleWindows.length > 0
        interval: 700
        repeat: true
        onTriggered: Hyprland.refreshToplevels()
    }
}
