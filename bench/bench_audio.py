# Silent benchmark: stand-in null sinks only; nothing reaches the headset or uses the microphone.
# It rebuilds each tap layout under "bench_" names: delay added, and audio server CPU and memory.
# Needs numpy. Takes about 4 minutes.
# SPDX-License-Identifier: GPL-3.0-only
import subprocess as sp, time, wave, os, tempfile, statistics as st
import numpy as np
RATE = 48000
os.chdir(tempfile.mkdtemp(prefix="audio-tap-bench-"))   # scratch WAV files
def pactl(*a): return sp.run(["pactl", *a], check=True, capture_output=True, text=True).stdout.strip()
def link(a, b): sp.run(["pw-link", a, b], check=True, capture_output=True)
def ports(): return sp.run(["pw-link", "-io"], capture_output=True, text=True).stdout
def wait_port(p):
    for _ in range(100):
        if p in ports(): return
        time.sleep(0.05)
    raise RuntimeError("no port " + p)
def write(name, data):
    with wave.open(name, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(np.repeat((data * 32767).astype("<i2")[:, None], 2, axis=1).tobytes())
clicks = np.zeros(RATE * 6, np.float32)
for k in range(1, 11): clicks[k * RATE // 2: k * RATE // 2 + 48] = 0.8
write("clicks.wav", clicks)
write("tone60.wav", (0.2 * np.sin(2 * np.pi * 440 * np.arange(RATE * 120) / RATE)).astype(np.float32))

class Setup:
    """entry = where an application plays; out = stand-in speakers"""
    def __init__(self, kind): self.kind, self.mods = kind, []
    def load(self, *a): self.mods.append(pactl("load-module", *a))
    def __enter__(self):
        self.load("module-null-sink", "sink_name=bench_out"); self.entry = "bench_out"
        if self.kind.startswith(("loop", "link")):
            self.load("module-null-sink", "sink_name=bench_tap"); self.entry = "bench_tap"
        if self.kind.startswith("loop"):
            self.load("module-loopback", "source=bench_tap.monitor", "sink=bench_out",
                      "source_dont_move=true", "latency_msec=" + self.kind[4:])
        if self.kind == "link":
            wait_port("bench_out:playback_FL")
            for c in ("FL", "FR"): link(f"bench_tap:monitor_{c}", f"bench_out:playback_{c}")
        if self.kind == "in":
            self.load("module-null-sink", "sink_name=bench_mix"); self.entry = "bench_mix"
            self.load("module-null-sink", "media.class=Audio/Source/Virtual", "sink_name=bench_virt",
                      "channel_map=front-left,front-right")
            wait_port("bench_virt:input_FL")
            for c in ("FL", "FR"): link(f"bench_mix:monitor_{c}", f"bench_virt:input_{c}")
        time.sleep(0.8); return self
    def __exit__(self, *e):
        for m in reversed(self.mods): sp.run(["pactl", "unload-module", m])
        time.sleep(0.5)

def latency(setup):
    far = "bench_virt:capture_FL" if setup.kind == "in" else "bench_out:monitor_FL"
    near = "bench_mix:monitor_FL" if setup.kind == "in" else "bench_tap:monitor_FL"
    rec = sp.Popen(["pw-record", "--rate", str(RATE), "--channels", "2", "--format", "s16",
                    "-P", '{ node.name="latprobe" node.autoconnect=false }', "lat.wav"],
                   stdout=sp.DEVNULL, stderr=sp.DEVNULL)
    wait_port("latprobe:input_FL"); link(near, "latprobe:input_FL"); link(far, "latprobe:input_FR")
    time.sleep(0.5); sp.run(["paplay", "--client-name=audio-tap-bench", "--volume=65536", "--device=" + setup.entry, "clicks.wav"], check=True)
    time.sleep(0.8); rec.send_signal(2); rec.wait()
    with wave.open("lat.wav") as w: d = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, 2)
    def onsets(x):
        idx = np.flatnonzero(np.abs(x.astype(int)) > 4000); out = []
        for i in idx:
            if not out or i - out[-1] > RATE // 4: out.append(i)
        return out
    a, b = onsets(d[:, 0]), onsets(d[:, 1])
    diffs = [(min(b, key=lambda j: abs(j - i)) - i) * 1000 / RATE for i in a if b]
    return diffs

daemons = {n: int(sp.run(["pgrep", "-u", str(os.getuid()), "-x", n], capture_output=True, text=True).stdout.split()[0])
           for n in ("pipewire", "pipewire-pulse", "wireplumber")}
HZ = os.sysconf("SC_CLK_TCK")
def ticks(pid):
    f = open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split(); return (int(f[11]) + int(f[12])) / HZ
def pss(pid):
    return next(int(l.split()[1]) for l in open(f"/proc/{pid}/smaps_rollup") if l.startswith("Pss:"))
def usage(setup, secs=15):
    p = sp.Popen(["paplay", "--client-name=audio-tap-bench", "--device=" + setup.entry, "tone60.wav"])
    time.sleep(2)
    t0 = {n: ticks(i) for n, i in daemons.items()}; s = time.monotonic(); time.sleep(secs); el = time.monotonic() - s
    cpu = {n: (ticks(i) - t0[n]) * 100 / el for n, i in daemons.items()}
    mem = sum(pss(i) for i in daemons.values())
    p.terminate(); p.wait(); return cpu, mem

kinds = ["none", "loop30", "loop5", "link", "in"]
print("== added delay (ms), 10 clicks each")
for k in kinds[1:]:
    with Setup(k) as s:
        d = latency(s)
    print(f"{k:7} n={len(d):2}  median {st.median(d):6.2f}  min {min(d):6.2f}  max {max(d):6.2f}" if d else f"{k:7} no signal")
print("== audio daemons while a tone plays: CPU as % of one core (3 rounds, 15 s each), memory (PSS)")
res = {k: [] for k in kinds}
for r in range(3):
    for k in kinds:
        with Setup(k) as s: res[k].append(usage(s))
for k in kinds:
    total = [sum(c.values()) for c, _ in res[k]]
    per = {n: st.mean(c[n] for c, _ in res[k]) for n in daemons}
    print(f"{k:7} total {st.mean(total):5.2f}% (range {min(total):5.2f}-{max(total):5.2f})  " +
          "  ".join(f"{n} {v:4.2f}" for n, v in per.items()) + f"  | PSS {st.mean(m for _, m in res[k]) / 1024:6.1f} MB")
