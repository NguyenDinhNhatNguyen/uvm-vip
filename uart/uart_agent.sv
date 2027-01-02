class uart_agent extends uvm_agent;
  `uvm_component_utils(uart_agent)
  uart_cfg       cfg;
  uart_sequencer sequencer;
  uart_driver    driver;
  uart_monitor   monitor;
  uart_cov       cov;
  uart_cts_driver cts_driver;   // only with cfg.drive_cts, also in a passive agent
  uvm_analysis_port #(uart_item) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
`ifdef IVL_UVM
  function void build_phase(uvm_phase phase);
    uart_cfg c;
    super.build_phase(phase);
    if (!uvm_config_db #(uart_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_name(), "No uart_cfg in the config db (key \"cfg\")")
    c = cfg;
    is_active = c.is_active;
    uvm_config_db #(uart_cfg)::set(this, "*", "cfg", cfg);
    ap      = new("ap", this);
    monitor = uart_monitor::type_id::create("monitor", this);
    if (c.has_cov) cov = uart_cov::type_id::create("cov", this);
    if (c.drive_cts) cts_driver = uart_cts_driver::type_id::create("cts_driver", this);
`else  // IVL_UVM
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(uart_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal(get_name(), "No uart_cfg in the config db (key \"cfg\")")
    is_active = cfg.is_active;
    uvm_config_db #(uart_cfg)::set(this, "*", "cfg", cfg);
    ap      = new("ap", this);
    monitor = uart_monitor::type_id::create("monitor", this);
    if (cfg.has_cov) cov = uart_cov::type_id::create("cov", this);
    if (cfg.drive_cts) cts_driver = uart_cts_driver::type_id::create("cts_driver", this);
`endif  // IVL_UVM
    if (get_is_active() == UVM_ACTIVE) begin
      sequencer = uart_sequencer::type_id::create("sequencer", this);
      driver    = uart_driver::type_id::create("driver", this);
    end
  endfunction
`ifdef IVL_UVM
  function void connect_phase(uvm_phase phase);
    uart_cfg       c;
    uart_monitor   mon;
    uart_cov       cv;
    uart_driver    drv;
    uart_sequencer sqr;
    super.connect_phase(phase);
    c = cfg; mon = monitor; cv = cov; drv = driver; sqr = sequencer;
    mon.ap.connect(ap);
    if (c.has_cov) mon.ap.connect(cv.analysis_export);
    if (get_is_active() == UVM_ACTIVE) drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
`else  // IVL_UVM
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    monitor.ap.connect(ap);
    if (cfg.has_cov) monitor.ap.connect(cov.analysis_export);
    if (get_is_active() == UVM_ACTIVE) driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction
`endif  // IVL_UVM
  function void end_of_elaboration_phase(uvm_phase phase);
    `uvm_info(get_name(), $sformatf("mode %s, %s", get_is_active() == UVM_ACTIVE ? "ACTIVE" : "PASSIVE", cfg.convert2string()), UVM_LOW)
  endfunction
endclass
