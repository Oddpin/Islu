# Islu

Islu is a Dynamic Island for Linux desktops running Hyprland. It puts the clock, weather, media controls, a focus timer, to-dos, and notifications in one small pill. Hover to open it and scroll to switch tabs. In fullscreen, hover at the top edge.

## Demo

https://github.com/user-attachments/assets/29779035-d9c0-45bd-99eb-a67258312a19

## Install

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

Download **Code → Download ZIP** into Downloads.

```sh
cd ~/Downloads
unzip Islu-main.zip
cd Islu-main
./run -n -d
```

Islu says hi on your first launch. Once is enough. To close it, run `./run kill`.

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

Run these commands from the Islu folder.

- **Open on startup** — Choose **Allow** after the welcome tour or use **Settings → Startup**. On systemd, you can also run `./autostart/install` manually. For other Hyprland setups, add the full path to `run -n` to your startup config.
- **Dunst notifications** — Run `./notifications/install-dunst`, then turn on **Notifications** in Islu Settings.

### Brave and Chrome video volume

1. Run `./browser/volume-bridge install brave chrome`. Use just `brave` or `chrome` for one browser.
2. Open `brave://extensions` or `chrome://extensions` and enable **Developer mode**.
3. Click **Load unpacked**, pick `browser/brave` inside Islu, and reload your video tabs.

## Privacy

Automatic weather location uses your public IP through IPWho.is. You can choose a city in Settings instead. Weather and city search use Open-Meteo.

## License

[MIT](LICENSE) for the source code. The bundled fonts have their own [licenses](assets/fonts).

Intro narration by elevenlabs.io
