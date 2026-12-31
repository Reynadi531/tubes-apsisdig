# Four-sample moving average filter

`moving_average_core` computes the average of the last four accepted unsigned
8-bit samples. The project includes Verilog and VHDL implementations, a shared
Python reference model, self-checking testbenches, and a SKY130A ASIC layout.

## Quick start

Run the commands from the project root. The Verilog checks require Bash,
Python 3, Verilator, Icarus Verilog (`iverilog` and `vvp`), and Yosys with ABC.

```bash
bash tb/run.sh
```

The script lints the RTL, generates test vectors, runs the SystemVerilog
testbench, and synthesizes the controller and full core. The expected
simulation summary is

```text
PASS: 13 scenarios; 597 outputs checked; 3 reset cancellations; 1740 busy cycles with input valid
```

Read the [verification logs](docs/logs/) or open the [waveform PDF](docs/waveform.pdf).
To inspect individual cycles interactively, use GTKWave.

```bash
gtkwave tb/waveform.vcd tb/moving_average.gtkw
```

## How the filter works

The history starts with four zeros. Each accepted sample replaces the oldest
entry. A 10-bit accumulator holds the running sum, which reaches at most
1,020. Dropping the two least significant bits divides by four and rounds down.
For example, inputs `4, 8, 12, 16, 20` produce `1, 3, 6, 10, 14`.

| Port | Direction | Behavior |
| --- | --- | --- |
| `clk` | Input | All state updates occur on the rising edge. |
| `rst_n` | Input | Synchronous active-low reset clears the history and cancels any pending result. |
| `in_valid` | Input | The source is presenting a sample. |
| `in_ready` | Output | The filter can accept a sample. |
| `sample_in[7:0]` | Input | Hold this value and `in_valid` steady until acceptance. |
| `out_valid` | Output | Pulses for one cycle when the result is available. |
| `sample_out[7:0]` | Output | Unsigned result to capture while `out_valid` is high. |

With reset released, the filter accepts a sample on rising edge **N** when
both `in_valid` and `in_ready` are high. It subtracts the oldest sample at
**N+1**, adds the new sample at **N+2**, and registers the result at **N+3**.
The next sample can be accepted at **N+4**. The output has no backpressure
signal, so the receiver must capture every valid result.

## Project layout

| Directory | Contents |
| --- | --- |
| [src/](src/) | [Verilog top level](src/moving_average_core.v), [controller](src/moving_average_controller.v), [datapath](src/moving_average_datapath.v), and [VHDL core](src/moving_average.vhd) |
| [tb/](tb/README.md) | Testbenches, [golden model](tb/golden_model.py), test vectors, scripts, and waveforms |
| [fpga/](fpga/README.md) | Checklist for the pending board wrapper, constraints, bitstream, and demo |
| [librelane/](librelane/) | ASIC configurations and saved implementation run |
| [docs/](docs/README.md) | Verification results, synthesis analysis, logs, and waveform plot |

## Additional checks

### VHDL simulation

Use GHDL with VHDL-2008 support. Both RTL implementations read the same
test vectors through their respective testbenches.

```bash
python3 tb/golden_model.py
ghdl -a --std=08 src/moving_average.vhd tb/tb_moving_average.vhd
ghdl -e --std=08 tb_moving_average
ghdl -r --std=08 tb_moving_average --vcd=tb/waveform_vhdl.vcd
```

### Controller synthesis

```bash
bash tb/run.sh --controller-only
```

Yosys writes the generic netlist to `tb/moving_average_controller.nl.v`
and the report to [controller_synthesis.log](docs/logs/controller_synthesis.log).

### Gate-level simulation

With the SKY130A standard-cell models installed, run the SystemVerilog
testbench against the saved full-core netlist.

```bash
bash tb/run_gls.sh
```

The script looks for the netlist under `librelane/runs/` and the cell models
under `~/.ciel/`. To override detection, set `NETLIST` to the netlist file and
`PDK_VERILOG` to the directory containing `primitives.v` and `sky130_fd_sc_hd.v`.
This functional simulation replaces `tb/waveform.vcd` and writes a separate
[gate-level log](docs/logs/gls_simulation.log).

## ASIC implementation

The saved run used LibreLane 3.0.17, the `sky130_fd_sc_hd` cell library,
and a 20 ns clock constraint (50 MHz). In a LibreLane environment with
SKY130A installed, choose the configuration for the design you want to build.

| Design | Command |
| --- | --- |
| Full VHDL core | `librelane librelane/config.json` |
| Verilog controller only | `librelane librelane/controller/config.json` |

Controller runs go to `librelane/controller/runs/`. Full-core runs stay in `librelane/runs/`.

The [full-core run](librelane/runs/RUN_2026-12-27_17-46-28/final/) includes
the [layout image](librelane/runs/RUN_2026-12-27_17-46-28/final/render/moving_average_core.png),
[GDSII](librelane/runs/RUN_2026-12-27_17-46-28/final/gds/moving_average_core.gds),
and [metrics](librelane/runs/RUN_2026-12-27_17-46-28/final/metrics.json).
The [manufacturability report](librelane/runs/RUN_2026-12-27_17-46-28/69-misc-reportmanufacturability/manufacturability.rpt)
shows that antenna, LVS, and DRC checks passed. Setup and hold violations
were zero. **Maximum slew violations remain** at three slow corners, with
up to 22 violations at one corner. See the [run warnings](librelane/runs/RUN_2026-12-27_17-46-28/warning.log).
