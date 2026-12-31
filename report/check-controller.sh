#!/usr/bin/env bash
# Use the existing simulation flow without replacing the project's RTL VCD
# or the saved verification log for the full-core ASIC.
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
shopt -s nullglob
netlists=(librelane/controller/runs/RUN_*/final/nl/moving_average_controller.nl.v)
netlist="${1:-}"
if [[ -z "$netlist" ]] && (( ${#netlists[@]} )); then
    netlist="${netlists[-1]}"
fi
if [[ ! -f "$netlist" ]]; then
    echo "Supply a controller netlist or run librelane librelane/controller/config.json first." >&2
    exit 1
fi
printf 'Controller netlist: %s\n' "$netlist"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/tb"
cp tb/{run_gls.sh,tb_moving_average.sv,golden_model.py} "$work/tb/"
cat src/moving_average_core.v src/moving_average_datapath.v "$netlist" > "$work/combined.v"
NETLIST="$work/combined.v" bash "$work/tb/run_gls.sh"
