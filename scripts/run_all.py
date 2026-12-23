"""Run every simulation used in the report.

    python scripts/run_all.py

Needs Python 3.8+ and Icarus Verilog (iverilog and vvp on the PATH).
  1. Functional testbench on the design            -> output/
  2. Same testbench on the assumed delay model     -> output/delay-model/
  3. Timing study                                  -> output/
"""
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RTL = "rtl/digital_controller.v"
MODEL = "sim/digital_controller_delay.v"
FUNCTIONAL = "tb/tb_digital_controller.v"
TIMING = "tb/tb_timing.v"

RUNS = [
    ("Functional test, design", [RTL, FUNCTIONAL], [], [], "OVERALL PASS"),
    ("Functional test, delay model", [MODEL, FUNCTIONAL], ["-DDUT=digital_controller_delay"],
     ["+out=output/delay-model"], "OVERALL PASS"),
    ("Timing study", [RTL, MODEL, TIMING], [], [], "TIMING STUDY PASS"),
]


def main():
    (ROOT / "output" / "delay-model").mkdir(parents=True, exist_ok=True)
    summary = []
    with tempfile.TemporaryDirectory() as build:
        image = str(Path(build) / "sim.vvp")
        for name, sources, defines, plusargs, wanted in RUNS:
            subprocess.run(["iverilog", "-g2005", "-Wall", *defines, "-o", image, *sources],
                           cwd=ROOT, check=True)
            text = subprocess.run(["vvp", image, *plusargs], cwd=ROOT, check=True, text=True,
                                  stdout=subprocess.PIPE).stdout
            print("=== " + name + "\n" + text)
            summary.append((name, wanted in text.splitlines()))
    for name, passed in summary:
        print("%-30s %s" % (name, "PASS" if passed else "FAIL"))
    everything = all(passed for _, passed in summary)
    print("RUN_ALL " + ("PASS" if everything else "FAIL"))
    return 0 if everything else 1


if __name__ == "__main__":
    sys.exit(main())
