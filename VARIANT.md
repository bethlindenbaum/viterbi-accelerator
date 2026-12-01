# ACS lane variant: 1

Branch: `acs-1`. The top-level RTL and testbench default to 1 ACS units.

- One update means all 32 destination metrics for one received two-bit symbol.
- Compute cycles: 32.
- Acceptance-to-done latency: 33 clock periods (32 compute + 1 commit).
- Minimum acceptance interval: 34 clock periods.
- Initial context loading and CPU/memory transfers are additional.

Run `sh scripts/test.sh` to verify arithmetic, survivors, addresses, and timing.
Run `sh scripts/visualize.sh` to regenerate `web/index.html` and the build traces.
Open `web/index.html` directly in a browser; no server or network is required.
It replays actual RTL traces for eight symbols, not a live Verilog simulation.
The default view starts after five software warm-up steps, with request 1 = symbol 6.

Metric width, address width, survivor history, and arithmetic conventions match main.
