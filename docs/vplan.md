# uvm-vip verification plan

Rule source for APB: AMBA APB Protocol Specification (ARM IHI 0024C), APB3 and APB4 signals. I2C: NXP UM10204 (7-bit and 10-bit addressing, START, STOP, ACK on the 9th clock, clock stretching). SPI: the usual CPOL/CPHA modes, there is no single standard document. UART frame: start bit, 5 to 8 data bits LSB first, optional even or odd parity, 1 or 2 stop bits. UART break: the line is 0 for longer than a full word transmission time (TI TL16C550C data sheet, SLLS177I, LSR bit 4). RTS/CTS: active low, the rules are the VIP's own, see README.

Priority: P0 must, P1 should, P2 could. Status is from the last regression run (see README).

## APB agent

| ID | Item | Test | Checker | Coverage | Priority | Status |
|---|---|---|---|---|---|---|
| A1 | Write then read back returns the written data | `vip_apb_test` step 2 | `apb_dir_seq` compare, `apb_sb` model | `cp_rw` | P0 | Done |
| A2 | Driver waits for PREADY (0 to 10 wait states) | `vip_apb_test` step 3 | `apb_sb`, `A_STABLE_WAIT` | `cp_waits`, `C_WAIT_STATE` | P0 | Done |
| A3 | PSLVERR is reported in the item | `vip_apb_test` steps 2 and 3 | `apb_sb` (slverr expected above 0x100) | `cx_rw_err`, `C_SLVERR` | P0 | Done |
| A4 | Setup is always followed by access, PENABLE low after the transfer | all APB runs | `A_SETUP_TO_ACCESS`, `A_PENABLE_NEEDS_PSEL`, `A_PENABLE_LOW_AFTER` | none | P0 | Done |
| A5 | Address, direction and write data stable during the transfer | all APB runs, BUG=1 | `A_STABLE_SETUP`, `A_STABLE_WAIT` | none | P0 | Done |
| A6 | Passive agent reports the same transfers as the active one | `vip_apb_test` | `apb_sb` active vs passive pairs | none | P0 | Done |
| A7 | Driver timeout when PREADY never comes, then a normal transfer | `vip_apb_slave_test` (slave answers after more clocks than `ready_timeout`) | `apb_driver` uvm_error, `vip_timeout_catcher` expects exactly one | none | P1 | Done |
| A8 | Back-to-back transfers without an idle clock | `vip_apb_test`, `vip_apb_slave_test` (items with `idle = 0`) | `A_SETUP_TO_ACCESS`, `apb_sb` | `cp_b2b`, `C_BACK2BACK` | P1 | Done |
| A9 | APB4: PSTRB low on reads, PSTRB and PPROT stable during the transfer | all APB runs | `A_STRB_READ`, `A_STABLE_SETUP`, `A_STABLE_WAIT` | `cp_strb`, `C_PART_STRB` | P0 | Done |
| A10 | Partial-strobe writes change only the enabled bytes | `vip_apb_test`, `vip_apb_slave_test`, BUG=6 | `apb_sb` byte-lane model | `cp_strb` | P0 | Done |
| A11 | Slave agent: random wait states, PSLVERR at and above `err_base`, memory read-back | `vip_apb_slave_test` | `apb_sb` | `cp_waits`, `cx_rw_err` | P0 | Done |
| A12 | uvm_reg adapter: reset values and write then mirror through the register model | `vip_reg_test`, BUG=2 | `uvm_reg_hw_reset_seq`, `mirror(UVM_CHECK)` with a predictor | none | P0 | Done |

## UART agent

| ID | Item | Test | Checker | Coverage | Priority | Status |
|---|---|---|---|---|---|---|
| U1 | Every format: 5 to 8 bits, none, even, odd parity, 1 or 2 stop bits | `vip_uart_test` | `uart_chk_a`, `uart_chk_p` | `cx_format` | P0 | Done |
| U2 | Two baud settings, 8 and 16 clocks per bit | `vip_uart_test` | same | none | P1 | Done |
| U3 | Injected parity error is reported | `vip_uart_test` (20 percent of frames) | same | `cp_err` | P0 | Done |
| U4 | Injected stop-bit error is reported as framing error | `vip_uart_test` | same | `cp_err` | P0 | Done |
| U5 | Passive monitor with a wrong baud mismatches | BUG=3 | `uart_chk_p` | none | P1 | Done |
| U6 | Start-bit glitch shorter than half a bit is ignored | `vip_uart_test` (`glitch_clks` before a frame) | `uart_monitor`, `uart_chk_a`, `uart_chk_p` | none | P2 | Done |
| U7 | Break of 1 to 12 bit times more than a frame, in every format at 8 and 16 clocks per bit, is one item with `is_break` | `vip_uart_flow_test` | `uart_chk_a`, `uart_chk_p`, number of breaks | `cp_break` | P1 | Done |
| U8 | An all-zero frame with a bad stop bit is not a break, also with a break one clock after it | `vip_uart_flow_test` | same | `cp_break`, `cp_err` | P1 | Done |
| U9 | `cts_n` rises inside a frame: the frame is complete, the next one waits | `vip_uart_flow_test` | number of frames received | none | P1 | Done |
| U10 | Random `cts_n` during frames and breaks: nothing starts while it is 1, nothing is lost | `vip_uart_flow_test` | `uart_monitor` (`check_cts`), `uart_chk_a`, `uart_chk_p`, at least one frame waited | none | P1 | Done |
| U11 | The monitor reports a frame that starts against `cts_n`, and accepts it within `cts_max_clks` | `vip_uart_flow_test`, last step (Questa only) | `n_cts_err` | none | P1 | Done |
| U12 | `cts_n` at X or Z with `flow_ctrl = 1` stops the run | `vip_uart_flow_test`, last 2 steps (Questa only) | `vip_cts_x_catcher` turns the `uvm_fatal` into an info and counts it: 1 from `uart_driver`, 1 from each `uart_monitor` | none | P2 | Done |

## SPI agent

| ID | Item | Test | Checker | Coverage | Priority | Status |
|---|---|---|---|---|---|---|
| S1 | All 4 modes, master and slave exchange the right bits | `vip_spi_test`, BUG=4 | `spi_sb` (master, slave, monitor) | `cp_mode` | P0 | Done |
| S2 | 1 to 32 bits, MSB or LSB first | `vip_spi_test` | `spi_sb` | `cp_bits`, `cx_mode_bits` | P0 | Done |
| S3 | SCLK at its idle level when CS_n falls and rises | all SPI runs | `A_SCLK_IDLE` | `C_SELECT` | P1 | Done |
| S4 | No X on MOSI or MISO while selected | all SPI runs | `A_NO_X_DATA` | none | P1 | Done |
| S5 | Slaves 0, 1 and 7 on one bus, every order of two in a row, each slave with its own mode and bit order | `vip_spi_multi_test` | one `spi_sb` per slave, number of transfers per slave | `cp_slave` | P1 | Done |
| S6 | A slave answers only on its own select and releases MISO otherwise | `vip_spi_multi_test` (all slaves armed), BUG=9 | `A_NO_X_DATA`, `spi_sb`, MISO is Z after each step | none | P1 | Done |
| S7 | At most one select is low | `vip_spi_multi_test`, BUG=10 | `A_ONE_CS` | none | P1 | Done |
| S8 | The monitor of the master sees the transfers of all slaves, a passive monitor only those of its slave | `vip_spi_multi_test` | comparison with the list sent, `spi_sb` | `cp_slave` | P1 | Done |

## I2C agent

| ID | Item | Test | Checker | Coverage | Priority | Status |
|---|---|---|---|---|---|---|
| I1 | Write and read with the slave memory, address ACK | `vip_i2c_test` steps 1, 2, 4 | `i2c_sb` memory model | `cp_rw`, `cx_rw_len` | P0 | Done |
| I2 | Wrong address gets NACK, master sends STOP | `vip_i2c_test` step 3 | `i2c_sb` | `cp_ack`, `cx_rw_ack` | P0 | Done |
| I3 | Repeated START between transfers | `vip_i2c_test` steps 2, 4, 5 | `i2c_monitor`, `i2c_sb` | `cp_rs`, `C_START` | P0 | Done |
| I4 | Slave clock stretching, the master waits for SCL high | `vip_i2c_test` step 5 | `i2c_sb` | `C_STRETCH` | P1 | Done |
| I5 | START or STOP only between bytes | all I2C runs, BUG=5 | `i2c_monitor` error "inside a byte" | `C_STOP` | P0 | Done |
| I6 | 10-bit addressing: write, read with repeated START, wrong address | `vip_i2c_test` (`ten_bit = 1` part) | `i2c_sb`, `i2c_monitor` | `cp_ten`, `cx_ten_rw` | P2 | Done |
| I7 | Two masters start together: the first different bit decides, in the address, the R/W bit, a data byte or the NACK of a read, and the winner's transfer is not disturbed (UM10204 3.1.8) | `vip_i2c_mm_test` steps 1 to 4, BUG=11 | `i2c_mm_sb`, order of the winners on the bus, arbitrations lost per master | `C_ARB` | P2 | Done |
| I8 | Identical transfers of two masters: both complete, the bus shows one | `vip_i2c_mm_test` step 5 | `i2c_mm_sb` (`n_same`) | none | P2 | Done |
| I9 | A master starts only on a free bus | `vip_i2c_mm_test` step 6, BUG=12 | `i2c_monitor`, order on the bus | none | P2 | Done |
| I10 | Clock synchronization: masters with different SCL periods, a slave that stretches SCL | `vip_i2c_mm_test` step 7 | `i2c_mm_sb` | `C_STRETCH` | P2 | Done |
| I11 | A loser sends the whole item again, nothing is lost or sent twice | `vip_i2c_mm_test` step 8, 200 random transfers | `i2c_mm_sb`, number of transfers | none | P2 | Done |

## Bug-injection runs

| Run | Bug | Must be caught by |
|---|---|---|
| BUG=1 | `apb_bad_driver` (factory override) moves PADDR in the first wait state | `A_STABLE_WAIT`, directed read-back |
| BUG=2 | `apb_mem_slave` flips PRDATA bit 3 when PADDR[2] is 1 | `apb_sb` model, directed read-back |
| BUG=3 | passive UART monitor uses clks_per_bit + 25 percent | `uart_chk_p` |
| BUG=7 | UART driver ignores `cts_n` | `uart_monitor` (`check_cts`) |
| BUG=8 | UART break one bit time too short | `uart_chk_a`, `uart_chk_p` |
| BUG=2 on `vip_reg_test` | same PRDATA fault | `mirror(UVM_CHECK)` |
| BUG=4 | `spi_bad_slave_driver` shifts on the wrong edge | `spi_sb` |
| BUG=9 | `spi_stuck_slave_driver`: slave 1 never releases MISO | `A_NO_X_DATA`, `spi_sb` |
| BUG=10 | `spi_two_cs_driver`: the master selects slave 0 together with slave 1 | `A_ONE_CS` |
| BUG=11 | `i2c_deaf_master_driver`: I2C master 1 goes on after a lost arbitration | `i2c_mm_sb`, arbitrations lost |
| BUG=12 | `i2c_rude_master_driver`: I2C master 1 does not wait for a free bus | `i2c_monitor`, order on the bus |
| BUG=5 | `i2c_bad_slave_driver` releases SDA one SCL pulse late after an ACK | `i2c_monitor`, `i2c_sb` |
| BUG=6 | `apb_bad_slave_driver` ignores PSTRB | `apb_sb` |
