# SWYNEX-Document-timing-and-results

Task 4 of the SWYNEX Technologies VLSI Design Internship: a simulation report for a **simulated** digital controller, with waveforms, timing assumptions and validation evidence.

**Read the report: [docs/simulation-report.md](docs/simulation-report.md)**

All data here is fictional or synthetic. The delays are assumed, and nothing here is physical signoff.

## Result

![Left: enable to out takes 3 ns. Right: a 2 ns glitch when reset and input_b rise together](output/waveform-timing.png)

| Finding | Result |
|---|---|
| Functional checks on the design | 263 run, 0 failed |
| The same checks on the assumed delay model | 263 run, 0 failed |
| Slowest settling time (assumed 1 ns per cell) | 3 ns |
| Input changes that cause a short glitch | 13 of 240 |
| Wrong readings if the output is read after 2.5 ns | 24 of 240 |
| Wrong readings if the output is read after 3.5 ns | 0 of 240 |

Validation template:

| Test | Expected | Observed | Result |
|---|---|---|---|
| T01 Normal input | 16 of 16 practice rows match | 16 of 16 match | PASS |
| T02 Missing or empty input | S01 and S02 rejected, field named | Rejected, field named | PASS |
| T03 Constraint violation | S03 and S04 rejected, field named | Rejected, field named | PASS |

## The project so far

1. [SWYNEX-Specify-logic](https://github.com/yaswanthowk/SWYNEX-Specify-logic): truth table and rules
2. [SWYNEX-Write-Verilog](https://github.com/yaswanthowk/SWYNEX-Write-Verilog): the module
3. [SWYNEX-Simulate-testbench](https://github.com/yaswanthowk/SWYNEX-Simulate-testbench): the testbench
4. This repository: waveforms, timing assumptions and results

## Reproduce the results

| Tool | Version used | Needed for |
|---|---|---|
| Icarus Verilog | 12.0 | Simulation (required) |
| Python | 3.13 | Running all simulations with one command |
| matplotlib | 3.11.2 | Drawing the figures (optional) |

From the repository folder:

```
python scripts/run_all.py
python scripts/plot_waveforms.py
```

The first command ends with:

```
Functional test, design        PASS
Functional test, delay model   PASS
Timing study                   PASS
RUN_ALL PASS
```

Without Python, run the simulations directly:

```
iverilog -g2005 -o sim.vvp rtl/digital_controller.v tb/tb_digital_controller.v
vvp sim.vvp
iverilog -g2005 -DDUT=digital_controller_delay -o model.vvp sim/digital_controller_delay.v tb/tb_digital_controller.v
vvp model.vvp +out=output/delay-model
iverilog -g2005 -o timing.vvp rtl/digital_controller.v sim/digital_controller_delay.v tb/tb_timing.v
vvp timing.vvp
```

## Original-to-output workflow

| Step | Input | Action | Output |
|---|---|---|---|
| 1 | `practice-data.csv`, Task 2 module | Functional simulation | `output/simulation-log.txt`, `output/practice-data-results.csv` |
| 2 | `synthetic-cases.csv` | Check that invalid records are rejected | `output/synthetic-results.csv` |
| 3 | Delay model | Repeat steps 1 and 2 | `output/delay-model/` |
| 4 | Both versions | Measure delays, glitches and reading times | `output/timing-log.txt`, `path-delays.csv`, `glitches.csv`, `sampling-sweep.csv` |
| 5 | `output/timing.vcd` | Draw the figures | `output/waveform-practice.png`, `output/waveform-timing.png` |
| 6 | `validation-template.csv` | Record the results | `output/validation-results.csv` |

**Changes to the supplied data:** none. The files in `input/original/` are exact copies. Results go to new files.

## Repository contents

```
SWYNEX-Document-timing-and-results/
├── README.md
├── docs/simulation-report.md         the report
├── rtl/digital_controller.v          design, unchanged from Task 2
├── sim/digital_controller_delay.v    assumed 1 ns-per-cell model (simulation only)
├── tb/
│   ├── tb_digital_controller.v       functional testbench from Task 3
│   └── tb_timing.v                   timing study
├── input/
│   ├── original/                     supplied CSV files, unchanged
│   └── synthetic/                    four invalid records made for this project
├── output/                           logs, results, waveforms
└── scripts/                          run-everything and figure scripts
```

## Limitations

- The 1 ns cell delay is an illustrative assumption, not a library or measured value.
- No clock, layout, device or static timing analysis is involved.
- Expected values come only from the 16 supplied rows.

The full list is in [the report](docs/simulation-report.md#8-limitations).
