// Receiver side of the flow control: drives cts_n. It starts at 0 (ready). Then it is 0 for up to
// cts_on_bits bit times and 1 for up to cts_off_bits bit times, at random, without looking at the line, so cts_n also rises
// inside a frame. With cts_off_bits = 0 cts_n is left alone and a test may drive vif.cts_n itself.
class uart_cts_driver extends uvm_component;
  `uvm_component_utils(uart_cts_driver)
  uart_cfg        cfg;
  virtual uart_if vif;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(uart_cfg)::get(this, "", "cfg", cfg) || cfg.vif == null)
      `uvm_fatal(get_name(), "No uart_cfg with a vif in the config db (key \"cfg\")")
    vif = cfg.vif;
  endfunction
  task run_phase(uvm_phase phase);
    uart_cfg     c;
    int unsigned n;
    c = cfg;
    vif.cts_n <= 1'b0;
    forever begin
      @(posedge vif.clk);
      if (c.cts_off_bits > 0) begin
        n = $urandom_range(c.cts_on_bits * c.clks_per_bit, 1);
        repeat (n) @(posedge vif.clk);
        vif.cts_n <= 1'b1;
        n = $urandom_range(c.cts_off_bits * c.clks_per_bit, 1);
        repeat (n) @(posedge vif.clk);
        vif.cts_n <= 1'b0;
      end
    end
  endtask
endclass
