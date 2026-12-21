pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: inbox

    required property bool notificationsEnabled
    required property bool ready
    required property bool canPresent
    property bool noticeVisible: false
    signal controlChanged(string control, var level, bool muted, bool keyEvent)
    readonly property int queueLimit: 8
    readonly property int queueLifetime: 45000
    property var waiting: []
    readonly property int groupLimit: 5
    property var currentGroup: []
    readonly property var current: currentGroup.length ? currentGroup[currentGroup.length - 1] : null
    property bool active: false
    property bool held: false
    property bool networkStateKnown: false
    property bool lastWasWifi: false
    property string lastWifiName: ""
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
        if (sources.some(source => /(?:^|[. _-])(?:discord|signal|telegram|whatsapp|slack|element|fractal|teams|vesktop|beeper|messenger|thunderbird|geary|outlook|kmail|gmail|mail|evolution|betterbird)(?:$|[. _-])/.test(source)))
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

    function iconUrl(value: var): string {
        const icon = clean(value, 4096)
        if (icon.startsWith("/"))
            return "file://" + icon.split("/").map(encodeURIComponent).join("/")
        if (icon.startsWith("file:///"))
            return icon
        return /^[\w.-]+$/.test(icon) && Quickshell.hasThemeIcon(icon)
            ? Quickshell.iconPath(icon, true) : ""
    }

    function desktopIconUrl(desktop: string, name: string): string {
        const app = (desktop ? DesktopEntries.byId(desktop) : null)
            ?? DesktopEntries.heuristicLookup(name)
        return iconUrl(app?.icon)
    }

    function isNetworkManager(name: string, desktop: string): bool {
        const networkManager = /^(?:networkmanager(?: applet)?|nm-applet|org\.gnome\.nm-applet)$/i
        return networkManager.test(name) || networkManager.test(desktop)
    }

    function wifiNetworkName(value: string): string {
        const network = value.trim()
        const quoted = network.match(/^["'“‘](.*)["'”’]\.?$/)
        return quoted ? quoted[1] : network
    }

    function connectedWifi(name: string, desktop: string, summary: string, body: string): var {
        if (!isNetworkManager(name, desktop))
            return null
        const wifiTitle = /^(?:wi[ -]?fi|wireless(?: network)?) connected$/i.test(summary)
        if (!wifiTitle && !/^connection established$/i.test(summary))
            return null

        const explicitNetwork = body.match(/^(?:you are now )?connected to (?:the )?(?:wi[ -]?fi|wireless) network\s*(.*)$/i)
        const connected = body.match(/^(?:you are now )?connected to\s+(.+)$/i)
        if (!explicitNetwork && !wifiTitle && !(connected && /\bwi[ -]?fi\b/i.test(connected[1])))
            return null
        const network = wifiNetworkName(explicitNetwork?.[1] ?? connected?.[1] ?? (wifiTitle ? body : ""))
        return {name: network, connected: true, kind: "wifi"}
    }

    function wifiEvent(name: string, desktop: string, summary: string, body: string): var {
        if (!isNetworkManager(name, desktop))
            return null
        const connected = connectedWifi(name, desktop, summary, body)
        if (connected) {
            networkStateKnown = true
            lastWasWifi = true
            lastWifiName = connected.name
            return connected
        }
        if (/^connection established$/i.test(summary)) {
            networkStateKnown = true
            lastWasWifi = false
            return null
        }
        const wifiTitle = /^(?:wi[ -]?fi|wireless(?: network)?) disconnected$/i.test(summary)
        if (!wifiTitle && !/^disconnected$/i.test(summary))
            return null
        const fromNetwork = body.match(/^(?:you (?:have been|are now) )?disconnected from (?:the )?(?:wi[ -]?fi|wireless) network\s*(.*)$/i)
        const wifiBody = /\b(?:wi[ -]?fi|wireless)\b/i.test(body)
        const genericLoss = /^the network connection has been disconnected\.?$/i.test(body)
        const wasWifi = lastWasWifi
        networkStateKnown = true
        lastWasWifi = false
        if (!wifiTitle && !wifiBody && !(genericLoss && wasWifi))
            return null
        const previousNetwork = wasWifi ? lastWifiName : ""
        const network = wifiNetworkName(fromNetwork?.[1] ?? previousNetwork)
        return {name: network, connected: false, kind: "wifi"}
    }

    function networkErrorEvent(name: string, desktop: string, category: string, summary: string, body: string): var {
        if (!isNetworkManager(name, desktop) && !/^network\.(?:error|failure|failed)$/i.test(category))
            return null
        const failure = /^(?:(?:wi[ -]?fi|wireless|network) )?(?:connection (?:activation )?(?:failed|failure|error)|failed to connect|network error)$/i
        if (!failure.test(summary))
            return null
        const reason = failure.test(body) ? "" : body
        return {kind: "network-error", name: reason, connected: false}
    }

    function bluetoothEvent(name: string, desktop: string, summary: string, body: string): var {
        const blueman = /^(?:blueman(?:[- ](?:applet|manager))?|org\.blueman\.(?:applet|manager))$/i
        if (!blueman.test(name) && !blueman.test(desktop))
            return null

        // Blueman's ConnectionNotifier uses the device name as the summary.
        const state = body.match(/^(connected|disconnected)(?:\s+(\d{1,3})%)?$/i)
        if (state && summary) {
            const battery = state[2] === undefined ? null : Number(state[2])
            return {kind: "bluetooth", name: summary, connected: state[1].toLowerCase() === "connected",
                battery: battery !== null && battery <= 100 ? battery : null}
        }

        const titleState = summary.match(/^(?:(?:device|bluetooth) )?(connected|disconnected)$/i)
        if (!titleState)
            return null
        const connected = titleState[1].toLowerCase() === "connected"
        const prefix = connected ? /^(?:automatically )?connected to (.+)$/i : /^disconnected from (.+)$/i
        const suffix = connected ? /^(.+) connected$/i : /^(.+) disconnected$/i
        const device = body.match(prefix) ?? body.match(suffix)
        if (!device)
            return null
        return {kind: "bluetooth", name: device[1], connected}
    }

    function usbEvent(name: string, summary: string, body: string): var {
        if (name !== "Islu USB" || !/^USB (?:connected|disconnected)$/.test(summary))
            return null
        return {kind: "usb", name: body, connected: summary === "USB connected"}
    }

    function downloadEvent(name: string, desktop: string, category: string, summary: string, body: string): var {
        const complete = /^(?:downloads? (?:complete(?:d)?|finished)|all downloads complete)$/i
        const browser = /(?:^|[. _-])(?:brave|chrome|chromium|firefox|librewolf|vivaldi|opera|edge|waterfox|floorp)(?:$|[. _-])/i
        const fromDownload = category.toLowerCase().split(".")[0] === "download"
            || browser.test(name) || browser.test(desktop)
        if (!fromDownload)
            return null

        let filename = ""
        if (complete.test(summary))
            filename = body
        else if (complete.test(body))
            filename = summary
        else
            return null

        filename = filename.replace(/\s+(?:is ready(?: to open)?|has finished downloading|was downloaded successfully)\.?$/i, "")
        if (complete.test(filename) || filename === name)
            filename = ""
        const file = fileDetails(filename)
        return {kind: "download", name: file.name, location: file.location, connected: true}
    }

    function fileDetails(filename: string): var {
        let location = ""
        if (filename.startsWith("/") || filename.startsWith("~/")) {
            const separator = filename.lastIndexOf("/")
            if (separator < filename.length - 1) {
                location = filename.slice(0, separator) || "/"
                filename = filename.slice(separator + 1)
                const home = Quickshell.env("HOME")
                if (home && (location === home || location.startsWith(home + "/")))
                    location = "~" + location.slice(home.length)
            }
        }
        return {name: filename, location}
    }

    function transferEvent(name: string, desktop: string, category: string, summary: string, body: string): var {
        const source = /(?:^|[. _-])(?:thunar|dolphin|nautilus|nemo|pcmanfm|blueman|kdeconnect|localsend|rsync)(?:$|[. _-])/i
        const group = category.toLowerCase().split(".")[0]
        if (!["transfer", "filetransfer"].includes(group) && !source.test(name) && !source.test(desktop))
            return null
        const completed = /^(?:(?:file )?transfer|copy|copying|move|moving) (?:complete(?:d)?|finished)$|^files? (?:received|sent|transferred)$/i
        if (!completed.test(summary))
            return null

        let description = body
        const received = body.match(/^file (.+) from (.+) successfully received$/i)
        if (received)
            description = received[1] + " · from " + received[2]
        else if (/^\d+ files? (?:copied|moved|transferred|sent|received) successfully\.?$/i.test(body))
            description = body.replace(/ successfully\.?$/i, "")
        const file = fileDetails(description)
        return {kind: "transfer", name: file.name, location: file.location, connected: true}
    }

    function updateEvent(name: string, desktop: string, category: string, summary: string, body: string): var {
        const updater = /(?:^|[. _-])(?:packagekit|pamac|discover|gnome-software|software|update-manager|update-notifier|arch-update|plasma-discover)(?:$|[. _-])/i
        const hint = category.toLowerCase()
        if (!/(?:^|\.)updates?(?:\.|$)/.test(hint) && !updater.test(name) && !updater.test(desktop))
            return null
        const available = /^(?:(?:\d+|new|software|system|package|security) )*updates? (?:available|ready(?: to install)?)$/i
        if (!available.test(summary))
            return null

        const count = (body + " " + summary).match(/\b(\d+)\s+(?:(?:software|system|package|security)\s+)?(?:updates?|packages?)\b/i)
        const detail = count ? count[1] + " " + (Number(count[1]) === 1 ? "update ready" : "updates ready") : body
        return {kind: "update", name: detail, connected: true}
    }

    function messageEvent(name: string, desktop: string, category: string, title: string, message: string): var {
        const group = category.toLowerCase().split(".")[0]
        if (["call", "email", "mail"].includes(group))
            return null
        const chat = /(?:^|[. _-])(?:discord|signal|telegram|whatsapp|slack|element|fractal|teams|vesktop|beeper|messenger)(?:$|[. _-])/i
        if (!["im", "chat", "message"].includes(group) && !chat.test(name) && !chat.test(desktop))
            return null
        return {kind: "message", name: message, sender: title || name, connected: true}
    }

    function emailEvent(name: string, desktop: string, category: string, title: string, message: string): var {
        const group = category.toLowerCase().split(".")[0]
        if (["im", "chat", "message", "call"].includes(group))
            return null
        const mail = /(?:^|[. _-])(?:thunderbird|geary|outlook|kmail|gmail|mail|evolution|betterbird)(?:$|[. _-])/i
        if (!["email", "mail"].includes(group) && !mail.test(name) && !mail.test(desktop))
            return null
        return {kind: "email", name: message, sender: title || "New email", connected: true}
    }

    function reminderEvent(name: string, desktop: string, category: string, title: string, message: string): var {
        const group = category.toLowerCase().split(".")[0]
        const calendar = /(?:^|[. _-])(?:calendar|kalendar|organizer|korganizer|reminders)(?:$|[. _-])/i
        if (!["alarm", "calendar", "reminder"].includes(group) && !calendar.test(name) && !calendar.test(desktop))
            return null
        return {kind: "reminder", heading: title || "Reminder", name: message, connected: true}
    }

    function pairingEvent(name: string, desktop: string, summary: string, body: string): var {
        if (!/^(?:blueman(?:[- ](?:applet|manager))?|org\.blueman\.(?:applet|manager))$/i.test(name)
                && !/^(?:blueman(?:[- ](?:applet|manager))?|org\.blueman\.(?:applet|manager))$/i.test(desktop))
            return null
        const pairing = /^(?:pairing (?:request|passkey|pin code)|authorization request)/i
        if (!pairing.test(summary) && !pairing.test(body))
            return null
        const authorization = /^authorization request/i.test(body) || /^authorization request/i.test(summary)
        const detail = body.replace(/^(?:pairing request|authorization request) for:?\s*/i, "")
            .replace(/^accept pairing from\s+/i, "").replace(/\?$/, "")
        return {kind: "bluetooth-pairing", heading: authorization ? "Bluetooth authorization" : "Bluetooth pairing", name: detail, connected: true}
    }

    function safeRemovalEvent(name: string, desktop: string, category: string, summary: string, body: string): var {
        const storage = /(?:^|[. _-])(?:thunar|dolphin|nautilus|nemo|udisks2?|gvfs|pcmanfm)(?:$|[. _-])/i
        if (category.toLowerCase().split(".")[0] !== "device" && !storage.test(name) && !storage.test(desktop))
            return null
        const removed = /^(?:device (?:unmounted|ejected)|(?:usb )?safely removed|safe (?:to remove|removal))$/i
        if (!removed.test(summary))
            return null
        const detail = body.replace(/\s+(?:can now be removed|is safe to remove|was safely removed)\.?$/i, "")
        return {kind: "usb-safe", heading: "Safe to remove", name: detail, connected: true}
    }

    function screenshotEvent(name: string, desktop: string, category: string, summary: string, body: string): var {
        const screenshot = /(?:^|[. _-])(?:t1|screenshot|flameshot|spectacle|swappy|shutter|ksnip|gnome-screenshot)(?:$|[. _-])/i
        if (!/^device\.screenshot$/i.test(category) && !screenshot.test(name) && !screenshot.test(desktop))
            return null
        if (!/^(?:screenshot (?:saved|captured)|saved in .+)$/i.test(summary))
            return null
        const folder = (body || summary).match(/^saved (?:in|to) (.+)$/i)
        const file = fileDetails(folder ? "" : body)
        if (folder) {
            const home = Quickshell.env("HOME")
            file.location = home && folder[1].startsWith(home + "/") ? "~" + folder[1].slice(home.length) : folder[1]
        }
        return {kind: "screenshot", name: file.name, location: file.location, connected: true}
    }

    function microphoneEvent(name: string, category: string, summary: string, body: string): var {
        const knownSource = /^(?:t2|system|pipewire|wireplumber|islu)$/i.test(name)
        if (category.toLowerCase() !== "device.microphone" && !knownSource)
            return null
        const state = summary.match(/^microphone (muted|unmuted)$/i)
            ?? (/^microphone$/i.test(summary) ? body.match(/^(muted|unmuted)$/i) : null)
            ?? (category.toLowerCase() === "device.microphone" ? summary.match(/^(muted|unmuted)$/i) : null)
        if (!state)
            return null
        const connected = state[1].toLowerCase() === "unmuted"
        return {kind: "microphone", heading: connected ? "Microphone unmuted" : "Microphone muted",
            name: /^(muted|unmuted)$/i.test(body) ? "" : body, connected}
    }

    function systemErrorEvent(name: string, category: string, title: string, message: string): var {
        const error = /^error(?:\.|$)|^system\.(?:error|failure|failed)$/i.test(category)
            || (/^system$/i.test(name) && /(?:error|failed|failure)/i.test(title))
        if (!error)
            return null
        return {kind: "system-error", heading: title || "System error", name: message, connected: false}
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
                controlChanged(data.control, data.level, data.muted === true, data.keyEvent === true)
            return
        }
        if (!notificationsEnabled)
            return
        const name = clean(data?.app, 80)
        if (!name)
            return
        const desktopId = clean(data.desktop, 128).replace(/\.desktop$/i, "")
        const desktop = desktopId.toLowerCase()
        const key = desktop ? "desktop:" + desktop : "app:" + name.toLowerCase()
        const categoryHint = clean(data.category, 128)
        const category = categoryFor(categoryHint, desktop, name)
        const body = clean(data.body, 1600)
        const summary = clean(data.summary, 220)
        const title = body && summary.toLowerCase() !== name.toLowerCase() && summary !== body ? summary : ""
        const message = body || summary
        const tag = clean(data.tag, 128)
        const notificationId = clean(data.id, 24)
        const entry = {key, category, source: name, title, message, tag, notificationId,
            iconUrl: iconUrl(data.icon), desktopIconUrl: desktopIconUrl(desktopId, name),
            systemNotice: wifiEvent(name, desktop, summary, body)
                ?? networkErrorEvent(name, desktop, categoryHint, summary, body)
                ?? bluetoothEvent(name, desktop, summary, body) ?? usbEvent(name, summary, body)
                ?? pairingEvent(name, desktop, summary, body)
                ?? safeRemovalEvent(name, desktop, categoryHint, summary, body)
                ?? screenshotEvent(name, desktop, categoryHint, summary, body)
                ?? microphoneEvent(name, categoryHint, summary, body)
                ?? downloadEvent(name, desktop, categoryHint, summary, body)
                ?? transferEvent(name, desktop, categoryHint, summary, body)
                ?? updateEvent(name, desktop, categoryHint, summary, body)
                ?? systemErrorEvent(name, categoryHint, title, message)
                ?? reminderEvent(name, desktop, categoryHint, title, message)
                ?? messageEvent(name, desktop, categoryHint, title, message)
                ?? emailEvent(name, desktop, categoryHint, title, message)
                ?? {kind: "other", heading: title || name, name: message || "New notification", connected: true},
            expires: Date.now() + queueLifetime}

        if (active && !held) {
            const replacement = currentGroup.findIndex(item => replaces(entry, item))
            if (replacement >= 0 || (currentGroup.length < groupLimit && sameConversation(entry, current))) {
                const group = currentGroup.slice()
                if (replacement >= 0)
                    group[replacement] = updatedEntry(entry, group[replacement])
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
            next[index] = updatedEntry(entry, next[index])
        else
            next.push(entry)
        waiting = next.slice(-queueLimit)
        presentNext()
    }

    function replaces(entry: var, existing: var): bool {
        return sameDownload(entry, existing) || entry.key === existing.key && entry.category === existing.category
            && ((entry.notificationId !== "" && entry.notificationId !== "0"
                && entry.notificationId === existing.notificationId)
                || (entry.tag !== "" && entry.tag === existing.tag))
    }

    function sameDownload(entry: var, existing: var): bool {
        const incoming = entry.systemNotice
        const previous = existing.systemNotice
        return incoming?.kind === "download" && previous?.kind === "download" && !!incoming.name
            && incoming.name === previous.name && Math.abs(entry.expires - existing.expires) <= 3500
            && (entry.source === "Islu Browser" || existing.source === "Islu Browser")
            && (!incoming.location || !previous.location || incoming.location === previous.location)
    }

    function updatedEntry(entry: var, existing: var): var {
        if (sameDownload(entry, existing) && !entry.systemNotice.location && existing.systemNotice.location)
            return Object.assign({}, entry, {systemNotice: existing.systemNotice})
        return entry
    }

    function sameConversation(entry: var, previous: var): bool {
        return entry.category === "inbox" && previous.category === "inbox"
            && entry.key === previous.key && entry.title !== ""
            && entry.title.toLowerCase() === previous.title.toLowerCase()
            && entry.expires - previous.expires <= 3500
    }

    function presentNext(): void {
        if (!notificationsEnabled || active || !canPresent || noticeVisible)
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

    onNoticeVisibleChanged: if (!noticeVisible) Qt.callLater(presentNext)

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
        interval: 2000
        onTriggered: {
            inbox.active = false
            Qt.callLater(inbox.presentNext)
        }
    }

    // Keep the SSID for disconnect notifications.
    Process {
        command: ["iwgetid", "-r"]
        running: true
        stdout: StdioCollector { id: currentWifi }
        onExited: code => {
            if (!inbox.networkStateKnown && code === 0 && currentWifi.text.trim()) {
                inbox.lastWifiName = currentWifi.text.trim()
                inbox.lastWasWifi = true
                inbox.networkStateKnown = true
            }
        }
    }

    UsbDeviceMonitor {
        enabled: inbox.ready && inbox.notificationsEnabled
        onDeviceChanged: (name, connected) => inbox.receive(JSON.stringify({
            app: "Islu USB", category: "device",
            summary: connected ? "USB connected" : "USB disconnected", body: name
        }))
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
