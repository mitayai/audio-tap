# Benchmark results

## Baseline: 2026-11-26, commit 277cd7e

Intel i5-12600 (12 threads, `powersave` governor), Ubuntu 26.04.1, PipeWire 1.6.2, 48 kHz.
One machine, one session, with a game also playing audio. All devices were silent stand-ins.

Run with:

```bash
python3 bench/bench_cli.py
python3 bench/bench_audio.py
```

### Command time (40 runs each; start and stop, 15)

| Command | Median | 95th percentile | CPU in client processes |
|---|---|---|---|
| usage text (bash startup) | 3.8 ms | 4.2 ms | 3.5 ms |
| one `pactl` call, for comparison | 3.4 ms | 4.0 ms | 1.8 ms |
| `out status` (off) | 6.8 ms | 7.5 ms | 6.0 ms |
| Tab completion of app names | 6.9 ms | 7.3 ms | 8.0 ms |
| `out list` | 15.9 ms | 16.6 ms | 15.5 ms |
| `out start --silent` | 11.3 ms | 12.5 ms | 7.3 ms |
| `out stop` | 24.5 ms | 25.6 ms | 22.0 ms |
| `in start --no-voice` | 29.5 ms | 30.9 ms | 16.7 ms |
| `in stop` | 31.1 ms | 33.1 ms | 24.7 ms |

For scale, `python3 -c pass` took 9.3 ms, and 20.3 ms with `argparse`, `json` and `subprocess`.

### Added delay (10 clicks each, identical every time)

| Layout | Added delay |
|---|---|
| `out`, as shipped (loopback, `latency_msec=30`) | 30.00 ms |
| loopback with `latency_msec=5` | 5.00 ms |
| direct `pw-link` from the tap to the output | 0.00 ms |
| `in`, as shipped (mixer to virtual microphone) | 42.67 ms (2048 samples; cause not yet investigated) |

### Audio servers while a tone plays (mean of 3 runs of 15 s)

CPU is the sum for `pipewire`, `pipewire-pulse` and `wireplumber`, as a percentage of one core.
Memory is their combined PSS. "No tap" includes the tone player and the game's stream.

| Layout | CPU | Range | Memory |
|---|---|---|---|
| no tap | 1.93% | 1.73 to 2.07 | 80.1 MB |
| loopback 30 ms (shipped `out`) | 2.89% | 2.73 to 3.13 | 89.8 MB |
| loopback 5 ms | 4.22% | 4.13 to 4.27 | 89.9 MB |
| direct link | 1.93% | 1.80 to 2.07 | 81.6 MB |
| shipped `in` (no real microphone) | 2.07% | 1.80 to 2.33 | 81.5 MB |

### Limits

- Real speakers and microphones add their own delay, which is not measured.
- The `in` layout was measured without the real microphone link.
- A direct link would not follow a change of default output, which the loopback does.
