function isluYouTubePlayer(target) {
    const player = document.getElementById("movie_player");
    return player && target instanceof HTMLVideoElement && target.matches("video.html5-main-video")
        && player.contains(target) ? player : null;
}

// The slider volume can differ from the element's gain.
document.addEventListener("islu-youtube-read-volume", event => {
    const player = isluYouTubePlayer(event.target);
    if (typeof player?.getVolume !== "function") return;
    const volume = player.getVolume();
    if (!Number.isFinite(volume) || volume < 0 || volume > 100) return;
    event.target.dispatchEvent(new CustomEvent("islu-youtube-volume", {
        detail: JSON.stringify({ volume: Math.round(volume), muted: player.isMuted?.() ?? event.target.muted }),
    }));
}, true);

document.addEventListener("islu-youtube-set-volume", event => {
    const player = isluYouTubePlayer(event.target);
    const level = Number(event.detail);
    if (typeof player?.setVolume !== "function" || !Number.isInteger(level) || level < 0 || level > 100) return;
    if (level > 0) player.unMute?.();
    player.setVolume(level);
    event.preventDefault();
}, true);
