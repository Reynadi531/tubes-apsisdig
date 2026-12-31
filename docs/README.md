# Moving average filter

## Verification results

The [RTL simulation](logs/simulation.log) and [gate-level simulation](logs/gls_simulation.log) each passed 13 scenarios and checked 597 outputs. Reset canceled three pending samples, one in each busy state. The RTL run exercised all four controller states and all five legal transitions.

The [waveform plot](waveform.pdf) shows startup and the beginning of the constant-zero test. Open the [VCD](../tb/waveform.vcd) in GTKWave to inspect the full run.

## Lint and synthesis

[Verilator lint](logs/lint.log) passed. The [full-core Yosys run](logs/synthesis.log) counted 182 generic cells with ABC disabled, including 18 in the controller. The [standalone controller run](logs/controller_synthesis.log) used ABC and counted 14 cells. The different mapping settings explain why the controller counts differ.

For ASIC results, see the [LibreLane metrics](../librelane/runs/RUN_2026-12-27_17-46-28/final/metrics.csv). The run used the VHDL core. The generic Yosys counts do not measure FPGA resource usage or ASIC area.

## Remaining documents

- [ ] Final report
- [ ] Presentation slides
- [ ] FPGA vs. ASIC comparison table
