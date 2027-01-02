// Finds the falling edge of the start bit, then samples every bit in its middle.
// The second stop bit is not checked (a receiver only needs the first one).
// Break: all bits up to the first stop bit are 0 and the line stays 0 for one more bit time.
class uart_monitor extends uvm_monitor;
  `uvm_component_utils(uart_monitor)
  uart_cfg        cfg;
  virtual uart_if vif;
  uvm_analysis_port #(uart_item) ap;
  int unsigned    n_cts_err;   // frames that started while cts_n was 1
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if (!uvm_config_db #(uart_cfg)::get(this, "", "cfg", cfg) || cfg.vif == null)
      `uvm_fatal(get_name(), "No uart_cfg with a vif in the config db (key \"cfg\")")
    vif = cfg.vif;
  endfunction
  // called in the middle of a stop bit of 0 after an all-zero frame. is_high: the line is 1 now
  task watch_break(int unsigned cpb, output bit is_high);
    is_high = 0;
    for (int unsigned i = 0; i < cpb && !is_high; i++) begin
      @(posedge vif.clk);
      is_high = (vif.line === 1'b1);
    end
  endtask
  // hi: clocks cts_n had been 1 when the start bit began
  function void check_cts(int unsigned hi);
    uart_cfg c;
    c = cfg;
    if (!c.flow_ctrl) return;
    if ((^vif.cts_n) === 1'bx) `uvm_fatal(get_name(), "flow_ctrl is 1 but cts_n is X or Z, connect or drive it")
    if (hi > c.cts_max_clks) begin
      n_cts_err++;
      `uvm_error(get_name(), $sformatf("frame started %0d clocks after cts_n rose, allowed %0d", hi, c.cts_max_clks))
    end
  endfunction
`ifdef IVL_UVM
  task run_phase(uvm_phase phase);
    uart_item t;
    uart_cfg c;
    int unsigned cpb, nb, sb;
    uart_parity_e par;
    int unsigned hi;
    bit is_high = 0, low;   // is_high: the 1 before the next start bit was seen already. low: all bits so far are 0
    bit [7:0] d;
    forever begin
      if (!is_high) do @(posedge vif.clk); while (vif.line !== 1'b1);   // iff is not supported
      do @(posedge vif.clk); while (vif.line !== 1'b0);
      is_high = 0;
      hi = vif.cts_hi_clks;
      c = cfg;                                            // a field of cfg is not read directly
      cpb = c.clks_per_bit; nb = c.data_bits; par = c.parity; sb = c.stop_bits;
      repeat (cpb / 2 - 1) @(posedge vif.clk);
      if (vif.line !== 1'b0) continue;   // glitch, not a start bit
      check_cts(hi);
      t = uart_item::type_id::create("t");
      void'(t.begin_tr());               // begin time: middle of the start bit
      t.data_bits = nb; t.parity = par; t.stop_bits = sb;
      d = 0;                             // a bit of t.data cannot be assigned, so the bits are collected in d
      for (int i = 0; i < nb; i++) begin
        repeat (cpb) @(posedge vif.clk);
        d[i] = vif.line;
      end
      t.data = d;
      low = (t.data == 0);
      if (par != PAR_NONE) begin
        repeat (cpb) @(posedge vif.clk);
        if (vif.line !== 1'b0) low = 0;
        t.parity_err = (vif.line !== uart_parity_bit(t.data, nb, par));
      end
      repeat (cpb) @(posedge vif.clk);
      t.frame_err = (vif.line !== 1'b1);
      if (low && vif.line === 1'b0) begin
        watch_break(cpb, is_high);
        t.is_break = !is_high;
      end
      `uvm_info(get_name(), t.convert2string(), UVM_HIGH)
      ap.write(t);
    end
  endtask
`else  // IVL_UVM
  task run_phase(uvm_phase phase);
    uart_item t;
    int unsigned cpb, nb, sb;
    uart_parity_e par;
    int unsigned hi;
    bit is_high = 0, low;   // is_high: the 1 before the next start bit was seen already. low: all bits so far are 0
    forever begin
      if (!is_high) @(posedge vif.clk iff vif.line === 1'b1);
      @(posedge vif.clk iff vif.line === 1'b0);
      is_high = 0;
      hi = vif.cts_hi_clks;
      cpb = cfg.clks_per_bit; nb = cfg.data_bits; par = cfg.parity; sb = cfg.stop_bits;
      repeat (cpb / 2 - 1) @(posedge vif.clk);
      if (vif.line !== 1'b0) continue;   // glitch, not a start bit
      check_cts(hi);
      t = uart_item::type_id::create("t");
      void'(t.begin_tr());               // begin time: middle of the start bit
      t.data = 0; t.data_bits = nb; t.parity = par; t.stop_bits = sb;
      for (int i = 0; i < nb; i++) begin
        repeat (cpb) @(posedge vif.clk);
        t.data[i] = vif.line;
      end
      low = (t.data == 0);
      if (par != PAR_NONE) begin
        repeat (cpb) @(posedge vif.clk);
        if (vif.line !== 1'b0) low = 0;
        t.parity_err = (vif.line !== uart_parity_bit(t.data, nb, par));
      end
      repeat (cpb) @(posedge vif.clk);
      t.frame_err = (vif.line !== 1'b1);
      if (low && vif.line === 1'b0) begin
        watch_break(cpb, is_high);
        t.is_break = !is_high;
      end
      `uvm_info(get_name(), t.convert2string(), UVM_HIGH)
      ap.write(t);
    end
  endtask
`endif  // IVL_UVM
endclass
