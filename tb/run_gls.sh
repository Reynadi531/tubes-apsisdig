#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
mkdir -p docs/logs

# Auto-detect latest LibreLane gate-level netlist and Sky130A Verilog models
NETLIST="${NETLIST:-$(ls -td librelane/runs/RUN_*/final/nl/moving_average_core.nl.v 2>/dev/null | head -n 1)}"
if [[ -z "$NETLIST" || ! -f "$NETLIST" ]]; then
    NETLIST="$(ls -td librelane/runs/RUN_*/*-yosys-vhdlsynthesis/moving_average_core.nl.v 2>/dev/null | head -n 1)"
fi
if [[ -z "$NETLIST" || ! -f "$NETLIST" ]]; then
    echo "ERROR: Could not find synthesized moving_average_core.nl.v in librelane/runs/" >&2
    exit 1
fi

PDK_VERILOG="${PDK_VERILOG:-$(ls -d "$HOME"/.ciel/ciel/sky130/versions/*/sky130A/libs.ref/sky130_fd_sc_hd/verilog 2>/dev/null | head -n 1)}"
if [[ -z "$PDK_VERILOG" || ! -d "$PDK_VERILOG" ]]; then
    echo "ERROR: Could not find sky130_fd_sc_hd Verilog models under ~/.ciel" >&2
    exit 1
fi

build_dir="$(mktemp -d)"
trap 'rm -rf -- "$build_dir"' EXIT

python3 tb/golden_model.py

echo "Using netlist:     $NETLIST"
echo "Using PDK models:  $PDK_VERILOG"

iverilog -g2012 \
    -DGATE_LEVEL -DFUNCTIONAL -DUNIT_DELAY="#0.1" \
    -s tb_moving_average \
    -o "$build_dir/sim_gls.out" \
    "$NETLIST" \
    "$PDK_VERILOG/primitives.v" \
    "$PDK_VERILOG/sky130_fd_sc_hd.v" \
    tb/tb_moving_average.sv

vvp "$build_dir/sim_gls.out" | tee docs/logs/gls_simulation.log

if [[ "${1:-}" == "--wave" ]]; then
    gtkwave tb/waveform.vcd tb/moving_average.gtkw
fi
