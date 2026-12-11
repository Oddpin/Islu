pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: inbox

    required property bool notificationsEnabled
    required property bool ready
    required property bool canPresent
    signal controlChanged(string control, var level, bool muted)
    readonly property int queueLimit: 8
    readonly property int queueLifetime: 45000
    property var waiting: []
    readonly property int groupLimit: 5
    property var currentGroup: []
    readonly property var current: currentGroup.length ? currentGroup[currentGroup.length - 1] : null
    property bool active: false
    property bool held: false
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR")
    function hadEnabledCategory(saved: var): bool {
        return Array.isArray(saved) && ["inbox", "reminders", "activity", "other",
            "messages", "mail", "transfers", "system"].some(key => saved.includes(key))
    }

    function categoryFor(hint: string, desktop: string, name: string): string {
        const group = hint.toLowerCase().split(".")[0]
        if (["im", "chat", "message", "call", "email", "mail"].includes(group))
            return "inbox"
        if (["alarm", "calendar", "reminder"].includes(group))
            return "reminders"
        if (["transfer", "filetransfer", "download", "device", "network", "system", "error"].includes(group))
            return "activity"

        const sources = [desktop, name.toLowerCase()]
        if (sources.some(source => /(?:^|[. _-])(?:discord|signal|telegram|whatsapp|slack|element|fractal|teams|vesktop|thunderbird|geary|outlook|kmail|gmail|mail)(?:$|[. _-])/.test(source)))
            return "inbox"
        if (sources.some(source => /(?:^|[. _-])(?:calendar|kalendar|organizer|korganizer|reminders)(?:$|[. _-])/.test(source)))
            return "reminders"
        if (sources.some(source => /(?:^|[. _-])(?:transmission|qbittorrent|deluge|kget|downloads|upower|blueman|networkmanager|packagekit|timeshift|deja-dup)(?:$|[. _-])/.test(source)))
            return "activity"
        return "other"
    }

    function clean(value: var, maxLength: int): string {
        return typeof value === "string"
            ? value.replace(/[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]/g, " ").trim().slice(0, maxLength)
            : ""
    }

    function escapeHtml(value: string): string {
        return value.replace(/&/g, "&amp;").replace(/</g, "&lt;")
            .replace(/>/g, "&gt;").replace(/"/g, "&quot;")
    }

    function messageWithLinks(message: string): string {
        const links = /\bhttps?:\/\/[^\s<>"'/?#][^\s<>"']*/gi
        let rendered = ""
        let cursor = 0
        for (let match = links.exec(message); match; match = links.exec(message)) {
            let url = match[0].replace(/[.,!?;:]+$/, "")
            while (url.endsWith(")") && url.split(")").length > url.split("(").length)
                url = url.slice(0, -1)
            const text = escapeHtml(url)
            rendered += escapeHtml(message.slice(cursor, match.index))
                + '<a style="color:#8dbdff;text-decoration:underline" href="' + text + '">' + text + '</a>'
            cursor = match.index + url.length
        }
        return rendered + escapeHtml(message.slice(cursor))
    }

    function receive(line: string): void {
        if (!ready || line.length > 22000)
            return
        let data
        try {
            data = JSON.parse(line)
        } catch (error) {
            return
        }
        if (data?.control === "brightness" || data?.control === "volume") {
            if ((Number.isInteger(data.level) && data.level >= 0 && data.level <= 100)
                    || (data.control === "volume" && data.level === null))
                controlChanged(data.control, data.level, data.muted === true)
            return
        }
        if (!notificationsEnabled)
            return
        const name = clean(data?.app, 80)
        if (!name)
            return
        const desktop = clean(data.desktop, 128).replace(/\.desktop$/i, "").toLowerCase()
        const key = desktop ? "desktop:" + desktop : "app:" + name.toLowerCase()
        const category = categoryFor(clean(data.category, 128), desktop, name)
        const body = clean(data.body, 1600)
        const summary = clean(data.summary, 220)
        const title = body && summary.toLowerCase() !== name.toLowerCase() && summary !== body ? summary : ""
        const message = body || summary
        const tag = clean(data.tag, 128)
        const notificationId = clean(data.id, 24)
        const trustedIcon = DesktopEntries.byId(clean(data.desktop, 128).replace(/\.desktop$/i, ""))?.icon
            || DesktopEntries.heuristicLookup(name)?.icon
        const icon = trustedIcon || (/^[a-z0-9._-]+$/i.test(name) ? name.toLowerCase() : "")
        const entry = {key, category, source: name, title, message, tag, notificationId, icon,
            expires: Date.now() + queueLifetime}

        if (active && !held) {
            const replacement = currentGroup.findIndex(item => replaces(entry, item))
            if (replacement >= 0 || (currentGroup.length < groupLimit && sameConversation(entry, current))) {
                const group = currentGroup.slice()
                if (replacement >= 0)
                    group[replacement] = entry
                else
                    group.push(entry)
                currentGroup = group
                duration.restart()
                return
            }
        }
        const index = waiting.findIndex(item => replaces(entry, item))
        const next = waiting.slice()
        if (index >= 0)
            next[index] = entry
        else
            next.push(entry)
        waiting = next.slice(-queueLimit)
        presentNext()
    }

    function replaces(entry: var, existing: var): bool {
        return entry.key === existing.key && entry.category === existing.category
            && ((entry.notificationId !== "" && entry.notificationId !== "0"
                && entry.notificationId === existing.notificationId)
                || (entry.tag !== "" && entry.tag === existing.tag))
    }

    function sameConversation(entry: var, previous: var): bool {
        return entry.category === "inbox" && previous.category === "inbox"
            && entry.key === previous.key && entry.title !== ""
            && entry.title.toLowerCase() === previous.title.toLowerCase()
            && entry.expires - previous.expires <= 3500
    }

    function presentNext(): void {
        if (!notificationsEnabled || active || !canPresent)
            return
        waiting = waiting.filter(entry => entry.expires > Date.now())
        if (waiting.length) {
            const group = [waiting[0]]
            while (group.length < groupLimit && group.length < waiting.length
                    && sameConversation(waiting[group.length], group[group.length - 1]))
                group.push(waiting[group.length])
            currentGroup = group
            waiting = waiting.slice(group.length)
            active = true
            if (!held)
                duration.start()
        }
    }

    onCanPresentChanged: {
        if (canPresent)
            Qt.callLater(presentNext)
        else {
            if (active) {
                const interrupted = currentGroup.filter(item => item.expires > Date.now()
                    && !waiting.some(entry => replaces(entry, item)))
                waiting = interrupted.concat(waiting).slice(0, queueLimit)
            }
            active = false
            duration.stop()
        }
    }

    onHeldChanged: {
        if (held)
            duration.stop()
        else if (active)
            duration.restart()
    }

    onNotificationsEnabledChanged: {
        if (!notificationsEnabled) {
            waiting = []
            active = false
            duration.stop()
        }
    }

    Timer {
        id: duration
        interval: 4300
        onTriggered: {
            inbox.active = false
            Qt.callLater(inbox.presentNext)
        }
    }

    SocketServer {
        active: inbox.runtimeDir.length > 0
        path: inbox.runtimeDir + "/islu-notifications.sock"
        handler: Socket {
            id: connection
            parser: SplitParser {
                onRead: line => {
                    inbox.receive(line)
                    connection.connected = false
                }
            }
        }
    }
}
