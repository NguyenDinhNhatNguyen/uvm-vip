#!/usr/bin/env bash
# Compile and run one self-test with Questa (no make needed).
#   ./run_questa.sh [test_name] [extra vsim plusargs]     tests: vip_apb_test, vip_uart_test
#   SEED=123 ./run_questa.sh ...   fixed seed (default: random)
#   BUG=1|2|3 ./run_questa.sh ...  error injection, see selftest/vip_selftest_pkg.sv
#   WAVE=1 ./run_questa.sh ...     log all signals to vsim.wlf for debug
set -u
HERE="$(cd "$(dirname "$0")" && { pwd -W 2>/dev/null || pwd; })"; R="$(cd "$HERE/.." && { pwd -W 2>/dev/null || pwd; })"
TEST="${1:-vip_apb_test}"; shift || true
cd "$HERE" && rm -rf work && vlib work > /dev/null
: > compile.log
v() { vlog "$@" 2>&1 | tee -a compile.log | grep -E "^\*\* Error" ; true; }
v -sv "$R/apb/apb_if.sv" "$R/uart/uart_if.sv" "$R/spi/spi_if.sv" "$R/i2c/i2c_if.sv"
v -sv "+incdir+$R/apb" "$R/apb/apb_pkg.svh"
v -sv "+incdir+$R/uart" "$R/uart/uart_pkg.svh"
v -sv "+incdir+$R/spi" "$R/spi/spi_pkg.svh"
v -sv "+incdir+$R/i2c" "$R/i2c/i2c_pkg.svh"
v -sv "+incdir+$R/selftest" "$R/selftest/vip_selftest_pkg.svh"
v -sv "$R/selftest/apb_mem_slave.sv" "$R/selftest/top.sv"
grep -q "^\*\* Error" compile.log && { echo "COMPILE FAILED, see compile.log"; exit 1; }
vopt +acc top -o vopt_top > /dev/null 2>&1
DO="cov.do"; [ "${WAVE:-0}" = 1 ] && DO="wave.do"
rm -f top.ucdb
vsim -c -coverage -assertdebug -sv_seed "${SEED:-random}" vopt_top -do "assertion pass -log off -enable -r /*; do $DO" "+UVM_TESTNAME=$TEST" "+BUG=${BUG:-0}" "$@" 2>&1 | tee run.log
echo "---- summary ($TEST)"
grep -E "CHECKPOINT|summary|TEST (PASSED|FAILED)|UVM_(WARNING|ERROR|FATAL) :" run.log | sed 's|.*\] ||'
echo "simulator errors (assertion failures): $(grep -c "^# \*\* Error" run.log)"
vcover report -assert -details top.ucdb 2>/dev/null | awk '/^\//{a=$1} /\([0-9]+\) +[0-9]+ +[0-9]+ *$/{n++; if ($NF==0) {m++; z=z" "a}} END{printf "assertions: %d, never passed: %d%s\n", n, m, (m ? " (" substr(z,2) ")" : "")}'
