# Functional verification

Source slides: 5, 8, 10, 22, 24.

Run `bash tb/run.sh` from the project root to lint the Verilog RTL, simulate it against the Python golden model, and synthesize the design. The [simulation log](../docs/logs/simulation.log) records 13 passing scenarios, 597 checked outputs, and FSM coverage. See the [waveform plot](../docs/waveform.pdf) and [log analysis](../docs/README.md).

## Verification files

- golden_model.py — fixed-point integer reference model
- tb_moving_average.sv — self-checking RTL testbench
- test_vectors.txt — input/expected vectors
- waveform.vcd — retained simulation waveform
- [../docs/logs/](../docs/logs/) — lint, simulation, and synthesis logs

## Golden reference behavior

The initial src specification uses a four-entry zero-initialized history, an 8-bit unsigned input and truncation:

```python
def moving_average(samples, window=4):
    history = [0] * window
    results = []
    for sample in samples:
        if not 0 <= sample <= 255:
            raise ValueError("sample must fit in 8 bits")
        history = history[1:] + [sample]
        results.append(sum(history) // window)
    return results
```

Example for input [4, 8, 12, 16, 20]: expected [1, 3, 6, 10, 14].

The scoreboard should append an expected result only when in_valid and in_ready are both true, then compare the queue head on out_valid. Assert no missing, duplicate or unexpected outputs, check latency per the finalized interface, and check reset. A failing run must clearly report FAIL and exit nonzero.

## Mandatory test scenarios

| Scenario | Example / purpose |
|---|---|
| Reset / warm-start | History and pending outputs clear, first four results match startup policy |
| Constant zero | All outputs stay zero |
| Constant 255 | Ramp during warm-up and then settle at 255, with no overflow |
| Step and impulse | Verify moving window response and history eviction |
| Alternating values | 0 and 255 stress sum and truncation |
| Arithmetic boundaries | Samples 0, 1, 254, 255; rounding and maximum sum |
| Random stream | Deterministic seed, hundreds of samples compared with golden model |
| Back-to-back requests | Hold input until ready; no input accepted while busy |
| Idle gaps | No spurious output when input is absent |
| Reset during transaction | Discard pending result, flush reference state; next accepted sample follows warm-up rules |

## FSM evidence

Record visits to IDLE, SUB_OLD, ADD_NEW, OUTPUT; count each legal transition including IDLE->IDLE, IDLE->SUB_OLD, SUB_OLD->ADD_NEW, ADD_NEW->OUTPUT, OUTPUT->IDLE. Exercise reset from transaction states and report the reset behavior. All chosen state names and transitions must match actual RTL.

## Standalone controller synthesis

From the repository root, run `bash tb/run.sh --controller-only` with Yosys.
This reads only [moving_average_controller.v](../src/moving_average_controller.v)
and writes a generic Verilog netlist to `tb/moving_average_controller.nl.v`
and a report to `docs/logs/controller_synthesis.log`. For a Sky130 flow, use
`librelane/controller/config.json`. The original `librelane/config.json` still builds the VHDL core.

The controller and datapath share a rising-edge clock and synchronous active-low
reset. Reset takes priority over every enable. With reset released, the controller
asserts `load_sample` on an input handshake, then `subtract_old`, `add_new`,
and `load_result` on successive cycles. The result and registered `out_valid`
appear together three rising edges after acceptance, when `in_ready` returns high.

## Gate-level simulation and waveforms

Run `bash tb/run_gls.sh` with the Sky130A models installed to check the LibreLane
netlist. Both simulation scripts write `tb/waveform.vcd`, so the file reflects
the most recent simulation. Open it with `gtkwave tb/waveform.vcd tb/moving_average.gtkw`.

## Completion

- [x] Golden model and RTL share startup, format, window and rounding policy.
- [x] Check all outputs against accepted samples and verify that reset cancels pending samples.
- [x] All test scenarios PASS.
- [x] Every legal FSM state and transition covered.
- [x] Verilator lint passes without warnings.
- [x] Annotated waveform and PASS/FAIL log available.
