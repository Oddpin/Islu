const hostName = "local.islu.video_volume";
const api = globalThis.browser ?? chrome;
const frames = new Map();
let host;
let targets = new Map();
let activeTab;
let retryAfter = 0;

function ensureHost() {
    if (host || Date.now() < retryAfter) return !!host;
    host = api.runtime.connectNative(hostName);
    host.onDisconnect.addListener(() => {
        void api.runtime.lastError;
        host = null;
        retryAfter = Date.now() + 5000;
    });
    host.onMessage.addListener(message => {
        const frame = targets.get(message.token);
        if (!frame) return;
        const target = frame.documentId ? { documentId: frame.documentId } : { frameId: frame.frameId };
        api.tabs.sendMessage(frame.tabId, message, target).catch(() => {});
    });
    return true;
}

function update() {
    const reported = [...frames.values()].flatMap(frame => frame.items.map(item => ({ ...item, frame })));
    const primaryTabs = new Set(reported.filter(item => item.primary && item.frame.frameId === 0)
        .map(item => item.frame.tabId));
    const items = reported.filter(item => !primaryTabs.has(item.frame.tabId) || (item.primary && item.frame.frameId === 0));
    targets = new Map(items.map(item => [item.token, item.frame]));

    if (items.length) ensureHost();
    if (host) {
        const preferred = items.find(item => item.frame.tabId === activeTab && item.playing)
            ?? items.find(item => item.frame.tabId === activeTab) ?? items.find(item => item.playing) ?? items[0];
        host.postMessage({
            preferred: preferred?.token ?? "",
            items: items.map(({ token, title, artist, art, volume, muted, playing, canToggle, frame }) =>
                ({ token, title, artist, art, volume, muted, playing, canToggle, tabId: frame.tabId })),
        });
    }
}

api.downloads?.onChanged.addListener(async change => {
    if (change.state?.current !== "complete") return;
    try {
        const [download] = await api.downloads.search({ id: change.id });
        if (download?.state === "complete" && download.filename && ensureHost())
            host.postMessage({ kind: "download-complete", path: download.filename });
    } catch (error) {
        console.debug("Islu could not relay the completed download", error);
    }
});

function removeFrames(tabId, frameId, keepKey) {
    for (const [key, entry] of frames) {
        if (key !== keepKey && entry.tabId === tabId &&
            (frameId === undefined || entry.frameId === frameId)) frames.delete(key);
    }
}

api.runtime.onMessage.addListener((message, sender) => {
    if (message.kind !== "media" || !Array.isArray(message.items)
        || sender.tab?.id === undefined || sender.frameId === undefined) return;
    const key = sender.documentId ?? `${sender.tab.id}:${sender.frameId}`;
    removeFrames(sender.tab.id, sender.frameId, key);
    if (sender.tab.active) activeTab = sender.tab.id;
    if (message.items.length) {
        frames.set(key, {
            tabId: sender.tab.id, frameId: sender.frameId, documentId: sender.documentId,
            items: message.items.map(item => ({ ...item, title: String(item.title || sender.tab.title || "Video").slice(0, 150) })),
        });
    } else frames.delete(key);
    update();
});

api.tabs.onActivated.addListener(info => {
    activeTab = info.tabId;
    update();
});
api.tabs.onRemoved.addListener(tabId => {
    removeFrames(tabId);
    update();
});
api.tabs.onUpdated.addListener((tabId, info) => {
    if (info.status === "loading") {
        removeFrames(tabId);
        update();
    }
});
