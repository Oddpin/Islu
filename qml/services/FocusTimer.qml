import QtQuick
import QtCore
import Quickshell
import Quickshell.Io

Scope {
    id: timer

    required property int focusMinutes
    property bool persistent: true
    property bool preciseDisplay: false

    property string mode: "focus"
    property string phase: "ready"
    property int sessionRemaining: 0
    property double sessionRemainingMs: 0
    property int sessionDuration: 0
    property double deadline: 0
    property double uptimeDeadline: 0
    property double elapsedMs: 0
    property double startedAt: 0
    property double uptimeStartedAt: NaN
    readonly property string bootId: boot.text().trim()

    readonly property bool countUp: mode === "timer"
    readonly property int configuredDuration: countUp ? 0 : focusMinutes * 60
    readonly property int duration: phase === "ready" ? configuredDuration : sessionDuration
    readonly property int remaining: phase === "ready" ? configuredDuration : sessionRemaining
    readonly property string displayTime: {
        const seconds = countUp ? Math.floor(elapsedMs / 1000) : remaining
        const minutes = Math.floor(seconds / 60)
        const hours = Math.floor(minutes / 60)
        const prefix = !countUp ? String(minutes) : hours > 0
            ? hours + ":" + String(minutes % 60).padStart(2, "0") : String(minutes).padStart(2, "0")
        return prefix + ":" + String(seconds % 60).padStart(2, "0")
    }
    readonly property string displayFraction: String(Math.floor(elapsedMs / 10) % 100).padStart(2, "0")
    readonly property bool running: phase === "running"
    readonly property bool inSession: running || phase === "paused"
    readonly property bool finished: phase === "done"
    readonly property string completionTitle: mode === "timer" ? "Timer complete" : "Focus complete"
    readonly property string nextAction: mode === "timer" ? "Restart timer" : "Start focus"
    readonly property real progress: duration > 0 ? 1 - remaining / duration : 0

    signal completed()

    function uptimeMs(): real {
        uptime.reload()
        return parseFloat(uptime.text()) * 1000
    }

    function save(): void {
        if (!persistent)
            return
        // setValue avoids delayed Settings writes.
        storage.setValue("session", JSON.stringify(countUp
            ? { mode, phase, elapsedMs, startedAt, uptimeStartedAt, bootId }
            : { mode, phase, remaining, remainingMs: sessionRemainingMs, deadline, duration, bootId, uptimeDeadline }))
        storage.sync()
    }

    function refresh(): void {
        if (!running)
            return

        const now = uptimeMs()
        if (countUp) {
            const elapsed = Number.isFinite(now) && Number.isFinite(uptimeStartedAt)
                ? now - uptimeStartedAt : Date.now() - startedAt
            elapsedMs = Math.max(elapsedMs, Math.round(elapsed))
            return
        }
        const left = uptimeDeadline > 0 && Number.isFinite(now) ? uptimeDeadline - now : deadline - Date.now()
        sessionRemainingMs = Math.max(0, Math.min(duration * 1000, left))
        sessionRemaining = Math.ceil(sessionRemainingMs / 1000)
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

        if (session?.mode === "break") {
            reset("focus")
            return
        }
        if (!session || !["focus", "timer"].includes(session.mode))
            return

        mode = session.mode
        if (countUp) {
            restoreCountUp(session)
            return
        }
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
            sessionRemainingMs = Number.isFinite(session.remainingMs) && session.remainingMs > 0
                ? Math.min(sessionDuration * 1000, session.remainingMs) : session.remaining * 1000
            sessionRemaining = Math.ceil(sessionRemainingMs / 1000)
            phase = "paused"
        } else if (session.phase === "done") {
            sessionRemaining = 0
            sessionRemainingMs = 0
            phase = "done"
        }
    }

    function restoreCountUp(saved: var): void {
        const now = Date.now()
        const uptime = uptimeMs()
        const sameBoot = bootId && saved.bootId === bootId && Number.isFinite(uptime)
        if (Number.isFinite(saved.elapsedMs) && saved.elapsedMs >= 0) {
            elapsedMs = saved.elapsedMs
            if (saved.phase === "running" && Number.isFinite(saved.startedAt)) {
                startedAt = saved.startedAt
                if (sameBoot && Number.isFinite(saved.uptimeStartedAt)) {
                    uptimeStartedAt = saved.uptimeStartedAt
                } else {
                    elapsedMs = Math.max(elapsedMs, now - startedAt)
                    uptimeStartedAt = uptime - elapsedMs
                }
                phase = "running"
                refresh()
            } else if (saved.phase === "paused") {
                phase = "paused"
            }
            return
        }

        // Carry elapsed time forward from the previous countdown Timer.
        if (saved.phase === "ready" || !Number.isFinite(saved.duration) || saved.duration <= 0)
            return
        const left = saved.phase === "running"
            ? (sameBoot && Number.isFinite(saved.uptimeDeadline) ? saved.uptimeDeadline - uptime : saved.deadline - now)
            : saved.remaining * 1000
        if (!Number.isFinite(left))
            return
        elapsedMs = Math.max(0, saved.duration * 1000 - Math.max(0, left))
        if (saved.phase === "running" && left > 0) {
            startedAt = now - elapsedMs
            uptimeStartedAt = uptime - elapsedMs
            phase = "running"
        } else {
            phase = "paused"
        }
        save()
    }

    function reset(newMode: string): void {
        if (!["focus", "timer"].includes(newMode))
            return

        mode = newMode
        deadline = 0
        elapsedMs = 0
        sessionRemainingMs = 0
        phase = "ready"
        save()
    }

    function primaryAction(): void {
        if (countUp) {
            if (running) {
                refresh()
                phase = "paused"
            } else {
                startedAt = Date.now() - elapsedMs
                uptimeStartedAt = uptimeMs() - elapsedMs
                phase = "running"
            }
            save()
            return
        }
        if (running) {
            refresh()
            if (finished)
                return
            deadline = 0
            phase = "paused"
        } else {
            if (phase !== "paused") {
                sessionDuration = configuredDuration
                sessionRemaining = sessionDuration
                sessionRemainingMs = sessionDuration * 1000
            }
            uptimeDeadline = uptimeMs() + sessionRemainingMs
            deadline = Date.now() + sessionRemainingMs
            phase = "running"
        }
        save()
    }

    onPreciseDisplayChanged: if (preciseDisplay && running && countUp) refresh()

    Component.onCompleted: if (persistent) restore()

    FileView { id: boot; path: "/proc/sys/kernel/random/boot_id"; blockLoading: true }
    FileView { id: uptime; path: "/proc/uptime"; blockAllReads: true; blockLoading: true }

    Settings {
        id: storage

        location: "file://" + Quickshell.statePath("focus.ini")
    }

    Timer {
        interval: timer.countUp && timer.preciseDisplay ? 33 : 500
        repeat: true
        running: timer.running
        onTriggered: timer.refresh()
    }
}
