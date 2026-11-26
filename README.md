# audio-tap

A small bash script that creates a virtual audio output ("the tap") on Linux. Audio sent into it
passes through to your speakers or headset, and can be recorded as samples when you ask. No kernel
driver is involved, and nothing is recorded unless you run `sample`.

## Requirements

- PipeWire with its PulseAudio server (`pipewire-pulse`)
- `pactl`, `paplay` and `parecord` (Ubuntu package `pulseaudio-utils`)
- `jq`, `ffmpeg` and `column` (Ubuntu package `bsdextrautils`)

Tested on Ubuntu 26.04 with PipeWire 1.6.2 and bash 5.3. Plain PulseAudio has not been tested.

## Installation

From a clone of this repository:

```bash
install -D -m 755 audio-tap ~/.local/bin/audio-tap
```

Make sure `~/.local/bin` is on your `PATH`.

## Usage

```bash
audio-tap start
audio-tap list
audio-tap route "APP"
audio-tap sample 10
audio-tap stop
```

| Command | Effect |
|---|---|
| `start [--silent]` | Create the tap. `--silent` does not pass audio to the speakers |
| `list` | List the applications that can be routed right now |
| `route APP` | Send an application's audio through the tap |
| `unroute APP` | Send it back to the default output |
| `play FILE` | Play a sound file into the tap at full level |
| `sample [SECS] [FILE]` | Record 1 to 600 seconds (default 5) to a WAV file and print its level |
| `status` | Show whether the tap is running and what is routed to it |
| `stop` | Move audio back and remove the tap |
| `completion bash` | Print the Tab completion script |

Without `FILE`, `sample` saves to `$XDG_RUNTIME_DIR` (or `/tmp`), which does not survive a reboot.
The tap itself is also gone after a reboot.

Recording other people, for example voice chat, may need their consent where you live.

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
