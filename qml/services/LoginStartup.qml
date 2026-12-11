pragma ComponentBehavior: Bound

import QtQml
import Quickshell
import Quickshell.Io

Scope {
    id: startup

    property bool ready: false
    property bool available: false
    property bool enabledAtLogin: false
    property string error: ""
    readonly property bool busy: request.running || action !== "--status"
    readonly property string installer: decodeURIComponent(
        Qt.resolvedUrl("../../autostart/install").toString().replace(/^file:\/\//, ""))
    property string action: "--status"
    signal changeFinished(bool success)

    function refresh(): void {
        if (!request.running && !busy)
            request.running = true
    }

    function setEnabled(enabled: bool): void {
        if (!ready || request.running || busy || (enabled && !available))
            return

        error = ""
        action = enabled ? "--enable-only" : "--disable-only"
        request.running = true
    }

    Component.onCompleted: refresh()

    Process {
        id: request

        command: ["/usr/bin/env", "python3", startup.installer, startup.action]
        stdout: StdioCollector { id: result }

        onExited: code => {
            const action = startup.action
            let status = null
            if (code === 0) {
                try { status = JSON.parse(result.text) } catch (error) {}
            }

            if (status) {
                startup.available = status.available
                startup.enabledAtLogin = status.enabled
                startup.error = status.error
            }
            if (action === "--status") {
                if (!status) {
                    startup.available = false
                    startup.error = "Couldn’t check auto-start."
                }
                startup.ready = true
                return
            }

            const success = !!status && startup.enabledAtLogin === (action === "--enable-only")
            if (!success && !startup.error)
                startup.error = action === "--enable-only"
                    ? "Couldn’t enable auto-start." : "Couldn’t disable auto-start."
            startup.action = "--status"
            startup.changeFinished(success)
        }
    }
}
