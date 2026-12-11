import QtQuick
import QtCore
import Quickshell
import Quickshell.Io

Scope {
    id: timer

    required property int focusMinutes
    required property int breakMinutes
    property bool persistent: true

    property string mode: "focus"
    property string phase: "ready"
    property int sessionRemaining: 0
    property int sessionDuration: 0
    property double deadline: 0
    property double uptimeDeadline: 0
    readonly property string bootId: boot.text().trim()

    readonly property int configuredDuration: (mode === "focus" ? focusMinutes : breakMinutes) * 60
    readonly property int duration: phase === "ready" ? configuredDuration : sessionDuration
    readonly property int remaining: phase === "ready" ? configuredDuration : sessionRemaining
    readonly property string countdown: Math.floor(remaining / 60) + ":" + (remaining % 60).toString().padStart(2, "0")
    readonly property bool running: phase === "running"
    readonly property bool inSession: running || phase === "paused"
    readonly property bool finished: phase === "done"
    readonly property string completionTitle: mode === "focus" ? "Focus complete" : "Break complete"
    readonly property string nextAction: mode === "focus" ? "Start break" : "Start focus"
    readonly property real progress: 1 - remaining / duration

    signal completed()

    function uptimeMs(): real {
        uptime.reload()
        return parseFloat(uptime.text()) * 1000
    }

    function save(): void {
        if (!persistent)
            return
        // setValue avoids delayed Settings writes.
        storage.setValue("session", JSON.stringify({ mode, phase, remaining, deadline, duration, bootId, uptimeDeadline }))
        storage.sync()
    }

    function refresh(): void {
        if (!running)
            return

        const now = uptimeMs()
        const left = uptimeDeadline > 0 && Number.isFinite(now) ? uptimeDeadline - now : deadline - Date.now()
        sessionRemaining = Math.max(0, Math.min(duration, Math.ceil(left / 1000)))
        if (remaining === 0) {
            deadline = 0
            phase = "done"
            save()
            completed()
        }
    }

    function restore(): void {
        let session
        try {
            session = JSON.parse(storage.value("session", ""))
        } catch (error) {
            return
        }

        if (!session || !["focus", "break"].includes(session.mode))
            return

        mode = session.mode
        // Old sessions used a 5s timer.
        sessionDuration = Number.isInteger(session.duration) && session.duration > 0 ? session.duration : 5
        if (session.phase === "running" && Number.isFinite(session.deadline) && session.deadline > 0) {
            deadline = session.deadline
            const now = uptimeMs()
            const remainingMs = Math.max(0, Math.min(sessionDuration * 1000, deadline - Date.now()))
            uptimeDeadline = bootId && session.bootId === bootId && Number.isFinite(session.uptimeDeadline)
                && session.uptimeDeadline > 0 ? session.uptimeDeadline : now + remainingMs
            phase = "running"
            refresh()
        } else if (session.phase === "paused" && Number.isInteger(session.remaining)
                && session.remaining > 0 && session.remaining <= sessionDuration) {
            sessionRemaining = session.remaining
            phase = "paused"
        } else if (session.phase === "done") {
            sessionRemaining = 0
            phase = "done"
        }
    }

    function reset(newMode: string): void {
        if (newMode !== "focus" && newMode !== "break")
            return

        mode = newMode
        deadline = 0
        phase = "ready"
        save()
    }

    function primaryAction(): void {
        if (running) {
            refresh()
            if (finished)
                return
            deadline = 0
            phase = "paused"
        } else {
            if (finished)
                mode = mode === "focus" ? "break" : "focus"
            if (phase !== "paused") {
                sessionDuration = configuredDuration
                sessionRemaining = sessionDuration
            }
            uptimeDeadline = uptimeMs() + sessionRemaining * 1000
            deadline = Date.now() + sessionRemaining * 1000
            phase = "running"
        }
        save()
    }

    Component.onCompleted: if (persistent) restore()

    FileView { id: boot; path: "/proc/sys/kernel/random/boot_id"; blockLoading: true }
    FileView { id: uptime; path: "/proc/uptime"; blockAllReads: true; blockLoading: true }

    Settings {
        id: storage

        location: "file://" + Quickshell.statePath("focus.ini")
    }

    Timer {
        interval: 500
        repeat: true
        running: timer.running
        onTriggered: timer.refresh()
    }
}
