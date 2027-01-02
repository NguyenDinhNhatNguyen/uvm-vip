# uvm-vip

Author: Nguyen Dinh Nhat Nguyen

Reusable UVM agents for APB (APB3 and APB4, master and slave), UART, SPI and I2C, with active and passive modes, plus a uvm_reg adapter for APB. Part of [UVM-IP-Verification](https://github.com/NguyenDinhNhatNguyen/UVM-IP-Verification).

The other repositories of the set have one agent per IP, written for that IP only. This one is meant to be dropped into a new testbench: an IP-level env (agent active), or a subsystem env where a CPU drives the bus (agent passive, it only watches).

## What is inside

| Folder | Content |
|---|---|
| `apb/` | `apb_if` with the APB3/APB4 protocol assertions, `apb_pkg`: cfg, item (with `strb`, `prot`), master driver (wait states, timeout, back-to-back), slave driver (memory responder, random wait states, PSLVERR above `err_base`), monitor, coverage, agent, slave agent, `apb_reg_adapter`, base and random sequences |
| `uart/` | `uart_if` (one serial line and its `cts_n`), `uart_pkg`: cfg (clocks per bit, 5 to 8 data bits, parity, 1 or 2 stop bits, flow control), item, driver with parity and stop-bit error injection and break, `cts_n` driver, monitor with break detection and a flow control check, coverage, agent, random, one-frame and break sequences |
| `spi/` | `spi_if`, `spi_pkg`: cfg (CPOL, CPHA, 1 to 32 bits, MSB or LSB first, SCLK half period, slave number), item, master driver, slave driver, up to 8 slaves on one bus, monitor, coverage, agent, one-transfer sequence |
| `i2c/` | `i2c_if` (open-drain SCL and SDA with pull-ups), `i2c_pkg`: cfg, item, master driver (START, repeated START, STOP, ACK/NACK, arbitration with other masters), slave responder (address match, byte memory, clock stretching), monitor, coverage, agent, one-transfer sequence |
| `selftest/` | testbench that proves the VIP without a real DUT: an APB memory slave, a UART loopback, master against slave for APB, SPI and I2C, scoreboards and nine tests |
| `sim/` | `run_questa.sh` (one test), `run_regress.sh` (seeds, bug runs, triage) |
| `docs/vplan.md` | verification plan of the VIP with priority and status |

## How the self-test checks each VIP

```mermaid
flowchart LR
  subgraph APB["vip_apb_test, vip_apb_slave_test, vip_reg_test"]
    AM["APB master agent"] --> BUS["apb_if"] --> SL["apb_mem_slave (RTL)<br/>or APB slave agent"]
    AM -->|"active monitor"| ASB["apb_sb<br/>memory model"]
    BUS -->|"passive monitor"| ASB
    BUS -->|"passive monitor"| REG["register model<br/>mirror check"]
  end
  subgraph UART["vip_uart_test, vip_uart_flow_test"]
    UD["UART driver"] --> LINE["uart_if line"]
    LINE --> UMA["active monitor"]
    LINE --> UMP["passive monitor"]
    UD -->|"sent frames"| USB["uart_sb x2"]
    UMA --> USB
    UMP --> USB
  end
  subgraph SPI["vip_spi_test, vip_spi_multi_test (3 slaves)"]
    SM["SPI master driver"] <--> SIF["spi_if"] <--> SS["SPI slave driver"]
    SM -->|"sent"| SSB["spi_sb"]
    SS -->|"sent"| SSB
    SIF -->|"passive monitor"| SSB
  end
  subgraph I2C["vip_i2c_test, vip_i2c_mm_test (2 masters)"]
    IM["I2C master driver"] <--> IIF["i2c_if"] <--> IS["I2C slave driver"]
    IM -->|"sent"| ISB["i2c_sb"]
    IIF -->|"passive monitor"| ISB
  end
```

`BUG=1` to `BUG=12` swap in a faulty driver with a factory override, fault the slave, or set a wrong configuration, and each run must be caught (table below).

## Use it in a testbench

```systemverilog
apb_cfg c = apb_cfg::type_id::create("c");
c.vif       = apb_vif;           // virtual apb_if from the top
c.is_active = UVM_PASSIVE;       // UVM_ACTIVE to drive, UVM_PASSIVE to watch only
uvm_config_db #(apb_cfg)::set(this, "env.apb", "cfg", c);
```

The agent takes `is_active` from the cfg object, not from the `is_active` field in the config db. UVM 1.1d reads that field with another type, and a wrong type is silently ignored. Taking it from the cfg works the same on UVM 1.1d and IEEE 1800.2.

Connect `agent.ap` to your scoreboard. For UART, use one `uart_if` per direction: an active agent drives the DUT RX line, a passive agent watches the DUT TX line (`assign uif.line = dut_tx;`).

Per agent:

- APB master: set `c.apb4 = 0` for an APB3 DUT, the driver then drives `PSTRB = 4'hF` on writes and `PPROT = 0`. An item with `idle = 0` starts its SETUP right after the previous ACCESS (back-to-back).
- APB slave: create `apb_slave_agent` with `c.min_wait`, `c.max_wait` and `c.err_base`. It answers from a sparse memory, so a DUT that is an APB master can be tested without a real slave.
- uvm_reg: `apb_reg_adapter` turns register accesses into APB items, byte enables go to `strb`. Use explicit prediction: a `uvm_reg_predictor` with this adapter on the monitor `ap` (see `selftest/vip_reg_test.sv`).
- UART break: start `uart_break_seq`, or set `send_break = 1` and `break_extra` in an item. The line is 0 for a frame up to its first stop bit plus `break_extra` bit times. The monitor reports one item with `is_break = 1`, `data = 0` and `frame_err = 1`. The line must stay 0 for one more bit time after the middle of the stop bit, so an all-zero frame with a bad stop bit is not a break. Such a frame is reported up to one bit time later than other frames.
- UART flow control: each `uart_if` has one `cts_n`, active low, driven by the receiver of that line. With `flow_ctrl = 1` the driver waits for `cts_n = 0` before a frame or a break and always finishes a frame it has started, and the monitor reports a frame that starts more than `cts_max_clks` clocks after `cts_n` rose (default 1, set it higher for a DUT that synchronizes CTS). With `drive_cts = 1` the agent, active or passive, drives `cts_n` at random to slow down the transmitter. With the defaults `cts_n` is ignored and may stay unconnected.
- SPI: set `cpol`, `cpha`, `lsb_first` and `half_period` (at least 2, the slave driver works on the clock of `spi_if`). `is_master = 0` makes the active agent a slave that shifts out the item's `miso`.
- SPI with several slaves: `CS_n` selects slave 0 and `CS_X_n[i]` slave i, up to 7. Bits of `CS_X_n` that are not connected count as not selected. A master item goes to `slave` (default 0). Create one slave agent per slave with its own `slave_id`, and one passive agent per slave if you need its transfers, so each slave can have its own mode and bit order. Before a transfer, set the mode of the master cfg and `cpol` of `spi_if` to those of the slave. The monitor of an active master reports the transfers of all slaves. `MISO` is a shared wire: a slave DUT must drive it with a continuous assign and release it (Z) when it is not selected, a procedural write to `vif.MISO` stops with an error when the simulator loads the design. With one slave only, `cp_slave` of `spi_cov` stays at 50 percent.
- I2C: connect the DUT open-drain outputs to `SCL` and `SDA` of `i2c_if` (`assign SDA = dut_sda_oe ? 1'b0 : 1'bz;`). `is_master = 1` drives transfers from items (`ten_bit = 1` in the item for a 10-bit address), `is_master = 0` answers at `slave_addr` from a 256-byte memory, `stretch` holds SCL low after each ACK. Several masters on one bus: set `multi_master = 1` in the cfg of every active master and give each one its own `master_id` (0 to 3). A master then waits until the bus is free for `bus_free` clocks, follows the SCL of the others, and after a lost arbitration sends the whole item again. `n_al` of the driver counts the losses.

## Self-test

| Test | What it does | Checked by |
|---|---|---|
| `vip_apb_test` | write and read back 4 words, PSLVERR above the memory, 400 random transfers with 0 to 10 wait states | memory model in `apb_sb`, active and passive monitors must report the same transfers, APB assertions in `apb_if` |
| `vip_uart_test` | all 24 frame formats at 8 and 16 clocks per bit, 6 frames each, 20 percent with an injected error | `uart_sb`: what the driver sent against the active monitor and against a passive monitor on the looped line |
| `vip_uart_flow_test` | break and all-zero frames with a bad stop bit in all 24 formats at 8 and 16 clocks per bit, `cts_n` rising inside a frame, 120 frames and 20 breaks with random `cts_n`, a frame sent against `cts_n` on purpose, `cts_n` at X and Z | `uart_sb`, the number of breaks and frames received, the `cts_n` check of `uart_monitor`, the number of `cts_n` fatals |
| `vip_reg_test` | a 4-register block over the memory slave: `uvm_reg_hw_reset_seq`, then 20 rounds of write and `mirror(UVM_CHECK)` | the register model, predicted from the passive monitor |
| `vip_apb_slave_test` | the master VIP against the slave VIP on a second `apb_if`: directed writes with partial strobes, 400 random transfers | `apb_sb` model with byte lanes, APB assertions |
| `vip_spi_test` | master against slave in all 4 modes, MSB and LSB first, 1, 8, 16, 32 and random bit counts, corner and random data | `spi_sb`: master, slave and passive monitor must agree |
| `vip_spi_multi_test` | slaves 0, 1 and 7 on one bus, each with its own mode and bit order: every order of two slaves in a row, then 200 random transfers of 1 to 32 bits, with the answer of every slave ready all the time | one `spi_sb` per slave, the number of transfers per slave, the master monitor against the list sent, MISO released, SPI assertions |
| `vip_i2c_test` | write, write pointer then repeated START then read, wrong address (NACK), 40 random transfers, 20 more with clock stretching | `i2c_sb`: master against passive monitor, and a model of the slave memory |
| `vip_i2c_mm_test` | two masters and one slave: both start together and one wins in the address, the R/W bit, a data byte or at the NACK of a read, identical transfers, a busy bus, two SCL speeds with clock stretching, then 200 random transfers | `i2c_mm_sb`: both masters against the passive monitor and the memory model, the order of the winners, the arbitrations lost |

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
| `BUG=7` | the UART driver ignores `cts_n` | `uart_monitor` |
| `BUG=8` | the UART break is one bit time too short | `uart_chk_a`, `uart_chk_p` |
| `BUG=2` with `vip_reg_test` | the same PRDATA fault, seen through the register model | `mirror(UVM_CHECK)` |
| `BUG=4` | the SPI slave driver shifts on the wrong edge | `spi_sb` |
| `BUG=9` | SPI slave 1 never releases MISO | assertion `A_NO_X_DATA`, `spi_sb` |
| `BUG=10` | the SPI master selects slave 0 together with slave 1 | assertion `A_ONE_CS` |
| `BUG=5` | the I2C slave keeps SDA low after its ACK until the next SCL rise | `i2c_monitor` (STOP inside a byte), `i2c_sb` |
| `BUG=11` | I2C master 1 goes on after a lost arbitration | `i2c_mm_sb`, arbitrations lost |
| `BUG=12` | I2C master 1 does not wait for a free bus | `i2c_monitor`, order of the transfers |
| `BUG=6` | the APB slave driver ignores PSTRB and writes all 4 bytes | `apb_sb` byte-lane model |

## Run

```
cd sim
./run_questa.sh vip_apb_test              # random seed
SEED=1 ./run_questa.sh vip_uart_test      # fixed seed
BUG=1 ./run_questa.sh vip_apb_test        # bug run, must fail
WAVE=1 SEED=1 ./run_questa.sh vip_apb_test  # keeps vsim.wlf
./run_regress.sh                          # 5 seeds per test and the 11 bug runs
```

`run_regress.sh` prints a PASS/FAIL table. A failing seed is run again with `WAVE=1` and its waveform is kept in `sim/logs/`. Failures are grouped by their first error message.

The UART VIP also runs on the open-source Icarus Verilog simulator with IVL_UVM, see [ICARUS.md](ICARUS.md). Note that a recent devel version of Icarus is required: 3d9bdcc or later.

## Results

Questa 10.2c, UVM 1.1d. Last regression (`sim/regress_final.txt`): 45 of 45 normal runs PASS (9 tests, 5 random seeds each), 13 of 13 bug runs CAUGHT. Covergroup coverage 100 percent for `apb_cov`, `uart_cov`, `spi_cov` and `i2c_cov`, from the 45 normal runs merged with `vcover merge` (`run_regress.sh` keeps one `.ucdb` per run in `sim/logs/`).

## Explain it

- Why the APB scoreboard has two checks: the memory model proves the driver and the monitor see the right data. The active against passive comparison proves the monitor does not depend on the driver, which is what passive mode needs.
- Why the UART scoreboard compares in order: a UART line carries one frame at a time, so the n-th frame sent is the n-th frame received. The driver's `sent_ap` writes after the stop bits, the monitor writes in the middle of the stop bit. Both go into queues and are paired when both sides have an item.
- Debug path for `BUG=3`: the log shows the first mismatch at the first frame (5N1, data wrong and frame error). Wrong from the first frame points to configuration, not timing drift. The waveform of `u_mon.line` shows correct frames, so the line is fine. The passive cfg print in `end_of_elaboration` shows `clks_per_bit` larger than the active one, which is the cause.

- Why the I2C scoreboard keeps a memory model: the slave answers reads from what earlier writes stored, so a read checks the whole path, master write, slave store, slave read, monitor decode. The monitor closes an item only at the next START or STOP, so each test step ends with a STOP before its checkpoint.
- Debug path for `BUG=5`: the first error is the monitor's "STOP after 19 bits, inside a byte". A STOP needs SDA to rise while SCL is high, and only the slave was pulling SDA at that time, so the fault is in the slave driver. The waveform of `s_sda` shows it released one SCL pulse late, after the ACK.

## Not supported yet

UART XON/XOFF. The RTS/CTS support is tested VIP against VIP only, no DUT with CTS was used. I2C clock stretching by the master side, a master that is also a slave. I2C arbitration is tested with 2 masters and 7-bit addresses, VIP against VIP only. Masters compete only when they start on the same clock, one clock later counts as a busy bus. One master sends a repeated START or STOP while another one still sends data after the same bits: UM10204 3.1.8 leaves this undefined, the test avoids it and the driver does not detect it. SPI daisy chain, dual and quad SPI, more than 8 slaves. Several SPI slaves are tested VIP against VIP only, no DUT with several selects was used.

## License

MIT, see [LICENSE](LICENSE).
