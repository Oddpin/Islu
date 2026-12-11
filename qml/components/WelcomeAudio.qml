import Quickshell.Io

Process {
    id: player

    required property string path
    property string role: "Speech"
    property real volume: 0.75

    command: ["sh", "-c", `
        [ -r "$1" ] || exit 0
        if command -v pw-play >/dev/null; then
            exec pw-play --media-role="$2" --volume="$3" "$1"
        fi
        if command -v paplay >/dev/null; then
            exec paplay --volume="$4" "$1"
        fi
    `, "islu-welcome-audio", player.path, player.role, String(player.volume), String(Math.round(player.volume * 65536))]
}
