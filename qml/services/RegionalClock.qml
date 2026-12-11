import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: clock

    required property var location
    required property string format

    readonly property var locale: Qt.locale()
    readonly property string zone: {
        const id = location?.timezone?.id ?? ""
        return /^(?:[A-Za-z0-9_+-]+\/)+[A-Za-z0-9_+-]+$/.test(id) ? id : ""
    }

    readonly property bool use24Hour: format !== "12"

    property var offsetZone: null
    property int offsetMinutes: 0
    property date currentTime: new Date()
    property bool wallWatcherReady: false
    readonly property int offset: zone === offsetZone
        ? offsetMinutes : -currentTime.getTimezoneOffset()
    readonly property date wallTime: new Date(currentTime.getTime() + offset * 60000)
    readonly property int hour: wallTime.getUTCHours()
    readonly property string digits: {
        const hours = use24Hour ? hour.toString().padStart(2, "0") : (hour % 12 || 12).toString()
        return hours + ":" + wallTime.getUTCMinutes().toString().padStart(2, "0")
    }
    readonly property string dayPeriod: hour < 12 ? "AM" : "PM"
    readonly property string dateLabel: new Date(wallTime.getUTCFullYear(), wallTime.getUTCMonth(),
        wallTime.getUTCDate(), 12).toLocaleDateString(locale, "ddd, d MMM")

    function sampleTime(refreshZone: bool): void {
        const now = new Date()
        if (Math.floor(now.getTime() / 60000) !== Math.floor(currentTime.getTime() / 60000)) {
            currentTime = now
            refreshZone = true
        }
        if (refreshZone)
            refreshOffset()
    }

    function refreshOffset(): void {
        if (lookup.running)
            return

        lookup.requestedZone = zone
        lookup.timestamp = Math.floor(currentTime.getTime() / 1000)
        // Read the timezone again on each tick.
        const timestamp = "@" + lookup.timestamp
        lookup.command = zone
            ? ["sh", "-c", 'file=/usr/share/zoneinfo/"$1"; [ -f "$file" ] && TZ=:"$file" exec date --date="$2" +%z',
                "islu-clock", zone, timestamp]
            : ["date", "--date=" + timestamp, "+%z"]
        lookup.running = true
    }

    onZoneChanged: Qt.callLater(refreshOffset)
    Component.onCompleted: sampleTime(true)

    Process {
        running: true
        command: ["python3", "-u",
            decodeURIComponent(Qt.resolvedUrl("../../scripts/watch-clock").toString().replace(/^file:\/\//, ""))]
        stdout: SplitParser {
            onRead: line => {
                if (line === "tick") {
                    clock.wallWatcherReady = true
                    clock.sampleTime(true)
                }
            }
        }
        onExited: clock.wallWatcherReady = false
    }

    // Fall back to polling without timerfd.
    Timer {
        interval: 1000
        running: !clock.wallWatcherReady
        repeat: true
        onTriggered: clock.sampleTime(false)
    }

    Process {
        id: lookup

        property string requestedZone: ""
        property real timestamp: 0

        stdout: StdioCollector { id: response }
        onExited: exitCode => {
            if (requestedZone !== clock.zone || timestamp !== Math.floor(clock.currentTime.getTime() / 1000)) {
                Qt.callLater(clock.refreshOffset)
                return
            }

            const value = response.text.trim()
            if (exitCode !== 0 || !/^[+-]\d{4}$/.test(value)) {
                clock.offsetZone = null
                return
            }
            clock.offsetMinutes = (value[0] === "-" ? -1 : 1)
                * (Number(value.slice(1, 3)) * 60 + Number(value.slice(3, 5)))
            clock.offsetZone = requestedZone
        }
    }
}
