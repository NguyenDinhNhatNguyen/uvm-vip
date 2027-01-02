#!/usr/bin/env bash
# Regression of the VIP self-test with Questa.
#   ./run_regress.sh          5 seeds per test, then the bug runs
#   NSEED=20 ./run_regress.sh
# A normal run must print TEST PASSED and no assertion failure. A bug run must fail (caught).
# A failing normal run is run again with the same seed and WAVE=1, so vsim.wlf is kept for debug.
# At the end, failures are grouped by their first error message.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"
NSEED="${NSEED:-5}"
TESTS="vip_apb_test vip_uart_test vip_uart_flow_test vip_reg_test vip_apb_slave_test vip_spi_test vip_spi_multi_test vip_i2c_test vip_i2c_mm_test"
BUGS="1:vip_apb_test 2:vip_apb_test 3:vip_uart_test 7:vip_uart_flow_test 8:vip_uart_flow_test 2:vip_reg_test 4:vip_spi_test 9:vip_spi_multi_test 10:vip_spi_multi_test 5:vip_i2c_test 11:vip_i2c_mm_test 12:vip_i2c_mm_test 6:vip_apb_slave_test"
mkdir -p logs
fails=0
: > logs/failures.txt

run() {   # test seed bug -> sets OK (1 when the run passed), FIRST (first error line)
  local log="logs/$1_s$2_b$3.log"
  SEED="$2" BUG="$3" ./run_questa.sh "$1" > "$log" 2>&1
  OK=0
  grep -q "TEST PASSED" "$log" && [ "$(grep -c '^# \*\* Error' "$log")" = 0 ] && OK=1
  FIRST="$(grep -m1 -E '^# (UVM_ERROR|UVM_FATAL) [^:]|^# \*\* Error' "$log" | sed -e 's/@ [0-9]*: [^ ]* //' -e 's/^# //' -e 's|[A-Z]:/[^ ]*/||' | cut -c1-120)"
  cp run.log "$log.run" 2>/dev/null
  [ "$3" = 0 ] && cp top.ucdb "logs/$1_s$2.ucdb" 2>/dev/null
}

printf "%-20s %-12s %-6s %s\n" "test" "seed" "bug" "result"
for t in $TESTS; do
  for i in $(seq 1 "$NSEED"); do
    s=$((RANDOM * 32768 + RANDOM))
    run "$t" "$s" 0
    if [ "$OK" = 1 ]; then r=PASS; else
      r=FAIL; fails=$((fails + 1)); echo "$FIRST|$t seed $s" >> logs/failures.txt
      SEED="$s" WAVE=1 ./run_questa.sh "$t" > "logs/${t}_s${s}_wave.log" 2>&1 && mv vsim.wlf "logs/${t}_s${s}.wlf"
    fi
    printf "%-20s %-12s %-6s %s  (%s)\n" "$t" "$s" "-" "$r" "$(grep -m1 '^assertions:' "logs/${t}_s${s}_b0.log")"
  done
done
for b in $BUGS; do
  n="${b%%:*}"; t="${b#*:}"
  run "$t" 1 "$n"
  if [ "$OK" = 0 ]; then r="CAUGHT"; else r="NOT CAUGHT"; fails=$((fails + 1)); fi
  printf "%-20s %-12s %-6s %s  (%s)\n" "$t" 1 "$n" "$r" "$FIRST"
done

if [ -s logs/failures.txt ]; then
  echo; echo "failures grouped by first error:"
  cut -d'|' -f1 logs/failures.txt | sort | uniq -c
fi
echo
[ "$fails" = 0 ] && echo "ALL OK" || echo "$fails problem(s), logs in sim/logs"
exit "$fails"
