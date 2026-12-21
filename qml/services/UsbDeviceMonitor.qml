import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: monitor

    required property bool enabled
    signal deviceChanged(string name, bool connected)
    property var pending: ({})
    property var deviceNames: ({})

    function finishEvent(): void {
        const event = pending
        pending = ({})
        if (event.DEVTYPE !== "usb_device" || !event.DEVPATH
                || !["add", "remove"].includes(event.ACTION))
            return
        // Interfaces and root hubs are not newly attached peripherals.
        if (!/\/\d+-\d+(?:\.\d+)*$/.test(event.DEVPATH))
            return

        const connected = event.ACTION === "add"
        const model = event.ID_MODEL || event.ID_MODEL_FROM_DATABASE || ""
        const name = (model.replace(/_/g, " ").trim() || deviceNames[event.DEVPATH] || "USB device")
        if (connected) {
            if (deviceNames[event.DEVPATH] === name)
                return
            deviceNames[event.DEVPATH] = name
        } else {
            delete deviceNames[event.DEVPATH]
        }
        deviceChanged(name, connected)
    }

    function readLine(line: string): void {
        if (/^UDEV\s+\[/.test(line)) {
            finishEvent()
            return
        }
        if (!line.trim()) {
            finishEvent()
            return
        }
        const separator = line.indexOf("=")
        if (separator > 0)
            pending[line.slice(0, separator)] = line.slice(separator + 1)
    }

    onEnabledChanged: {
        if (enabled) {
            listener.running = true
        } else {
            retry.stop()
            listener.running = false
            pending = ({})
            deviceNames = ({})
        }
    }
    Component.onCompleted: if (enabled) listener.running = true

    Timer {
        id: retry
        interval: 5000
        onTriggered: if (monitor.enabled) listener.running = true
    }

    Process {
        id: listener
        command: ["stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=usb", "--property"]
        stdout: SplitParser {
            onRead: line => monitor.readLine(line)
        }
        onExited: if (monitor.enabled) retry.restart()
    }
}
