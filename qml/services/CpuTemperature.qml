import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: cpu

    required property bool active
    property real celsius: NaN

    onActiveChanged: if (active) sample.running = true
    Component.onCompleted: if (active) sample.running = true

    Timer {
        running: cpu.active
        interval: 5000
        repeat: true
        onTriggered: sample.running = true
    }

    Process {
        id: sample
        command: ["sh", "-c",
            `for sensor in /sys/class/hwmon/hwmon*; do
                read -r name 2>/dev/null < "$sensor/name" || continue
                case "$name" in
                    coretemp|k10temp|zenpower|cpu_thermal)
                        for input in "$sensor"/temp*_input; do
                            [ -r "$input" ] && cat "$input"
                        done;;
                esac
            done
            for zone in /sys/class/thermal/thermal_zone*; do
                read -r kind 2>/dev/null < "$zone/type" || continue
                case "$kind" in cpu-thermal|cpu_thermal|x86_pkg_temp|cpu[0-9]*) cat "$zone/temp";; esac
            done`]
        stdout: StdioCollector { id: output }
        onExited: {
            const values = output.text.trim().split(/\s+/).filter(value => value !== "").map(Number)
                .filter(value => Number.isFinite(value) && value >= -20000 && value <= 150000)
            cpu.celsius = values.length ? Math.round(Math.max(...values) / 1000) : NaN
        }
    }
}
