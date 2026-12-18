# Viterbi decoding accelerator for embedded RISC-V processors

[Final report (PDF)](docs/final-report.pdf) · [Presentation slides (PDF)](docs/final-presentation.pdf) · [RTL validation results](VALIDATION.md)

How much parallel hardware is useful when software still handles initialization and traceback?
For our Duke ECE 552 project, we built a SystemVerilog accelerator for the inner loop of a
32-state, rate-1/2 Viterbi decoder (constraint length K = 6). We compared six designs with
one to 32 parallel add-compare-select (ACS) units.

**Four ACS units gave us the best balance of speed and area.** Across four EEMBC datasets,
the four-unit design achieved **6.20× to 7.12× modeled whole-program speedup** over software alone.
On the Gettysburg Address dataset, expanding from four to 32 units saved another 7.5% of
program cycles but increased synthesized accelerator area by 52.7%.

## How decoding works

1. **Software initializes the trellis.** It builds the expected-symbol table, processes the first five received symbols, and hands the resulting path metrics to the accelerator.
2. **Hardware updates all 32 states for each subsequent symbol.** Each ACS unit computes two Hamming distances, adds them to the predecessor path metrics, and selects the lower-cost path. The core retains the new metrics locally and publishes a 32-bit word of survivor decisions with its destination address.
3. **Software reconstructs the message.** The caller saves the survivor words and traces the winning path backward to recover the decoded bits.

[View the four-ACS hardware diagram](docs/viterbi_hardware_diagram_with_address.png)

The default branch contains the four-ACS RTL, standalone testbenches, and trace viewer.
The six variants live on branches `acs-1`, `acs-2`, `acs-4`, `acs-8`, `acs-16`, and `acs-32`.
The final report includes the software and gem5 implementation details.

## Functional verification

- **Standalone RTL.** The ACS testbench passed 4,096 exhaustive small-width cases. An independent trellis model checked all 32 metrics and survivor decisions over 271 column updates per configuration. We tested 16-bit metrics with 32- and 64-bit addresses and 3-bit metrics with 32-bit addresses to exercise saturation.
- **End-to-end decoding.** Aashika Jagadeesh integrated the four-ACS RTL into the EEMBC Viterbi benchmark using a Verilator-generated C++ model. After software traceback, the decoded bits matched the benchmark reference outputs. This end-to-end check covered the four-ACS design only.

The [EEMBC verification harness](https://github.com/bethlindenbaum/eembc-ece-552-full-harness/tree/verilator-and-hamming)
is a private copy of [Aashika's benchmark integration](https://github.com/aashikajaggy/eembc-ece-552-full-harness/tree/verilator-and-hamming).
Access requires repository permission.

## Performance and ASIC synthesis

We compared the software-only decoder with a behavioral model of two custom RISC-V instructions
in gem5's in-order MinorCPU. `VITCFG` loads the initial context and `VITSTEP` processes one symbol.
We modeled each step as 32 divided by the ACS count in compute cycles plus one commit cycle.
The table compares whole-program performance on EEMBC's Gett dataset against a software baseline
of 676,637,616 cycles.

| ACS units | VITSTEP cycles | Program cycles | Speedup | Cell area (µm²) |
|---:|---:|---:|---:|---:|
| 1 | 33 | 119,518,105 | 5.66× | 23,724.96 |
| 2 | 17 | 103,198,220 | 6.56× | 24,129.12 |
| **4** | **9** | **95,038,113** | **7.12×** | **25,186.08** |
| 8 | 5 | 90,958,118 | 7.44× | 27,108.48 |
| 16 | 3 | 88,921,990 | 7.61× | 30,385.44 |
| 32 | 2 | 87,907,381 | 7.70× | 38,457.60 |

With four units, the other datasets yielded 6.70× on Toggle, 6.61× on Ones, and 6.20× on Zeros.
More ACS units shorten the metric update, while initialization, commit, and traceback still take time.

**Cadence Genus** synthesized the accelerator alone using a TSMC 65 nm library and a 370 MHz
clock target. The four-unit design used 5,114 cells. Its 3.5 mW vectorless power estimate assumes
switching activity. The area and power figures exclude the processor and physical layout.

**Clock assumptions matter.** The gem5 results assume a common 1 GHz clock for the CPU and
instruction model. The 370 MHz synthesis target is separate. With a 1 GHz CPU and a 370 MHz
accelerator, the report estimates a Gett speedup of 6.08× for four units.

## Project team

- **Beth Lindenbaum** designed and implemented the RTL, survivor address pointer, six ACS configurations, self-checking testbenches, and hardware visualization.
- **Aashika Jagadeesh** developed benchmark preprocessing and traceback software and integrated Verilator for end-to-end validation.
- **Mia Kaarls** implemented the gem5 instructions, measured benchmark performance, and ran Cadence Genus synthesis and physical characterization.

## Run the RTL tests

From the repository root with Icarus Verilog on PATH:

```sh
sh scripts/test.sh
```

The tests compare every state and survivor for example-code and arbitrary tables,
exercise the five-symbol software handoff (W=16), packed column loads, persistent
output tables, starts before configuration, changing busy inputs, ignored busy
commands, context-load priority, survivor address increments and pairing,
32/64-bit address rollover, idle stability, reset abort, result stability, exact latency, ties, unreachable paths and overflow.
The narrow-width run deliberately saturates. A fatal assertion gives a nonzero exit.

With a recent Verilator that supports timed SystemVerilog testbenches:

```sh
verilator --binary --timing -Wno-fatal --top-module tb_viterbi --Mdir build/obj_dir rtl/*.sv tb/tb_viterbi.sv
./build/obj_dir/Vtb_viterbi
```

Use `-GW=3` for the saturation run; use `--top-module tb_acs` with `tb/tb_acs.sv`
for the ACS test. Use `-GA=64` to test full-width addresses. `-Wno-fatal` permits lint warnings; review them for your tool
version. These tests validate metric computation, not BER or a full decoder.

## Visualize metric-table updates

From this folder run:

```sh
sh scripts/visualize.sh
```

Requires Icarus Verilog (`iverilog` and `vvp`) and Python 3. It runs the existing
16-bit self-checking testbench, records the first eight requests, and generates:

- `build/viterbi_trace.html`: self-contained interactive report; double-click to
  open in a browser. Select a request and use Next/Back or the cycle slider.
- `build/acs_trace.csv`: four actual ACS results per compute edge, with
  predecessor metrics, expected symbols, Hamming distances and survivor choices.
- `build/commits.csv`: all 32 published metrics and survivors after each commit.
- `build/viterbi.vcd`: waveforms for the complete 16-bit test run. Open in a VCD
  viewer if desired; no waveform viewer is needed for the HTML report.

On macOS, after the script finishes:

```sh
open build/viterbi_trace.html
```

The browser report shows the controller sequence, four branch comparisons, the
old/current and pending metric tables, survivor decisions, and the 64-entry
expected-output lookup table. Metrics update; the expected-output table remains
latched until the next context load. These are not FPGA LUT utilization measurements.
At E1–E8 each selected group has just been written to pending storage. At E9 the
new column is published. A dash means no new value for this request yet, not a
claim that the underlying register has been cleared. Candidate sums are displayed
before saturation, and INF denotes the reserved all-ones metric.

To record a different number of requests, after compiling with visualize.sh:

```sh
vvp build/visualize +TRACE=16 +WAVES
python3 scripts/render_trace.py
```

Changing TRACE overwrites the CSV files. WAVES overwrites the VCD. Omit WAVES if
only the browser report is needed. Request numbering starts at 1 and continues
across context loads/reset; it is a transaction count, not a frame index.

`sh scripts/test.sh` runs the current regression without tracing. The first traced
request now follows five software-computed columns; it processes symbol six. The trace generator verifies that the observed
ACS results match the committed output column; the testbench independently
checks every metric and survivor against its reference algorithm.

## RTL file guide

| File | Purpose |
|---|---|
| `rtl/hamming2.sv` | Two-bit Hamming distance, values 0–2 |
| `rtl/viterbi_acs.sv` | Extended add/compare/select, ties, infinity and saturation |
| `rtl/viterbi_controller.sv` | IDLE / eight COMPUTE cycles / COMMIT |
| `rtl/viterbi_address_pointer.sv` | Context-loaded survivor byte-address pointer; advances four bytes per commit |
| `rtl/viterbi_metric_store.sv` | Current and pending 32-entry register banks |
| `rtl/viterbi_accelerator.sv` | Top level, input latches, four ACS instances |
| `tb/tb_acs.sv` | Exhaustive small-width ACS test |
| `tb/tb_viterbi.sv` | Independent forward-edge reference model and protocol tests |
| `scripts/test.sh` | Run Icarus tests |
| `VALIDATION.md` | Checks performed on this delivery |

## Interface and timing

All inputs are synchronous to rising `clk`. `rst` is active-high synchronous reset
and aborts an in-flight operation. Parameter `METRIC_WIDTH` defaults to 16 and must
be at least 2. `ADDR_WIDTH` defaults to 32 (matching the reference figure);
set it to 64 for a full-width RV64 address interface. It must be at least 3.
Ports use packed vectors for simulator/tool portability.

| Port | Meaning |
|---|---|
| `load_context` | While idle, atomically load the software metric column, output table, and survivor base address; takes priority over start |
| `initial_metrics[32*METRIC_WIDTH-1:0]` | Software-computed K-1th metric column; state s occupies `[s*METRIC_WIDTH +: METRIC_WIDTH]` |
| `survivor_base_addr[ADDR_WIDTH-1:0]` | Byte address for the first hardware-produced survivor word; captured on accepted context load |
| `address_out[ADDR_WIDTH-1:0]` | Byte destination paired with the published `survivors` word; new result qualified by `done` |
| `output_table[127:0]` | All 64 expected symbols; captured only on accepted `load_context` |
| `start` | Accepted while idle and configured, with `load_context` low; pulse for one cycle |
| `received[1:0]` | One hard-decision received symbol, latched on accepted start |
| `configured` | A context has been loaded since reset; does not mean idle or result-valid |
| `busy` | High from acceptance through computation, low after commit |
| `done` | One-cycle pulse following commit; results are valid and stable |
| `metrics[32*METRIC_WIDTH-1:0]` | State s is `metrics[s*METRIC_WIDTH +: METRIC_WIDTH]` |
| `survivors[31:0]` | Bit s selects predecessor for destination s, as defined below |
| `metric_overflow` | Sticky saturation indication, cleared by reset or accepted context load |

Reset clears
`configured`, sets every metric to infinity, and clears survivors and overflow.
It does not choose a starting encoder state. Starts before configuration are ignored.
Priority is reset, then idle context load, then configured idle start.
`load_context` and `start` while busy are ignored, not queued. Held requests can
be accepted on a later idle edge; deassert each after its intended acceptance.
A context load does not assert `done`; `configured` is set on the loading edge.
A start may be accepted on the next edge after loading.

Software computes the output table and first five metric columns (K-1=5),
then presents the fifth column and table and pulses `load_context`. The first
hardware request is for the sixth symbol. Subsequent starts reuse the local
output table and preceding hardware result, without reloading either input.
Reload context before a new frame. Loading clears old pending results, survivors,
and the hardware overflow flag. Software must reject an already-overflowed input
column; the core cannot distinguish saturated software values from unreachable states.

The packed ports connect to processor-side staging registers, not directly to a
single scalar CPU register. At W=16 the column is 512 bits: 16 RV32 words (or 8
RV64 words). The table is 128 bits: 4 RV32 words (or 2 RV64 words). A future custom
instruction or MMIO wrapper must assemble these words, drive both packed inputs,
and issue the atomic load. For RV32/W=16, staging word i contains metric 2*i in
bits [15:0] and metric 2*i+1 in bits [31:16]; table word i is bits [32*i +: 32].
No register-file access, bus transactions, or wrapper is implemented by this core.
The context-load edge is not the complete CPU transfer latency.

Software must save history for the first five steps and each hardware step, then
perform traceback. It may save metric columns as in the paper or use the compact
survivor-word approach (including software-generated warm-up survivor words).
The context load imports no survivor history; it does not reconstruct earlier history.

If request acceptance is edge E0, groups 0–7 compute at E1–E8. Commit at E9
publishes all 32 metrics and survivors atomically and asserts done. The next
request can be accepted at E10: **9 clock periods acceptance-to-done, 10 clock
periods minimum between accepted requests**, including the input-load edge.
The eight compute cycles are not an eight-cycle end-to-end CPU instruction.
Results remain stable until context load, reset or the next commit. No output
backpressure is provided; capture survivors before the next result replaces them.

## Survivor address pointer

The address pointer adapts the reference figure's ADDRESS_OUT concept to this
core's one 32-bit survivor word per symbol. Software supplies `survivor_base_addr`
with the tables on `load_context`. No automatic memory write, address translation,
allocation, or CPU register-file access is performed by this RTL.

At each commit, `address_out` receives the private next-address value at the same
edge that `survivors` is published and `done` asserts. The private pointer advances
by **4 bytes**, regardless of metric width or CPU address width. The published
address stays paired with its result until the next commit, context load, or reset.
This avoids accidentally exposing the *next* word's address with the current data.

```
Context load: survivor_base_addr = B
Completion 1: address_out = B,     survivors = word for symbol 6
Completion 2: address_out = B + 4, survivors = word for symbol 7
Completion 3: address_out = B + 8, survivors = word for symbol 8
```

If `history[t]` stores decisions for symbol t+1, software supplies the byte address
of `history[5]`, not `history[0]`, after its five-symbol warm-up. The core does not
add this offset itself. Software keeps history entries 0 through 4.

Processor-wrapper pseudocode (these are operations, not implemented opcodes):

```
load_context(output_table, fifth_metric_column, byte_address_of(history[5]))
for each remaining symbol:
    start(symbol)
    await completion
    capture address_out and survivors as one result
    store_32_bits(address_out, survivors)
```

The input base is ignored except on accepted context loads. Idle cycles, symbol
acceptance, and compute cycles do not advance the pointer. Busy load requests
are ignored by the controller. Reset clears both pointer registers to zero and
aborts the request. Reloading context restarts the sequence at the new base.
On context load, `address_out` displays the base but `done` stays low: this is not
a completed result. Address arithmetic wraps modulo 2**ADDR_WIDTH. Software must
supply a four-byte-aligned base and a buffer large enough for every result, without
wrapping; hardware neither rounds addresses nor checks memory bounds.

There is no memory-store acknowledgment or output backpressure. The wrapper must
capture each result before replacement; polling software needs the wrapper to
retain completion status because `done` is only one hardware cycle. Emitting an
address does not mean the corresponding memory store has completed. The address
is for survivor data only, not for the 512-bit metric-column output. Choosing
virtual versus physical addresses and their mapping is the wrapper's responsibility.

## Trellis and output-table convention

Software and RTL must use the same state numbering and symbol order.
State is the previous five input bits, newest at bit 4. With input bit u:

```
destination = (predecessor >> 1) | (u << 4)
entry       = 32*u + predecessor
expected    = output_table[2*entry +: 2]
```

The least significant 64 table bits contain input-0 transitions in state order,
the upper 64 bits contain input-1 transitions. Symbol bits must use the same
ordering as `received`. For destination s, u=s[4], predecessor A=(s&15)<<1,
and predecessor B=A|1. Survivor 0 selects A; survivor 1 selects B. Equal costs
select A, including two unreachable paths. During reverse traceback the decoded
input is s[4] and the previous state is `{s[3:0], survivors_for_that_step[s]}`.
Only trace from a reachable final state (known termination state or minimum
metric state); survivors for unreachable states are placeholders.

No generator polynomial is hard-coded in the RTL. The testbench's octal 53/75
masks on `{u,state}` are example test data, not claimed project or paper parameters.
For MATLAB trellis exports, verify the state numbering, nextStates mapping, and
output-bit ordering against the equations above before packing the table.

## Metric range

All-ones is reserved for infinity. Infinity stays infinity; finite additions use
one extra bit and saturate to infinity instead of wrapping. `metric_overflow`
indicates that at least one selected finite result reached the reserved value;
results after this indication must not be treated as an exact Viterbi calculation.
The flag may assert during compute; inspect it together with `done`.
There is no normalization. If M is the largest finite loaded metric, a sufficient
bound for N additional symbols is `M + 2*N < 2**METRIC_WIDTH - 1`.
For a full frame beginning with a zero path metric in software, the conservative
bound `2*N_total < 2**METRIC_WIDTH - 1` includes software warm-up and termination.
At width 16, N_total<=32767 is safe. Increase the width for longer frames or add a
separately verified normalization scheme.

## Architectural reference

Azhar et al., “Viterbi accelerator for embedded processor datapaths” (ASAP 2012, Fig. 8),
inspired the local metric storage and four-unit architecture. Our design uses hard-decision
Hamming distances and a software-loaded context. The [final report](docs/final-report.pdf)
discusses the differences from the paper's soft-decision implementation.
