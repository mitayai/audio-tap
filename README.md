# audio-tap

A small bash script that creates virtual audio devices on Linux, for sampling and for playing
sounds into them. No kernel driver is involved, and nothing is recorded unless you run `sample`.

- **`out`**, the output tap: a virtual output. Audio sent into it passes through to your speakers
  or headset.
- **`in`**, the input tap: a virtual microphone (shown as **AudioTapMic**) that carries your real
  microphone plus any audio you play into it. Applications record from it.

## Requirements

- Linux with **PipeWire** as the audio server, including its PulseAudio server (`pipewire-pulse`)
  and a session manager (tested with WirePlumber). Plain PulseAudio will not work for the input tap,
  which depends on PipeWire.
- **bash 4 or later** (the script uses `mapfile` and `compopt`). Only the version below was tested.
- These commands:

| Command | Used for | Ubuntu package |
|---|---|---|
| `pactl` 16 or later (needs JSON output) | creating devices, routing | `pulseaudio-utils` |
| `paplay`, `parecord` | `play` and `sample` | `pulseaudio-utils` |
| `pw-link` | wiring the input tap | `pipewire-bin` |
| `jq` | reading `pactl` output | `jq` |
| `ffmpeg` | printing the level of a sample | `ffmpeg` |
| `column` | formatting `list` | `bsdextrautils` |
| `awk`, `timeout`, `date`, `grep` | general scripting | normally preinstalled |
| bash-completion (optional) | loading Tab completion automatically | `bash-completion` |

On Ubuntu:

```bash
sudo apt install pipewire-pulse wireplumber pipewire-bin pulseaudio-utils jq ffmpeg bsdextrautils bash-completion
```

The minimum versions above come from the features used. Older setups have not been tried.

## Tested environment

Tested on 2026-11-26 on one machine, with exactly these versions:

| Component | Version |
|---|---|
| Operating system | Ubuntu 26.04.1 LTS, x86_64, GNOME |
| Kernel | 7.0.0-44-generic |
| bash | 5.3.9 |
| PipeWire, pipewire-pulse, pw-link | 1.6.2 (`1.6.2-1ubuntu1.2`) |
| WirePlumber | 0.5.13 |
| pactl, paplay, parecord | 17.0 |
| jq | 1.8.1 |
| ffmpeg | 8.0.1 |
| column (util-linux) | 2.41.3 |
| awk | GNU Awk 5.3.2 |
| timeout | uutils coreutils 0.10.0 |
| bash-completion | 2.16.0 |

What was tested:

- Both taps with silent stand-in devices in place of the speakers and microphone: starting,
  stopping, routing, `play`, `sample`, and the input tap with stereo and mono microphones.
- Bash Tab completion, by pressing Tab in an interactive shell.
- Starting and stopping the output tap on a real USB headset, checked by ear with an earlier
  version of the script.

Not tested:

- The input tap with a real microphone or in a voice chat.
- Listening to a live application routed through the output tap.
- Other distributions, other versions, plain PulseAudio, `mawk`, Bluetooth audio.
- zsh and fish (no completion is provided for them).

## Installation

From a clone of this repository:

```bash
install -D -m 755 audio-tap ~/.local/bin/audio-tap
```

Make sure `~/.local/bin` is on your `PATH`.

## Usage

Record what an application plays:

```bash
audio-tap out start
audio-tap out list
audio-tap out route "APP"
audio-tap out sample 10
audio-tap out stop
```

Play a sound into an application that is recording:

```bash
audio-tap in start
audio-tap in list
audio-tap in route "APP"
audio-tap in play sound.wav
audio-tap in stop
```

Both `out` and `in` take the same commands:

| Command | Effect |
|---|---|
| `start` | Create the tap |
| `list` | List the applications that can be routed right now |
| `route APP` | Move an application onto the tap |
| `unroute APP` | Move it back to the default device |
| `play FILE` | Play a sound file into the tap at full level |
| `sample [SECS] [FILE]` | Record 1 to 600 seconds (default 5) to a WAV file and print its level |
| `status` | Show whether the tap is running and what is routed to it |
| `stop` | Move applications back and remove the tap |

Options for `start`:

- `audio-tap out start --silent` does not pass audio to the speakers.
- `audio-tap in start --no-voice` does not mix in your real microphone.

`audio-tap completion bash` prints the Tab completion script.

Notes:

- Some applications need **AudioTapMic** chosen in their own audio settings instead of `route`.
- **Anyone listening to an application on the input tap hears what you play into it.** You do not
  hear it yourself.
- The input tap mixes in the default microphone at the time of `start`. If you change or unplug
  the microphone, run `in stop` and `in start` again.
- Without `FILE`, `sample` saves to `$XDG_RUNTIME_DIR` (or `/tmp`), which does not survive a reboot.
  The taps are also gone after a reboot.
- Recording other people, for example voice chat, may need their consent where you live.

## Building packages

```bash
packaging/build.sh
```

This writes to `dist/`: a source tarball, a `.deb`, an Arch `PKGBUILD`, an RPM spec (and the
`.rpm` itself when `rpmbuild` is installed) and `SHA256SUMS`. To check files against the checksums:

```bash
cd dist && sha256sum -c SHA256SUMS
```

Packages install Tab completion for you.

A GitHub Actions workflow builds the packages and installs them in Debian, Ubuntu, Fedora,
openSUSE Tumbleweed and Arch containers. It checks files, dependencies and Tab completion, not
audio.

## Tab completion (bash)

With the `bash-completion` package, then open a new shell:

```bash
mkdir -p ~/.local/share/bash-completion/completions
audio-tap completion bash > ~/.local/share/bash-completion/completions/audio-tap
```

Without that package, add this line to `~/.bashrc`:

```bash
source <(audio-tap completion bash)
```

## License

Copyright (C) 2026 mitayai. Licensed under the [GNU General Public License, version 3](LICENSE)
(GPL-3.0-only). It comes with no warranty.
