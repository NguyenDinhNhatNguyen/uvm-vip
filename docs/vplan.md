# uvm-vip verification plan

Rule source for APB: AMBA APB Protocol Specification (ARM IHI 0024), APB3 signals. UART frame: start bit, 5 to 8 data bits LSB first, optional even or odd parity, 1 or 2 stop bits.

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
| A7 | Driver timeout when PREADY never comes | none yet | `apb_driver` uvm_error | none | P1 | Not started |
| A8 | Back-to-back transfers without an idle clock | not supported, the driver adds one idle clock | none | none | P2 | Not started |

## UART agent

| ID | Item | Test | Checker | Coverage | Priority | Status |
|---|---|---|---|---|---|---|
| U1 | Every format: 5 to 8 bits, none, even, odd parity, 1 or 2 stop bits | `vip_uart_test` | `uart_chk_a`, `uart_chk_p` | `cx_format` | P0 | Done |
| U2 | Two baud settings, 8 and 16 clocks per bit | `vip_uart_test` | same | none | P1 | Done |
| U3 | Injected parity error is reported | `vip_uart_test` (20 percent of frames) | same | `cp_err` | P0 | Done |
| U4 | Injected stop-bit error is reported as framing error | `vip_uart_test` | same | `cp_err` | P0 | Done |
| U5 | Passive monitor with a wrong baud mismatches | BUG=3 | `uart_chk_p` | none | P1 | Done |
| U6 | Start-bit glitch shorter than half a bit is ignored | none yet | `uart_monitor` | none | P2 | Not started |

## Bug-injection runs

| Run | Bug | Must be caught by |
|---|---|---|
| BUG=1 | `apb_bad_driver` (factory override) moves PADDR in the first wait state | `A_STABLE_WAIT`, directed read-back |
| BUG=2 | `apb_mem_slave` flips PRDATA bit 3 when PADDR[2] is 1 | `apb_sb` model, directed read-back |
| BUG=3 | passive UART monitor uses clks_per_bit + 25 percent | `uart_chk_p` |
