import QtQuick
import QtCore
import Quickshell

Scope {
    id: alarm

    property bool persistent: true
    property int nextId: 1
    property var activeAlarm: null
    property real nextAlarmAt: 0
    property int nextAlarmId: 0
    readonly property bool ringing: activeAlarm !== null
    readonly property alias entries: alarms
    readonly property bool hasEnabledAlarm: {
        for (let i = 0; i < alarms.count; i++)
            if (alarms.get(i).alarmEnabled) return true
        return false
    }

    ListModel { id: alarms }

    // Monday is bit 0, Sunday is bit 6. Zero means the alarm rings once.
    function nextOccurrence(hour: int, minute: int, repeatDays: int, now: real): real {
        for (let offset = 0; offset <= 7; offset++) {
            const date = new Date(now)
            date.setDate(date.getDate() + offset)
            date.setHours(hour, minute, 0, 0)
            const weekday = (date.getDay() + 6) % 7
            if (repeatDays !== 0 && !(repeatDays & (1 << weekday)))
                continue
            if (date.getTime() > now)
                return date.getTime()
        }
        return 0
    }

    function indexFor(id: int): int {
        for (let i = 0; i < alarms.count; i++)
            if (alarms.get(i).alarmId === id) return i
        return -1
    }

    function snapshot(index: int): var {
        const item = alarms.get(index)
        return {
            alarmId: item.alarmId, alarmHour: item.alarmHour, alarmMinute: item.alarmMinute,
            repeatDays: item.repeatDays, alarmEnabled: item.alarmEnabled, nextAt: item.nextAt
        }
    }

    function sortByTime(): void {
        const ordered = []
        for (let i = 0; i < alarms.count; i++)
            ordered.push(snapshot(i))
        ordered.sort((a, b) => a.alarmHour * 60 + a.alarmMinute - b.alarmHour * 60 - b.alarmMinute
            || a.alarmId - b.alarmId)
        for (let i = 0; i < ordered.length; i++) {
            const current = indexFor(ordered[i].alarmId)
            if (current !== i)
                alarms.move(current, i, 1)
        }
    }

    function setAlarm(id: int, hour: int, minute: int, repeatDays: int): void {
        if (hour < 0 || hour > 23 || minute < 0 || minute > 59
            || repeatDays < 0 || repeatDays > 127)
            return
        const index = indexFor(id)
        const enabled = index < 0 || alarms.get(index).alarmEnabled
        const entry = {
            alarmId: index < 0 ? nextId++ : id,
            alarmHour: hour, alarmMinute: minute, repeatDays, alarmEnabled: enabled,
            nextAt: enabled ? nextOccurrence(hour, minute, repeatDays, Date.now()) : 0
        }
        if (index < 0)
            alarms.append(entry)
        else
            alarms.set(index, entry)
        sortByTime()
        save()
        refresh()
    }

    function setEnabled(id: int, enabled: bool): void {
        const index = indexFor(id)
        if (index < 0)
            return
        const item = alarms.get(index)
        const next = enabled ? nextOccurrence(item.alarmHour, item.alarmMinute, item.repeatDays, Date.now()) : 0
        alarms.set(index, {alarmEnabled: enabled, nextAt: next})
        if (!enabled && activeAlarm?.alarmId === id)
            activeAlarm = null
        save()
        refresh()
    }

    function removeAlarm(id: int): void {
        const index = indexFor(id)
        if (index < 0)
            return
        alarms.remove(index)
        if (activeAlarm?.alarmId === id)
            activeAlarm = null
        save()
        refresh()
    }

    function finishAlarm(snoozed: bool): void {
        if (!activeAlarm)
            return
        const index = indexFor(activeAlarm.alarmId)
        if (index >= 0) {
            const item = alarms.get(index)
            const enabled = snoozed || item.repeatDays !== 0
            const next = snoozed ? Date.now() + 5 * 60 * 1000
                : enabled ? nextOccurrence(item.alarmHour, item.alarmMinute, item.repeatDays, Date.now()) : 0
            alarms.set(index, {alarmEnabled: enabled, nextAt: next})
        }
        activeAlarm = null
        save()
        refresh()
    }

    function snooze(): void { finishAlarm(true) }
    function dismiss(): void { finishAlarm(false) }

    function refresh(): void {
        if (ringing)
            return
        const now = Date.now()
        let earliest = -1
        let earliestTime = Infinity
        for (let i = 0; i < alarms.count; i++) {
            const item = alarms.get(i)
            if (item.alarmEnabled && item.nextAt > 0 && item.nextAt < earliestTime) {
                earliestTime = item.nextAt
                earliest = i
            }
        }
        nextAlarmAt = earliest >= 0 ? earliestTime : 0
        nextAlarmId = earliest >= 0 ? alarms.get(earliest).alarmId : 0
        if (earliest >= 0 && earliestTime <= now)
            activeAlarm = snapshot(earliest)
    }

    function save(): void {
        if (!persistent)
            return
        const entries = []
        for (let i = 0; i < alarms.count; i++)
            entries.push(snapshot(i))
        storage.setValue("alarms", JSON.stringify(entries))
        storage.sync()
    }

    function restoredRepeatDays(item: var): int {
        if (Number.isInteger(item.repeatDays) && item.repeatDays >= 0 && item.repeatDays <= 127)
            return item.repeatDays
        // Migrate old repeat presets.
        switch (item.repeatMode) {
        case "once": return 0
        case "weekdays": return 31
        case "daily": return 127
        default: return -1
        }
    }

    function restore(): void {
        const data = storage.value("alarms", "")
        if (data === "") {
            // Migrate the old single alarm.
            const legacy = Number(storage.value("scheduledAt", 0))
            if (Number.isFinite(legacy) && legacy > 0) {
                const date = new Date(legacy)
                alarms.append({alarmId: nextId++, alarmHour: date.getHours(), alarmMinute: date.getMinutes(),
                    repeatDays: 0, alarmEnabled: true, nextAt: legacy})
                save()
            }
            return
        }
        try {
            const saved = JSON.parse(data)
            if (!Array.isArray(saved))
                return
            for (const item of saved) {
                if (!Number.isInteger(item?.alarmId) || item.alarmId <= 0 || indexFor(item.alarmId) >= 0
                    || !Number.isInteger(item.alarmHour) || item.alarmHour < 0 || item.alarmHour > 23
                    || !Number.isInteger(item.alarmMinute) || item.alarmMinute < 0 || item.alarmMinute > 59)
                    continue
                const repeatDays = restoredRepeatDays(item)
                if (repeatDays < 0)
                    continue
                const enabled = item.alarmEnabled === true
                alarms.append({
                    alarmId: item.alarmId, alarmHour: item.alarmHour, alarmMinute: item.alarmMinute,
                    repeatDays, alarmEnabled: enabled,
                    nextAt: !enabled ? 0 : Number.isFinite(item.nextAt) && item.nextAt > 0 ? item.nextAt
                        : nextOccurrence(item.alarmHour, item.alarmMinute, repeatDays, Date.now())
                })
                nextId = Math.max(nextId, item.alarmId + 1)
            }
        } catch (error) {
            console.warn("Islu could not read alarms:", error)
        }
    }

    Component.onCompleted: {
        if (persistent)
            restore()
        sortByTime()
        refresh()
    }

    Settings {
        id: storage
        location: "file://" + Quickshell.statePath("alarm.ini")
    }

    Timer {
        interval: 500
        repeat: true
        running: alarm.hasEnabledAlarm && !alarm.ringing
        onTriggered: alarm.refresh()
    }
}
