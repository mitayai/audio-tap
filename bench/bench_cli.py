# How long audio-tap commands take. Starts and stops taps silently; refuses if one is running.
# SPDX-License-Identifier: GPL-3.0-only
import subprocess, sys, time, statistics as st, os
for side in ("out", "in"):
    if "not running" not in subprocess.run(["audio-tap", side, "status"], capture_output=True, text=True).stdout:
        sys.exit(f"the {side} tap is running; stop it first")
cmds = [("bash startup only (usage)", ["audio-tap"]), ("one pactl call", ["pactl","list","short","sinks"]),
        ("out status (off)", ["audio-tap","out","status"]), ("out list", ["audio-tap","out","list"]),
        ("Tab app names", ["audio-tap","out","list","--names"])]
def run(c):
    t=time.perf_counter(); r0=os.times()
    subprocess.run(c, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    r1=os.times()
    return (time.perf_counter()-t)*1000, ((r1.children_user+r1.children_system)-(r0.children_user+r0.children_system))*1000
def report(name, samples):
    w=sorted(s[0] for s in samples); print(f"{name:28} median {st.median(w):6.1f} ms  p95 {w[int(.95*(len(w)-1))]:6.1f} ms  client CPU {st.mean(s[1] for s in samples):6.1f} ms")
for n,c in cmds: report(n,[run(c) for _ in range(40)])
a,b=[],[]
for _ in range(15):
    a.append(run(["audio-tap","out","start","--silent"])); b.append(run(["audio-tap","out","stop"]))
report("out start --silent", a); report("out stop", b)
a,b=[],[]
for _ in range(15):
    a.append(run(["audio-tap","in","start","--no-voice"])); b.append(run(["audio-tap","in","stop"]))
report("in start --no-voice", a); report("in stop", b)
