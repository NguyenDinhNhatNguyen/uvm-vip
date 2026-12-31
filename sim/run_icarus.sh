#!/usr/bin/env bash
# Compile and run the UART self-test with Icarus Verilog and IVL_UVM (https://github.com/AsFigo/ivl_uvm).
#   IVL_UVM_HOME=<ivl_uvm checkout> ./run_icarus.sh
#   BUG=3 IVL_UVM_HOME=... ./run_icarus.sh     the passive monitor uses a wrong baud, the run must fail
# Needs a current Icarus Verilog (master). Only the UART VIP is ported; the Icarus specific code is under
# `ifdef IVL_UVM, the Questa flow (run_questa.sh) is not changed. UART functional coverage is not collected.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; R="$(cd "$HERE/.." && pwd)"
[ -n "${IVL_UVM_HOME:-}" ] || { echo "set IVL_UVM_HOME to the ivl_uvm checkout"; exit 2; }
SRC="$IVL_UVM_HOME/ivl_uvm_src"
cd "$HERE"
mkdir -p work   # work/ and *.log are ignored by git
# uvm_pkg.sv (the IVL_UVM package) first, then the interface, the VIP package and the self-test
iverilog -c "$IVL_UVM_HOME/scripts/ivl_uvm_cmds.f" -DVW_IVLOG_GO2UVM -DIVL_UVM -g2012 \
  -I"$SRC" -I"$R/uart" -s uart_icarus_top -o work/uart_icarus.vvp \
  "$SRC/uvm_pkg.sv" "$R/uart/uart_if.sv" "$R/uart/uart_pkg.svh" \
  "$R/selftest_icarus/uart_icarus_pkg.svh" "$R/selftest_icarus/uart_icarus_top.sv" > compile_icarus.log 2>&1 \
  || { echo "COMPILE FAILED, see compile_icarus.log"; exit 1; }
vvp -l run_icarus.log work/uart_icarus.vvp "+BUG=${BUG:-0}" > /dev/null 2>&1
echo "---- summary (uart_icarus_test, BUG=${BUG:-0})"
grep -E "CHECKPOINT|uart_icarus_test:|summary:|UVM_(WARNING|ERROR|FATAL) :|Test (PASSED|FAILED)|Congratulations" run_icarus.log | sed -e 's/\x1b\[[0-9;]*m//g' -e 's|.*\] ||'
# a normal run must pass; a bug run must fail
if [ "${BUG:-0}" = 0 ]; then
  grep -q "Congratulations" run_icarus.log || { echo "RESULT: FAIL"; exit 1; }
else
  grep -q "Test FAILED" run_icarus.log || { echo "RESULT: FAIL (bug not caught)"; exit 1; }
fi
echo "RESULT: OK"
