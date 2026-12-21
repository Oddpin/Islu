# Islu

**A Dynamic Island for Linux, built for Hyprland with Quickshell.**

A small desktop overlay that puts everyday controls and notifications within reach.

## Preview

[![Islu desktop preview](assets/demo/preview.webp)](assets/demo/islu.mp4)

[Watch the full demo (60 FPS)](assets/demo/islu.mp4)

## Features

- Clock, weather, battery and CPU temperature.
- Now playing, media controls and Spotify shortcuts.
- Focus timer, stopwatch, alarms and to-dos.
- Up to four customizable Quick Apps.
- App and system notifications, volume and brightness feedback.
- Time-based backgrounds, adjustable opacity and launch on login.

Hover to expand Islu, scroll to switch tabs. In fullscreen, hover at the top edge.

## Install

Islu requires a Hyprland session and a compatible Quickshell build.

**Arch Linux**

```sh
sudo pacman -Syu --needed unzip quickshell python curl upower pipewire pipewire-audio wireplumber
```

**Ubuntu 26.04 LTS**

```sh
sudo apt update
sudo apt install unzip software-properties-common
sudo add-apt-repository ppa:duxlabs/dux-repo
sudo apt install quickshell python3 curl upower pipewire-audio \
  qml6-module-qtcore qml6-module-qtquick-controls \
  qml6-module-qtquick-effects qml6-module-qtquick-shapes
```

## Run

[Download the ZIP](https://github.com/Oddpin/Islu/archive/refs/heads/main.zip) into Downloads, then run:

```sh
cd ~/Downloads
unzip Islu-main.zip
cd Islu-main
./run -n -d
```

Enable **Settings → Launch on login** for automatic startup with systemd. Run `./run kill` to close Islu.

<details>
<summary>Arch fix for a Qt version mismatch</summary>

```sh
sudo pacman -S --needed base-devel git
cd "$(mktemp -d)"
git clone https://gitlab.archlinux.org/archlinux/packaging/packages/quickshell.git
cd quickshell
makepkg -si
cd ~/Downloads/Islu-main
./run -n -d
```

</details>

## Optional setup

Run setup commands from the Islu folder.

- **Notifications** — Install Dunst, run `./notifications/install-dunst`, and enable **App notifications**.
- **Fullscreen contrast** — Install `grim`.
- **Wi-Fi network names** — Install `wireless_tools` on Arch or `wireless-tools` on Ubuntu.
- **Spotify** — Install and sign in to Spotify. For background launch, install `spotify-launcher` and `xdotool` on supported setups.

<details>
<summary>Manual startup setup</summary>

Run `./autostart/install` on systemd, or add the full path to `run -n` to your Hyprland startup config.

</details>

<details>
<summary>Browser controls and downloads</summary>

1. Run `./browser/volume-bridge install brave chrome`. Use just `brave` or `chrome` for one browser.
2. Open your browser's extensions page and enable **Developer mode**.
3. Select **Load unpacked**, choose `browser/brave` inside Islu, and reload your video tabs.

Reload the extension after updates. Allow downloads access for download notifications.

</details>

<details>
<summary>Volume and brightness shortcuts</summary>

For feedback at 0% and 100%, call `controls/show-feedback` from your keybinding script after adjusting the level. Pass the current percentage and mute state for volume.

```sh
./controls/show-feedback volume 100 false
./controls/show-feedback brightness 0
```

Use the full script path in your keybindings.

</details>

## Privacy

Weather uses Open-Meteo and IPWho.is for automatic location. You can set a city manually. Screen contrast sampling, browser media, download notifications, and control feedback stay local.

## License

[MIT](LICENSE) for the source code. The bundled fonts have their own [licenses](assets/fonts).
