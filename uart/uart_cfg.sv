class uart_cfg extends uvm_object;
  `uvm_object_utils(uart_cfg)
  virtual uart_if         vif;
  uvm_active_passive_enum is_active    = UVM_ACTIVE;
  bit                     has_cov      = 1;
  int unsigned            clks_per_bit = 16;
  int unsigned            data_bits    = 8;      // 5 to 8
  uart_parity_e           parity       = PAR_NONE;
  int unsigned            stop_bits    = 1;      // 1 or 2
  bit                     flow_ctrl    = 0;      // driver waits for cts_n = 0 before a frame, monitor checks it
  int unsigned            cts_max_clks = 1;      // monitor: a start bit is allowed up to this many clocks after cts_n rose
  bit                     drive_cts    = 0;      // the agent drives cts_n (receiver side), read in build_phase
  int unsigned            cts_on_bits  = 20;     // drive_cts: cts_n is 0 for up to cts_on_bits bit times
  int unsigned            cts_off_bits = 20;     // drive_cts: then 1 for up to cts_off_bits bit times. 0: cts_n stays as it is
  function new(string name = "uart_cfg");
    super.new(name);
  endfunction
  function void check();
`ifdef IVL_UVM
    if (clks_per_bit < 4 || data_bits < 5 || data_bits > 8 || (stop_bits != 1 && stop_bits != 2))
`else  // IVL_UVM
    if (clks_per_bit < 4 || !(data_bits inside {[5:8]}) || !(stop_bits inside {1, 2}))
`endif  // IVL_UVM
      `uvm_fatal(get_name(), $sformatf("bad uart_cfg: %s", convert2string()))
  endfunction
`ifdef IVL_UVM
  function string convert2string();
    uart_parity_e p;
    p = parity;
    return $sformatf("clks_per_bit=%0d data_bits=%0d parity=%s stop_bits=%0d", clks_per_bit, data_bits, p.name(), stop_bits);
  endfunction
`else  // IVL_UVM
  function string convert2string();
    return $sformatf("clks_per_bit=%0d data_bits=%0d parity=%s stop_bits=%0d", clks_per_bit, data_bits, parity.name(), stop_bits);
  endfunction
`endif  // IVL_UVM
endclass

// parity bit value for the data, before any error injection
function automatic bit uart_parity_bit(bit [7:0] d, int unsigned n, uart_parity_e p);
  bit x = 0;
  for (int i = 0; i < n; i++) x ^= d[i];
  return (p == PAR_ODD) ? !x : x;
endfunction
