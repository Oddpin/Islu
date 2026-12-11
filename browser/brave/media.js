(() => {
    const api = globalThis.browser ?? chrome;
    const media = new Map();
    const youtube = location.hostname === "youtube.com" || location.hostname.endsWith(".youtube.com");
    let lastTitle = document.title;
    let youtubeVolumeTimer = null;

    function mainVideo() {
        if (!youtube) return null;
        const videos = [...document.querySelectorAll("#movie_player video.html5-main-video")];
        return videos.find(video => !video.paused && !video.ended)
            ?? videos.find(video => video.currentSrc && !video.ended) ?? videos[0] ?? null;
    }

    function isTarget(element, main) {
        if (main) return element === main;
        // Watch pages can load previews before the main player exists.
        return !youtube || !/^\/(?:watch\/?$|live\/|embed\/)/.test(location.pathname);
    }

    const removals = new MutationObserver(() => {
        if (document.title !== lastTitle) {
            report();
            return;
        }
        for (const element of media.keys()) {
            if (!element.isConnected) {
                report();
                break;
            }
        }
    });

    function artwork(element, main, metadata) {
        if (element === main && youtube) {
            const path = location.pathname.match(/^\/(?:embed|live|shorts)\/([\w-]+)/);
            const id = new URL(location.href).searchParams.get("v") ?? path?.[1];
            if (id && /^[\w-]{11}$/.test(id))
                return `https://i.ytimg.com/vi/${id}/hqdefault.jpg`;
        }
        const raw = element.poster || metadata?.artwork?.at(-1)?.src ||
            (media.size === 1 ? document.querySelector('meta[property="og:image"]')?.content : "");
        if (!raw) return "";
        try {
            const url = new URL(raw, location.href);
            return (url.protocol === "https:" || url.protocol === "http:") &&
                !url.username && !url.password ? url.href.slice(0, 2000) : "";
        } catch {
            return "";
        }
    }

    function readYouTubeVolume(element) {
        let state = null;
        const receive = event => {
            try {
                const data = JSON.parse(event.detail);
                if (Number.isInteger(data?.volume) && data.volume >= 0 && data.volume <= 100)
                    state = { volume: data.volume, muted: data.muted === true };
            } catch {}
        };
        element.addEventListener("islu-youtube-volume", receive, { once: true });
        element.dispatchEvent(new CustomEvent("islu-youtube-read-volume", { bubbles: true }));
        element.removeEventListener("islu-youtube-volume", receive);
        return state;
    }

    function watchYouTubeVolume(main) {
        if (!media.has(main)) {
            if (youtubeVolumeTimer !== null) clearInterval(youtubeVolumeTimer);
            youtubeVolumeTimer = null;
        } else if (youtubeVolumeTimer === null) {
            youtubeVolumeTimer = setInterval(() => {
                const element = mainVideo();
                const entry = media.get(element);
                if (!entry) {
                    report();
                    return;
                }
                const state = readYouTubeVolume(element);
                if (state && (state.volume !== entry.volume || state.muted !== entry.muted)) report();
            }, 500);
        }
    }

    function report() {
        const items = [];
        const main = mainVideo();
        lastTitle = document.title;
        for (const [element, entry] of media) {
            if (!element.isConnected || element.ended || element.currentSrc !== entry.source || !isTarget(element, main)) {
                media.delete(element);
                continue;
            }
            const metadata = element === main || media.size === 1 ? navigator.mediaSession?.metadata : null;
            const slider = element === main ? readYouTubeVolume(element) : null;
            entry.volume = slider?.volume ?? Math.round(element.volume * 100);
            entry.muted = slider?.muted ?? element.muted;
            items.push({
                token: entry.token, playing: !element.paused,
                title: element.getAttribute("aria-label") || metadata?.title || document.title,
                art: artwork(element, main, metadata),
                artist: String(metadata?.artist || (element === main
                    ? document.querySelector("#owner ytd-channel-name a")?.textContent?.trim() : "") || "").slice(0, 150),
                canToggle: true,
                volume: entry.volume, muted: entry.muted,
                primary: element === main,
            });
        }
        if (!items.length) removals.disconnect();
        watchYouTubeVolume(main);
        api.runtime.sendMessage({ kind: "media", items }).catch(() => {});
    }

    function onMedia(event) {
        const element = event.target;
        if (!(element instanceof HTMLMediaElement)) return;
        const main = mainVideo();
        if (!isTarget(element, main)) {
            if (media.delete(element)) report();
            return;
        }
        const existing = media.get(element);
        if (event.type === "play" || event.type === "playing" ||
            (element === main && (event.type === "loadedmetadata" || event.type === "volumechange")
                && element.currentSrc && element.readyState > 0)) {
            if (!existing || existing.source !== element.currentSrc) {
                if (media.size === 0)
                    removals.observe(document.documentElement, { childList: true, subtree: true });
                media.set(element, { token: crypto.randomUUID?.() ?? String(Math.random()), source: element.currentSrc });
            }
        } else if (!existing) {
            return;
        } else if (event.type === "emptied" || event.type === "ended") {
            media.delete(element);
        }
        report();
    }

    for (const name of ["play", "playing", "pause", "volumechange", "loadedmetadata", "ended", "emptied"]) {
        document.addEventListener(name, onMedia, true);
    }
    addEventListener("pagehide", () => {
        media.clear();
        report();
    });
    function registerPlayingMedia() {
        const main = mainVideo();
        if (main?.currentSrc && !main.ended) {
            onMedia({ type: "loadedmetadata", target: main });
            return;
        }
        for (const element of document.querySelectorAll("video, audio")) {
            if (!element.paused && !element.ended) onMedia({ type: "playing", target: element });
        }
    }
    addEventListener("pageshow", registerPlayingMedia);
    registerPlayingMedia();

    api.runtime.onMessage.addListener(message => {
        const toggle = message.kind === "toggle-playback";
        if (!toggle && (message.kind !== "set-volume" ||
            !Number.isInteger(message.volume) || message.volume < 0 || message.volume > 100)) return;
        const main = mainVideo();
        for (const [element, entry] of media) {
            if (entry.token !== message.token || !element.isConnected ||
                element.currentSrc !== entry.source || !isTarget(element, main)) continue;
            if (toggle) {
                if (element.paused)
                    element.play().catch(() => {});
                else
                    element.pause();
                report();
                break;
            }
            const handled = youtube && !element.dispatchEvent(new CustomEvent("islu-youtube-set-volume", {
                cancelable: true, bubbles: true, detail: String(message.volume),
            }));
            if (!handled) {
                element.volume = message.volume / 100;
                if (message.volume > 0) element.muted = false;
            }
            report();
            break;
        }
    });
})();
