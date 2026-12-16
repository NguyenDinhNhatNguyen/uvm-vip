// Active: master or slave driver by cfg.is_master, plus monitor. Passive: monitor only.
class spi_agent extends uvm_agent;
  `uvm_component_utils(spi_agent)
  spi_cfg           cfg;
  spi_sequencer     sequencer;
  spi_master_driver m_driver;
  spi_slave_driver  s_driver;
  spi_monitor       monitor;
  spi_cov           cov;
  uvm_analysis_port #(spi_item) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(spi_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_name(), "No spi_cfg in the config db (key \"cfg\")")
    is_active = cfg.is_active;
    uvm_config_db #(spi_cfg)::set(this, "*", "cfg", cfg);
    ap      = new("ap", this);
    monitor = spi_monitor::type_id::create("monitor", this);
    if (cfg.has_cov) cov = spi_cov::type_id::create("cov", this);
    if (get_is_active() == UVM_ACTIVE) begin
      sequencer = spi_sequencer::type_id::create("sequencer", this);
      if (cfg.is_master) m_driver = spi_master_driver::type_id::create("m_driver", this);
      else               s_driver = spi_slave_driver::type_id::create("s_driver", this);
    end
  endfunction
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    monitor.ap.connect(ap);
    if (cfg.has_cov) monitor.ap.connect(cov.analysis_export);
    if (get_is_active() == UVM_ACTIVE) begin
      if (cfg.is_master) m_driver.seq_item_port.connect(sequencer.seq_item_export);
      else               s_driver.seq_item_port.connect(sequencer.seq_item_export);
    end
  endfunction
  function void end_of_elaboration_phase(uvm_phase phase);
    `uvm_info(get_name(), $sformatf("mode %s %s, %s", get_is_active() == UVM_ACTIVE ? "ACTIVE" : "PASSIVE",
              cfg.is_master ? "master" : "slave", cfg.convert2string()), UVM_LOW)
  endfunction
endclass
