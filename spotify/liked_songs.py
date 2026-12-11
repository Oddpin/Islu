"""Play Liked Songs in Spotify."""
import json
import os
from pathlib import Path
import subprocess
import sys
from urllib.parse import quote


def collection_uri(config):
    with (config / "spotify/prefs").open() as prefs:
        for line in prefs:
            key, _, value = line.partition("=")
            if key == "autologin.canonical_username":
                user = json.loads(value)
                if isinstance(user, str) and user.strip():
                    return "spotify:user:" + quote(user, safe="") + ":collection"
    raise ValueError("Spotify has no signed-in account")


if __name__ == "__main__":
    try:
        config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
        uri = collection_uri(config)
        result = subprocess.run(["busctl", "--user", "--timeout=6s", "call", sys.argv[1],
                                 "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player",
                                 "OpenUri", "s", uri], timeout=8, capture_output=True)
        sys.exit(result.returncode)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        sys.exit(1)
