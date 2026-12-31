#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
mkdir -p docs/logs
local_tools="$(pwd -P)/../.tools/ubuntu-noble-amd64/usr"
build_dir=$(mktemp -d)
trap 'rm -rf -- "$build_dir"' EXIT

iverilog_cmd=(iverilog)
vvp_cmd=(vvp)
verilator_cmd=(verilator)
yosys_cmd=(yosys)
if [[ -x "$local_tools/bin/iverilog" && -x "$local_tools/bin/verilator_bin" && -x "$local_tools/bin/yosys" ]]; then
    ivl_support="$local_tools/lib/x86_64-linux-gnu/ivl"
    iverilog_cmd=("$local_tools/bin/iverilog" -B "$ivl_support")
    vvp_cmd=("$local_tools/bin/vvp" -M "$ivl_support")
    verilator_cmd=(env "VERILATOR_ROOT=$local_tools/share/verilator" "$local_tools/bin/verilator_bin")
    yosys_cmd=("$local_tools/bin/yosys")
elif ! command -v yosys >/dev/null; then
    # Some Nix installations expose Yosys only inside the LibreLane shell.
    for candidate in /nix/store/*-yosys-[0-9]*/bin/yosys; do
        if [[ -x "$candidate" ]]; then
            yosys_cmd=("$candidate")
            break
        fi
    done
fi

controller=src/moving_average_controller.v
synth_controller() {
    "${yosys_cmd[@]}" -Q -T -p "read_verilog $controller; synth -top moving_average_controller; check -assert; stat; write_verilog -noattr tb/moving_average_controller.nl.v"
}

if [[ "${1:-}" == "--controller-only" ]]; then
    synth_controller |& tee docs/logs/controller_synthesis.log
    exit 0
fi

rtl=("$controller" src/moving_average_datapath.v src/moving_average_core.v)

{
    "${verilator_cmd[@]}" --version
    "${verilator_cmd[@]}" --lint-only -Wall "${rtl[@]}"
    printf 'PASS: Verilator lint\n'
} 2>&1 | tee docs/logs/lint.log

python3 tb/golden_model.py
{
    "${iverilog_cmd[@]}" -g2012 -Wall -s tb_moving_average -o "$build_dir/sim.out" \
        "${rtl[@]}" tb/tb_moving_average.sv
    "${vvp_cmd[@]}" "$build_dir/sim.out"
} 2>&1 | tee docs/logs/simulation.log

{
    "${yosys_cmd[@]}" -V
    synth_controller
    "${yosys_cmd[@]}" -Q -T -p "read_verilog ${rtl[*]}; synth -top moving_average_core -noabc; check -assert; stat"
} 2>&1 | tee docs/logs/synthesis.log
