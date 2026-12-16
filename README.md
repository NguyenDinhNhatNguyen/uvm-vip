# uvm-vip

Author: Nguyen Dinh Nhat Nguyen

Reusable UVM agents for APB3 and UART, with active and passive modes. Part of [UVM-IP-Verification](https://github.com/NguyenDinhNhatNguyen/UVM-IP-Verification).

The other repositories of the set have one agent per IP, written for that IP only. This one is meant to be dropped into a new testbench: an IP-level env (agent active), or a subsystem env where a CPU drives the bus (agent passive, it only watches).

## What is inside

| Folder | Content |
|---|---|
| `apb/` | `apb_if` with the APB3 protocol assertions, `apb_pkg`: cfg, item, master driver (wait states, timeout), monitor, coverage, agent, base and random sequences |
| `uart/` | `uart_if` (one serial line), `uart_pkg`: cfg (clocks per bit, 5 to 8 data bits, parity, 1 or 2 stop bits), item, driver with parity and stop-bit error injection, monitor, coverage, agent, random sequence |
| `selftest/` | testbench that proves the VIP without a real DUT: an APB memory slave, a UART loopback, scoreboards and two tests |
| `sim/` | `run_questa.sh` (one test), `run_regress.sh` (seeds, bug runs, triage) |
| `docs/vplan.md` | verification plan of the VIP with priority and status |

## Use it in a testbench

```systemverilog
apb_cfg c = apb_cfg::type_id::create("c");
c.vif       = apb_vif;           // virtual apb_if from the top
c.is_active = UVM_PASSIVE;       // UVM_ACTIVE to drive, UVM_PASSIVE to watch only
uvm_config_db #(apb_cfg)::set(this, "env.apb", "cfg", c);
```

The agent takes `is_active` from the cfg object, not from the `is_active` field in the config db. UVM 1.1d reads that field with another type, and a wrong type is silently ignored. Taking it from the cfg works the same on UVM 1.1d and IEEE 1800.2.

Connect `agent.ap` to your scoreboard. For UART, use one `uart_if` per direction: an active agent drives the DUT RX line, a passive agent watches the DUT TX line (`assign uif.line = dut_tx;`).

## Self-test

| Test | What it does | Checked by |
|---|---|---|
| `vip_apb_test` | write and read back 4 words, PSLVERR above the memory, 400 random transfers with 0 to 10 wait states | memory model in `apb_sb`, active and passive monitors must report the same transfers, APB assertions in `apb_if` |
| `vip_uart_test` | all 24 frame formats at 8 and 16 clocks per bit, 6 frames each, 20 percent with an injected error | `uart_sb`: what the driver sent against the active monitor and against a passive monitor on the looped line |

Each test prints numbered steps, so a failure can be located from the log:

```
[CHECKPOINT] 1. reset released ... PASS
[CHECKPOINT] 2. directed: 4 words written and read back, PSLVERR above the memory ... PASS
[CHECKPOINT] 3. 400 random transfers with wait states and errors ... PASS
```

Bug-injection runs, each must be caught:

| Run | Bug | Caught by |
|---|---|---|
| `BUG=1` | `apb_bad_driver`, put in with a factory override, moves PADDR during a wait state | assertion `A_STABLE_WAIT` |
| `BUG=2` | the APB slave flips bit 3 of PRDATA when PADDR[2] is 1 | `apb_sb` memory model |
| `BUG=3` | the passive UART monitor runs 25 percent slower than the line | `uart_chk_p` |

## Run

```
cd sim
./run_questa.sh vip_apb_test              # random seed
SEED=1 ./run_questa.sh vip_uart_test      # fixed seed
BUG=1 ./run_questa.sh vip_apb_test        # bug run, must fail
WAVE=1 SEED=1 ./run_questa.sh vip_apb_test  # keeps vsim.wlf
./run_regress.sh                          # 5 seeds per test and the 3 bug runs
```

`run_regress.sh` prints a PASS/FAIL table. A failing seed is run again with `WAVE=1` and its waveform is kept in `sim/logs/`. Failures are grouped by their first error message.

## Results

Questa 10.2c, UVM 1.1d. Last regression: 10 of 10 normal runs PASS (5 seeds per test), 3 of 3 bug runs CAUGHT. Covergroup coverage 100 percent for `apb_cov` and `uart_cov`, from the two tests at seed 7 merged with `vcover merge`. Not tested with other simulators.

## Explain it

- Why the APB scoreboard has two checks: the memory model proves the driver and the monitor see the right data. The active against passive comparison proves the monitor does not depend on the driver, which is what passive mode needs.
- Why the UART scoreboard compares in order: a UART line carries one frame at a time, so the n-th frame sent is the n-th frame received. The driver's `sent_ap` writes after the stop bits, the monitor writes in the middle of the stop bit. Both go into queues and are paired when both sides have an item.
- Debug path for `BUG=3`: the log shows the first mismatch at the first frame (5N1, data wrong and frame error). Wrong from the first frame points to configuration, not timing drift. The waveform of `u_mon.line` shows correct frames, so the line is fine. The passive cfg print in `end_of_elaboration` shows `clks_per_bit` larger than the active one, which is the cause.

## Not supported yet

APB4 (`PSTRB`, `PPROT`), back-to-back APB transfers without an idle clock, APB slave agent, UART flow control (RTS/CTS), break detection.

## License

MIT, see [LICENSE](LICENSE).
