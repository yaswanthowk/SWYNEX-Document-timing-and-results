"""Draw the report figures from output/timing.vcd.

    python scripts/plot_waveforms.py

Needs Python 3.8+ and matplotlib. Run after scripts/run_all.py.
Writes output/waveform-practice.png and output/waveform-timing.png.
"""
import re
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

OUT = Path(__file__).resolve().parent.parent / "output"
INPUTS = ["reset", "enable", "input_a", "input_b"]
LABELS = {"out_rtl": "out (no delay)", "out_delay": "out (1 ns cells)"}
COLORS = {"out_rtl": "#15803d", "out_delay": "#c2410c"}
SIGNALS = INPUTS + ["out_rtl", "out_delay"]
STEP = 1.5                                # vertical distance between signals

ids, changes, now = {}, {}, 0.0
for text in (OUT / "timing.vcd").read_text().splitlines():
    var = re.match(r"\$var \w+ 1 (\S+) (\w+)", text)
    if var:
        ids[var.group(1)] = var.group(2)
        changes[var.group(2)] = []
    elif re.match(r"#\d+$", text):
        now = int(text[1:]) / 1000        # ps to ns
    elif re.match(r"[01xz]\S+$", text) and text[1:] in ids:
        changes[ids[text[1:]]].append((now, text[0]))


def window(mark):
    """Start and end time of a marked window."""
    start = [t for t, v in changes[mark] if v == "1"][0]
    end = [t for t, v in changes[mark] if v == "0" and t > start][0]
    return start, end


def edges(name, start, end):
    return [t for t, _ in changes[name] if start < t <= end]


def draw(axis, start, end):
    for index, name in enumerate(reversed(SIGNALS)):
        base = index * STEP
        points = {}
        for t, v in changes[name]:
            if t <= start:
                points[start] = v         # value when the window opens
            elif t < end:
                points[t] = v
        runs = sorted(points.items()) + [(end, None)]
        color = COLORS.get(name, "#1d4ed8")
        previous = None
        for (t, v), (following, _) in zip(runs, runs[1:]):
            if v in "xz":                 # not known yet
                axis.fill_between([t - start, following - start], base, base + 1,
                                  color="#d4d4d8", linewidth=0)
                previous = None
                continue
            level = base + int(v)
            if previous is not None and previous != level:
                axis.plot([t - start] * 2, [previous, level], color=color, linewidth=2.2)
            axis.plot([t - start, following - start], [level] * 2, color=color, linewidth=2.2)
            previous = level
    axis.set_xlim(0, end - start)
    axis.set_yticks([(len(SIGNALS) - 1 - i) * STEP + 0.5 for i in range(len(SIGNALS))])
    axis.set_yticklabels([LABELS.get(s, s) for s in SIGNALS], fontsize=11, family="monospace")
    axis.tick_params(axis="y", length=0)
    axis.set_xlabel("Simulation time (ns)")
    for side in ("top", "right", "left"):
        axis.spines[side].set_visible(False)


# Figure 1: all 16 practice cases
fig, axis = plt.subplots(figsize=(12, 6), dpi=150)
draw(axis, 0, 160)
for case in range(16):
    axis.axvline(case * 10, color="#e4e4e7", linewidth=0.8, zorder=0)
    axis.text(case * 10 + 5, 8.8, "T%02d" % (case + 1), ha="center", fontsize=10)
axis.set_ylim(-0.3, 9.2)
axis.set_title("16 practice cases: design and assumed delay model", pad=12)
fig.tight_layout()
fig.savefig(OUT / "waveform-practice.png")

# Figure 2: one path delay and one glitch, close up
fig, (left, right) = plt.subplots(1, 2, figsize=(12, 5.6), dpi=150)

start, end = window("mark_delay")
draw(left, start, end)
cause, effect = edges("enable", start, end)[0], edges("out_delay", start, end)[0]
delay = effect - cause
left.annotate("", xy=(effect - start, 1.2), xytext=(cause - start, 1.2),
              arrowprops={"arrowstyle": "<->", "color": "#18181b"})
left.text(cause - start - 0.15, 1.2, "%g ns" % delay, ha="right", va="center", fontsize=11)
left.set_title("enable to out: %d cells, %g ns" % (3, delay), pad=12)

start, end = window("mark_glitch")
draw(right, start, end)
rise, fall = edges("out_delay", start, end)
right.annotate("%g ns glitch" % (fall - rise),
               xy=(fall - start, 0.6), xytext=(fall - start + 0.8, 0.6),
               va="center", fontsize=11, arrowprops={"arrowstyle": "->", "color": "#18181b"})
right.set_title("reset and input_b rise together: short glitch", pad=12)

for axis, mark in ((left, "mark_delay"), (right, "mark_glitch")):
    axis.set_ylim(-0.3, 8.9)
    axis.set_xticks(range(0, 11))
    axis.grid(axis="x", color="#e4e4e7", linewidth=0.8)
    axis.set_axisbelow(True)
fig.text(0.5, 0.015, "Assumed model: 1 ns per cell, no wire delay. Not physical signoff.",
         ha="center", fontsize=10, color="#52525b")
fig.tight_layout(rect=(0, 0.04, 1, 1))
fig.savefig(OUT / "waveform-timing.png")
print("wrote output/waveform-practice.png and output/waveform-timing.png")
