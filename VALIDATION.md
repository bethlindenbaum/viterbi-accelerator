# ACS scaling validation — December 1, 2026

The parameterized design was checked for ACS_UNITS = 1, 2, 4, 8, 16, 32
with Icarus Verilog. Each count passes 271 columns in each of three configurations:
W=16/A=32, W=3/A=32, and W=16/A=64. All metrics, survivor bits, addresses,
completion latency, and consecutive-request intervals are checked. The unchanged
ACS unit test passes 4,096 exhaustive cases. Compute writes and trace indexing
scale with the instantiated lane count. Reset interruption occurs before the
first compute edge, including the single-compute-cycle 32-lane variant.

Each branch's viewer is generated from eight actual RTL requests; the generator
checks all 32 states per request, the lane/cycle assignment, and correspondence
with committed metrics/survivors. No synthesis or Verilator run was performed.
Numbers describe RTL clock periods, not achieved frequency or CPU speedup.

Cross-version check: all 256 metrics and survivor decisions in the eight-request
trace match an independently rerun original `main` (528c849), for every lane count.
Headless Chrome checks passed all eight requests and every slider phase, lane-card
counts, state-grid counts, Back/Next controls, no JavaScript errors, and 390-pixel
viewport overflow checks for all six viewers. The four-lane layout was also
visually inspected. These HTML pages replay recorded RTL rather than execute it.

Previous validation below describes historical four-lane implementations.

---

# Current validation — survivor address pointer (2026-11-28)

Executed `sh scripts/test.sh` with Icarus Verilog after adding the address pointer:

```
PASS ACS: 4096 exhaustive cases
PASS accelerator W=16 A=32: 271 columns, metrics/survivors/addresses and timing
PASS accelerator W=3 A=32: 271 columns, metrics/survivors/addresses and timing
PASS accelerator W=16 A=64: 271 columns, metrics/survivors/addresses and timing
```

The scoreboard checks each completed survivor word and its byte destination,
including base-first behavior, four-byte strides, arbitrary context reloads,
external base changes, ignored busy loads, no early address publication, idle
stability, reset during compute, reconfiguration, and modulo address rollover.
The 64-bit run loads addresses above 4 GiB to detect truncation. Existing metric,
survivor, saturation, warm-up handoff, and latency checks remain enabled.
Compilation produced no warnings. The core latency remains nine periods with a
minimum ten-period interval between accepted requests.

Verilator was not available on PATH in this environment; the updated regression
was not run with Verilator. No synthesis or gem5 integration was performed for
this change. Tests verify address generation, not actual memory writes. Software
or a processor wrapper still has to store the survivor data at the emitted address.

---

# Historical validation — software metric-column handoff (2026-11-09)

Ran `sh scripts/test.sh` with Icarus Verilog after changing the context interface:

```
PASS ACS: 4096 exhaustive cases
PASS accelerator W=16: 269 columns, all metrics/survivors and timing
PASS accelerator W=3: 269 columns, all metrics/survivors and timing
```

The W=16 test computes five warm-up columns in the independent forward-edge
reference, loads the fifth column plus output table, and checks hardware
continuation for 128 symbols. The W=3 run starts from a software-supplied seed
column instead, to isolate deliberate finite-width saturation testing.
Both widths also check 100 arbitrary imported columns/tables, ties, unreachable
paths, overflow, load-over-start priority, ignored starts before configuration,
persistent tables despite input changes, ignored busy loads/starts, atomic
publication, reset abort, reconfiguration, and nine-period completion latency.
Each completed column is checked for all 32 metrics and all 32 survivor bits.
Compilation produced no warnings. The ACS arithmetic is unchanged.

These are simulation-based checks, not formal equivalence. No processor wrapper,
actual RISC-V program, end-to-end traceback, gem5 integration, Vivado synthesis,
placement/routing, or physical timing/power measurement was performed.

---

## Historical validation (prior interface)

# Original validation

Executed with Icarus Verilog 12.0 on 2026-11-02 using `sh scripts/test.sh`.

```
PASS ACS: 4096 exhaustive cases
PASS accelerator W=16: 269 columns, all metrics/survivors and timing
PASS accelerator W=3: 269 columns, all metrics/survivors and timing
```

The accelerator scoreboard independently enumerates forward trellis transitions,
while the RTL computes pairs of incoming predecessors. All 32 metrics and all 32
survivor bits are compared after every completed column. Narrow metrics exercise
saturation and sticky overflow. The test also checks eight compute cycles plus
one commit cycle, atomic publication, latched inputs, ignored busy commands,
initialization priority, nonzero initial state, synchronous reset during computation,
and the one-cycle done pulse. ACS inputs exhaust all 3-bit metrics and all 2-bit
symbols, including ties, infinity and finite overflow.

RTL compilation and behavioral simulation passed without compiler warnings.
Vivado synthesis/implementation and Verilator execution were not run because
those tools are not available in this environment. Their commands are supplied
for local use. No FPGA frequency, resource, power, BER, MATLAB agreement or CPU
speedup is claimed. The testbench validates metric updates; external traceback
and processor integration still require their own verification.

## Visualization update — 2026-11-03

Original regression rerun successfully: 4,096 ACS cases and 269 columns at each
of widths 16 and 3. Trace-enabled width-16 run also passed all 269 columns.
The report generator checked 256 observed ACS results against 256 published
metrics and survivor decisions across the first eight requests. CSV, VCD and
self-contained HTML outputs were generated successfully. No RTL changed.
