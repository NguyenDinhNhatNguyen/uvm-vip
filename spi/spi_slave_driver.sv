// Slave responder: takes one item per transfer, waits for CS_n low, shifts item.miso out and item.mosi in.
// It runs on `clk` and sees an SCLK edge one clock after it happens, so MISO changes one clock after the master's edge.
// is_leading() is virtual so a test can inject an edge bug.
class spi_slave_driver extends uvm_driver #(spi_item);
  `uvm_component_utils(spi_slave_driver)
  spi_cfg        cfg;
  virtual spi_if vif;
  uvm_analysis_port #(spi_item) sent_ap;   // item with the MOSI data received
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
  function int unsigned pos(int unsigned k, int unsigned n);
    return cfg.lsb_first ? k : n - 1 - k;
  endfunction
  virtual function bit is_leading(bit prev_sclk);
    return prev_sclk == cfg.cpol;
  endfunction
  task run_phase(uvm_phase phase);
    spi_item req;
    vif.MISO <= 0;
    forever begin
      seq_item_port.get_next_item(req);
      respond(req);
      sent_ap.write(req);
      seq_item_port.item_done();
    end
  endtask
  task respond(spi_item t);
    bit [31:0]   rx = 0;
    int unsigned k = 0;
    bit          prev;
    @(posedge vif.clk iff vif.CS_n === 1'b0);
    prev = vif.SCLK;
    if (!cfg.cpha) vif.MISO <= t.miso[pos(0, t.bits)];
    forever begin
      @(posedge vif.clk);
      if (vif.CS_n !== 1'b0) break;
      if (vif.SCLK !== prev) begin
        if (is_leading(prev)) begin
          if (!cfg.cpha) begin if (k < t.bits) rx[pos(k, t.bits)] = vif.MOSI; end
          else if (k < t.bits) vif.MISO <= t.miso[pos(k, t.bits)];
        end
        else begin
          if (cfg.cpha) begin if (k < t.bits) rx[pos(k, t.bits)] = vif.MOSI; end
          k++;
          if (!cfg.cpha && k < t.bits) vif.MISO <= t.miso[pos(k, t.bits)];
        end
        prev = vif.SCLK;
      end
    end
    t.mosi = rx;
    vif.MISO <= 0;
  endtask
endclass
