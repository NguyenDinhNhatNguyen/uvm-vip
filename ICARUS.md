# Running the UART VIP on Icarus Verilog

The UART VIP in `uart/` also runs on the open-source [Icarus Verilog](https://github.com/steveicarus/iverilog) simulator, with the open-source [IVL_UVM](https://github.com/AsFigo/ivl_uvm) library (a UVM 1.1d style library for Icarus, Apache-2.0). Nothing changes for Questa or any other simulator: every Icarus specific line is under `` `ifdef IVL_UVM ``, and with `IVL_UVM` undefined the files are identical to the original ones.

Only the UART VIP is ported so far. APB, SPI and I2C are not (see [Porting the next VIP](#porting-the-next-vip)).

## Run it

You need a current Icarus Verilog (`iverilog -V` must say `devel`, 3d9bdcc or later) and a checkout of IVL_UVM.

```
cd sim
IVL_UVM_HOME=<ivl_uvm checkout> ./run_icarus.sh          # normal run, must pass
BUG=3 IVL_UVM_HOME=<ivl_uvm checkout> ./run_icarus.sh    # bug run, must fail
```

The script compiles the interface, `uart_pkg` and a small UART-only self-test (`selftest_icarus/`), runs it, and prints a summary. The normal run compares 1420 frames (24 frame formats at 8 and 16 clocks per bit, frames with short low pulses before them, then breaks and RTS/CTS flow control) with no `UVM_ERROR`. With `BUG=3` (wrong baud), `BUG=7` (the driver ignores `cts_n`) or `BUG=8` (break one bit time too short) errors are reported and the run ends with `Test FAILED`, which shows that the checks look at real data. The compiled file goes to `sim/work/` and the logs to `sim/*.log`, both already ignored by git.

The self-test is the same idea as `vip_uart_test` and `vip_uart_flow_test`: an active `uart_agent` drives a line that is looped to a passive `uart_agent`, and scoreboards compare what was sent with what each monitor saw. The existing `selftest/` (all four VIPs together) is not changed and is not used on Icarus. The last step of `vip_uart_flow_test` is left out, because IVL_UVM has no `set_report_severity_id_override`. `BUG=7` shows that the `cts_n` check works.

## What is different on Icarus

| File | What was changed | Why |
|---|---|---|
| `uart_cfg.sv` | `data_bits inside {[5:8]}` and `stop_bits inside {1, 2}` written as comparisons | `inside` is not supported yet |
| `uart_cfg.sv` | `parity.name()` is called on a local copy of `parity` | an enum method cannot be called on a class property |
| `uart_item.sv` | the three `soft` constraints are left out | constraints are not supported |
| `uart_seq_lib.sv` | `randomize() with {data dist ...}` replaced by `$urandom_range`: 5% `8'h00`, 5% `8'hFF`, 90% the rest; `idle_bits` is 0 to 2 and `glitch_clks` is 0 (what the soft constraints gave) | there is no `randomize()` |
| `uart_monitor.sv` | `run_phase` rewritten: `@(posedge clk iff c)` as `do @(posedge clk); while (!c)`; the data bits are collected in a local vector before they are copied to the item | `iff` in an event control is not supported, and a single bit of a class property cannot be assigned |
| `uart_agent.sv`, `uart_driver.sv`, `uart_monitor.sv` | fields of `cfg` are read through a local copy (`c = cfg; c.data_bits`); in the agent, `connect` is called on local copies of the monitor, driver, sequencer and coverage handles | Icarus cannot read through two class handles in one expression, such as `cfg.data_bits` inside a class method (steveicarus/iverilog#2161) |
| `uart_cov.sv` | the covergroup, `cg = new()` and `cg.sample()` are left out | covergroups are not supported |

**There is no UART functional coverage on Icarus.** The class `uart_cov` is still created and still receives the items, it just collects nothing.

Things that were checked and do work, so they were left alone: a method call through a property (`cfg.check()`), reading a bit of a class property (`t.data[i]`), virtual interfaces, the config db, `uvm_analysis_imp_decl`, `seq_item_port.get_next_item` and `item_done`, and `virtual uart_if` in the config.

The `selftest_icarus/` package has its own small `uart_sb` that keeps the frames as packed vectors. The `uart_sb` of `selftest/` keeps class handles in queues, and Icarus does not take a queue of handles as a class property yet.

## How the changes are written

* One method that needs several changes is rewritten as a whole: the `` `ifdef IVL_UVM `` branch holds the Icarus version, and the `` `else `` branch holds the original method, exactly as it was. Every `` `else `` and `` `endif `` carries the label `// IVL_UVM`.
* The Icarus branch has short comments saying why a line differs.
* No edit was made without a compile error or a failing run behind it. Each edit was also taken out again, one at a time, to check that the original line really fails, and four that turned out not to be needed were removed.

## Porting the next VIP

The same steps work for `spi/`, `i2c/` and `apb/`.

1. Compile the package unchanged:
   ```
   iverilog -c $IVL_UVM_HOME/scripts/ivl_uvm_cmds.f -DIVL_UVM -g2012 \
            -I$IVL_UVM_HOME/ivl_uvm_src -I<vip dir> -s <vip>_if -o /dev/null \
            $IVL_UVM_HOME/ivl_uvm_src/uvm_pkg.sv <vip>/<vip>_if.sv <vip>/<vip>_pkg.svh
   ```
   `uvm_pkg.sv` must come before the other files, and the file lists given with `-f` are read first by Icarus, so put the package on the command line or in an earlier `-f` list.
2. Take the **first** error only. Later errors are often the same problem repeated, because the parser loses track of the class after a syntax error.
3. Find the line in the table above that matches, apply that replacement under `` `ifdef IVL_UVM `` and keep the original in the `` `else ``. If the line is not in the table, write the smallest equivalent code and add a row to the table.
4. Repeat until the package compiles. Then write a self-test that loops the VIP to a second one (or to a small model), as `selftest_icarus/` does, with one bug injection that must fail.
5. Check three things before sending it: the normal run passes with no `UVM_ERROR`, the bug run fails, and with `IVL_UVM` undefined the files are identical to the original.

What the other VIPs will probably need, counted from the source and not yet tried: `spi/`, `i2c/` and `apb/` have concurrent assertions in their `_if` files (Icarus does not support `assert property`; hide them), `i2c/` has two clocking blocks, and `apb/` has the register adapter on `uvm_reg`, which IVL_UVM does not have yet. Every VIP has constraints, `inside` and a covergroup, which are handled in the same way as in `uart/`.
