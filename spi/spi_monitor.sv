// One item per low period of a select. The monitor of an active master watches all selects, any other monitor
// watches the one of cfg.slave_id, so with several slaves use one passive agent per slave.
// Samples MOSI and MISO on the sampling edge of the mode (cfg.cpol, cfg.cpha),
// counts the bits and packs them by cfg.lsb_first. Works the same in active and passive mode.
class spi_monitor extends uvm_monitor;
  `uvm_component_utils(spi_monitor)
  spi_cfg        cfg;
  virtual spi_if vif;
  uvm_analysis_port #(spi_item) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if (!uvm_config_db #(spi_cfg)::get(this, "", "cfg", cfg) || cfg.vif == null)
      `uvm_fatal(get_name(), "No spi_cfg with a vif in the config db (key \"cfg\")")
    vif = cfg.vif;
  endfunction
  // the watched select that is low, -1 for none
  function int selected();
    if (cfg.is_active == UVM_ACTIVE && cfg.is_master) begin
      for (int i = 0; i < 8; i++) if (vif.sel_n[i] === 1'b0) return i;
      return -1;
    end
    return (vif.sel_n[cfg.slave_id] === 1'b0) ? int'(cfg.slave_id) : -1;
  endfunction
  task run_phase(uvm_phase phase);
    spi_item     t;
    bit          mo[$], mi[$];
    bit          prev;
    int          s;
    forever begin
      do @(posedge vif.clk); while (selected() < 0);
      s = selected();
      mo.delete();
      mi.delete();
      prev = vif.SCLK;
      forever begin
        @(posedge vif.clk);
        if (selected() != s) break;
        if (vif.SCLK !== prev) begin
          // sampling edge: leading (leaves the CPOL level) when CPHA 0, trailing when CPHA 1
          if ((prev == cfg.cpol) != cfg.cpha) begin
            mo.push_back(vif.MOSI);
            mi.push_back(vif.MISO);
          end
          prev = vif.SCLK;
        end
      end
      if (mo.size() == 0 || mo.size() > 32) begin
        `uvm_error(get_name(), $sformatf("select %0d low with %0d bits, expected 1 to 32", s, mo.size()))
        continue;
      end
      t      = spi_item::type_id::create("t");
      t.bits = mo.size();
      t.slave = s;
      t.mode = {cfg.cpol, cfg.cpha};
      t.mosi = 0;
      t.miso = 0;
      foreach (mo[k]) begin
        t.mosi[cfg.lsb_first ? k : t.bits - 1 - k] = mo[k];
        t.miso[cfg.lsb_first ? k : t.bits - 1 - k] = mi[k];
      end
      `uvm_info(get_name(), t.convert2string(), UVM_HIGH)
      ap.write(t);
    end
  endtask
endclass
