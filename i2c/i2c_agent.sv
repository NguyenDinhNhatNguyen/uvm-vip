// Active: master or slave driver by cfg.is_master, plus monitor. Passive: monitor only.
class i2c_agent extends uvm_agent;
  `uvm_component_utils(i2c_agent)
  i2c_cfg           cfg;
  i2c_sequencer     sequencer;
  i2c_master_driver m_driver;
  i2c_slave_driver  s_driver;
  i2c_monitor       monitor;
  i2c_cov           cov;
  uvm_analysis_port #(i2c_item) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(i2c_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_name(), "No i2c_cfg in the config db (key \"cfg\")")
    is_active = cfg.is_active;
    uvm_config_db #(i2c_cfg)::set(this, "*", "cfg", cfg);
    ap      = new("ap", this);
    monitor = i2c_monitor::type_id::create("monitor", this);
    if (cfg.has_cov) cov = i2c_cov::type_id::create("cov", this);
    if (get_is_active() == UVM_ACTIVE) begin
      if (cfg.is_master) begin
        sequencer = i2c_sequencer::type_id::create("sequencer", this);
        m_driver  = i2c_master_driver::type_id::create("m_driver", this);
      end
      else s_driver = i2c_slave_driver::type_id::create("s_driver", this);
    end
  endfunction
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    monitor.ap.connect(ap);
    if (cfg.has_cov) monitor.ap.connect(cov.analysis_export);
    if (get_is_active() == UVM_ACTIVE && cfg.is_master) m_driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction
  function void end_of_elaboration_phase(uvm_phase phase);
    `uvm_info(get_name(), $sformatf("mode %s %s, %s", get_is_active() == UVM_ACTIVE ? "ACTIVE" : "PASSIVE",
              cfg.is_master ? "master" : "slave", cfg.convert2string()), UVM_LOW)
  endfunction
endclass
