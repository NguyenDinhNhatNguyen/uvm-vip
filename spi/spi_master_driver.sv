// Master: SCLK at the CPOL level, select of item.slave low, `bits` SCLK periods, select high, one half period gap.
// CPHA 0: data out before the first edge and on each trailing edge, MISO sampled on the leading edge.
// CPHA 1: data out on the leading edge, MISO sampled on the trailing edge.
class spi_master_driver extends uvm_driver #(spi_item);
  `uvm_component_utils(spi_master_driver)
  spi_cfg        cfg;
  virtual spi_if vif;
  uvm_analysis_port #(spi_item) sent_ap;   // item with the MISO data received
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    sent_ap = new("sent_ap", this);
    if (!uvm_config_db #(spi_cfg)::get(this, "", "cfg", cfg) || cfg.vif == null)
      `uvm_fatal(get_name(), "No spi_cfg with a vif in the config db (key \"cfg\")")
    vif = cfg.vif;
  endfunction
  task run_phase(uvm_phase phase);
    spi_item req;
    vif.CS_n   <= 1;
    vif.CS_X_n <= '1;
    vif.SCLK   <= cfg.cpol;
    vif.MOSI   <= 0;
    forever begin
      seq_item_port.get_next_item(req);
      drive(req);
      sent_ap.write(req);
      seq_item_port.item_done();
    end
  endtask
  function int unsigned pos(int unsigned k, int unsigned n);
    return cfg.lsb_first ? k : n - 1 - k;
  endfunction
  // virtual so a test can inject a select bug
  virtual task set_cs(int unsigned s, bit v);
    if (s == 0) vif.CS_n <= v;
    else        vif.CS_X_n[s] <= v;
  endtask
  task half();
    repeat (cfg.half_period) @(posedge vif.clk);
  endtask
  task drive(spi_item t);
    bit [31:0] rx = 0;
    if (t.slave > 7) `uvm_fatal(get_name(), $sformatf("slave %0d, expected 0 to 7", t.slave))
    @(posedge vif.clk);
    vif.SCLK <= cfg.cpol;
    half();
    set_cs(t.slave, 0);
    if (!cfg.cpha) vif.MOSI <= t.mosi[pos(0, t.bits)];
    half();
    for (int k = 0; k < t.bits; k++) begin
      vif.SCLK <= !cfg.cpol;                               // leading edge
      if (!cfg.cpha) rx[pos(k, t.bits)] = vif.MISO;
      else           vif.MOSI <= t.mosi[pos(k, t.bits)];
      half();
      vif.SCLK <= cfg.cpol;                                // trailing edge
      if (cfg.cpha) rx[pos(k, t.bits)] = vif.MISO;
      else if (k + 1 < t.bits) vif.MOSI <= t.mosi[pos(k + 1, t.bits)];
      half();
    end
    set_cs(t.slave, 1);
    t.miso = rx;
    half();
  endtask
endclass
