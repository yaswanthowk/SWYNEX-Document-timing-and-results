# Simulation report

Digital controller (simulated practice project), SWYNEX Task 4.

> **Scope.** This report covers functional simulation and an *assumed* delay model. It is **not physical signoff**. No cell library, layout, device or measured delay was used, and no number here should be used to set a clock frequency.

## 1. Summary

| Question | Answer | Evidence |
|---|---|---|
| Does the design give the expected outputs? | Yes. 16 of 16 practice rows match, and 263 checks ran with 0 failures. | [Functional log](../output/simulation-log.txt) |
| Does it still work with the assumed delays? | Yes. The same 263 checks pass on the delay model. | [Delay-model log](../output/delay-model/simulation-log.txt) |
| How long does the output take to settle? | At most 3 ns in the assumed model. | [Timing log](../output/timing-log.txt) |
| Can the output glitch? | Yes. 13 of 240 input changes cause a short false pulse. | [Glitch list](../output/glitches.csv) |
| When is it safe to read the output? | After 3 ns in the assumed model. The testbench reads at 5 ns. | [Sampling sweep](../output/sampling-sweep.csv) |

## 2. What was simulated

```
out = (NOT reset) AND enable AND input_a AND input_b
```

| Version | File | Delay | Purpose |
|---|---|---|---|
| Design | `rtl/digital_controller.v` | None | The approved Task 2 module, unchanged |
| Delay model | `sim/digital_controller_delay.v` | 1 ns per cell (assumed) | Shows how delay would affect the waveform |

The delay model uses the three logic cells that Yosys produced from the design in Task 2:

| Cell | Function | Inputs |
|---|---|---|
| 1 | `n0 = enable AND NOT reset` | `enable`, `reset` |
| 2 | `n1 = NOT (n0 AND input_a)` | cell 1, `input_a` |
| 3 | `out = input_b AND NOT n1` | cell 2, `input_b` |

## 3. Waveforms

### 3.1 The 16 practice cases

![Waveform of the 16 practice cases for the design and the delay model](../output/waveform-practice.png)

- Each case lasts 10 ns. T01 to T16 follow the order in `practice-data.csv`.
- `out` is 1 only in T08, when `reset = 0`, `enable = 1` and both data inputs are 1.
- The delay model gives the same result 1 ns later. At T08 only `input_b` changes, and it passes through one cell.
- The gray block at the start is the time before the delay model has a known output.

### 3.2 Delay and glitch, close up

![Left: enable to out takes 3 ns. Right: a 2 ns glitch when reset and input_b rise together](../output/waveform-timing.png)

- **Left:** `enable` rises at 2 ns and `out` follows at 5 ns. The signal passes through three cells.
- **Right:** `reset` and `input_b` rise together. `input_b` reaches the output after one cell, but `reset` needs three. For 2 ns the output is wrongly 1.

## 4. Timing results (assumed model)

### 4.1 Delay of each path

| Input | Cells to `out` | Expected | Observed, rising | Observed, falling | Result |
|---|---|---|---|---|---|
| `reset` | 3 | 3 ns | 3 ns | 3 ns | PASS |
| `enable` | 3 | 3 ns | 3 ns | 3 ns | PASS |
| `input_a` | 2 | 2 ns | 2 ns | 2 ns | PASS |
| `input_b` | 1 | 1 ns | 1 ns | 1 ns | PASS |

The longest paths start at `reset` and `enable`.

### 4.2 Reading the output too early

All 240 changes between two input combinations were applied, and the output was read at six different times.

| Output read after | Wrong readings | Expected | Result |
|---|---|---|---|
| 0.5 ns | 30 of 240 | Some | PASS |
| 1.5 ns | 28 of 240 | Some | PASS |
| 2.5 ns | 24 of 240 | Some | PASS |
| 3.5 ns | 0 of 240 | None | PASS |
| 4.5 ns | 0 of 240 | None | PASS |
| 5.5 ns | 0 of 240 | None | PASS |

Expected behavior: errors must appear before 3 ns and disappear after it. That is what was observed.

### 4.3 Glitches

13 of the 240 changes give an extra pulse of 1 or 2 ns while the final output stays 0. All 13 start with `reset = 0` and `enable = 1`, and at least two inputs change at the same moment. The final value is always correct.

## 5. Validation cases

The test IDs come from the supplied template. They are separate from practice records T01–T03, which happen to use the same labels.

| Test | Case | Expected | Observed | Result | Evidence |
|---|---|---|---|---|---|
| T01 | Normal input | 16 of 16 practice rows match | 16 of 16 match | PASS | `practice-data-results.csv`, log `[PRACTICE]` |
| T02 | Missing or empty input | S01: `INVALID_MISSING:input_b`; S02: `INVALID_MISSING:reset` | Same as expected | PASS | `synthetic-results.csv`, log `[SYNTHETIC]` |
| T03 | Constraint violation | S03: `INVALID_VALUE:enable`; S04: `INVALID_VALUE:input_a` | Same as expected | PASS | `synthetic-results.csv`, log `[SYNTHETIC]` |

Machine-readable version: [`output/validation-results.csv`](../output/validation-results.csv). The delay model gives the same three results in [`output/delay-model/validation-results.csv`](../output/delay-model/validation-results.csv).

## 6. Timing assumptions

| ID | Assumption | Basis |
|---|---|---|
| A1 | The design has no clock. | The supplied data has no clock field. |
| A2 | Every cell takes 1 ns, rising and falling. | Illustrative value chosen for this report. It has no physical source. |
| A3 | Wires have no delay. | No layout exists. |
| A4 | Inputs change instantly, and changed inputs switch at the same moment. | Simplest case. Real inputs arrive at slightly different times. |
| A5 | Each input combination is held for 10 ns, and the output is read after 5 ns. | Simulation choice. It leaves 2 ns after the slowest assumed settling time. |
| A6 | The cells and their order are those from the generic Yosys result. | Another tool or library may choose different cells. |
| A7 | Valid inputs are 0 and 1, and an empty value is an error. | The supplied data and the learning guide. |

**If a clock is added later,** the output should be stored in a register, so that glitches do not matter. The usual condition would be:

```
clock period >= register output delay + logic delay + register setup time
```

Only the logic delay has a value here, and it is an assumed one. The other two depend on the chosen technology, so no clock frequency is claimed.

## 7. Decisions

| ID | Decision | Reason |
|---|---|---|
| D1 | Keep the design free of delays and put them in a separate model. | Synthesis ignores `#` delays, so they do not belong in the design file. |
| D2 | Use the same delay for every cell. | It makes each delay easy to check: the number of cells times 1 ns. |
| D3 | Read the output at x.5 ns in the sweep. | The model changes only at whole nanoseconds, so there is no doubt which value is read. |
| D4 | Run the full Task 3 testbench on both versions. | It shows that the delays do not change the final results. |

## 8. Limitations

- **L1. The delays are assumed.** Real delays depend on the technology, voltage, temperature, load and wiring.
- **L2. No static timing analysis was done,** and no setup or hold check applies, because the design has no registers.
- **L3. The glitch count belongs to this cell arrangement.** A different arrangement could give a different count.
- **L4. One source of expected values.** The logic and the checks both come from the same 16 rows.
- **L5. `enable = 0` forcing the output to 0 is still an assumption** carried over from Task 1.
- **L6. One simulator.** Everything was run with Icarus Verilog 12.0 only.

## 9. Timing log

```
SWYNEX Task 4 - timing study log
Assumed model: 1 ns per cell, no wire delay. Not signoff timing.
[PATHS] delay from each input to the output
  reset -> out rising   cells=3 expected=3 ns observed=3 ns  PASS
  reset -> out falling  cells=3 expected=3 ns observed=3 ns  PASS
  enable -> out rising   cells=3 expected=3 ns observed=3 ns  PASS
  enable -> out falling  cells=3 expected=3 ns observed=3 ns  PASS
  input_a -> out rising   cells=2 expected=2 ns observed=2 ns  PASS
  input_a -> out falling  cells=2 expected=2 ns observed=2 ns  PASS
  input_b -> out rising   cells=1 expected=1 ns observed=1 ns  PASS
  input_b -> out falling  cells=1 expected=1 ns observed=1 ns  PASS
[SETTLING] all changes between two input combinations
  240 changes, final output correct in all: PASS
  slowest settling expected=3 ns observed=3 ns, margin before the 5 ns read=2 ns
  changes with a glitch: 13 of 240 (listed in output/glitches.csv)
[SAMPLING] wrong readings if the output is read too early
  read after 0.5 ns: 30 of 240 wrong, expected some  PASS
  read after 1.5 ns: 28 of 240 wrong, expected some  PASS
  read after 2.5 ns: 24 of 240 wrong, expected some  PASS
  read after 3.5 ns: 0 of 240 wrong, expected none  PASS
  read after 4.5 ns: 0 of 240 wrong, expected none  PASS
  read after 5.5 ns: 0 of 240 wrong, expected none  PASS
TIMING STUDY PASS
```
