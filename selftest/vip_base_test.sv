class vip_base_test extends uvm_test;
  `uvm_component_utils(vip_base_test)
  vip_env  env;
  apb_cfg  apb_m_cfg, apb_p_cfg;
  uart_cfg uart_a_cfg, uart_p_cfg;
  int      bug = 0;
  int      n_cp = 0;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    void'($value$plusargs("BUG=%d", bug));
    apb_m_cfg  = apb_cfg::type_id::create("apb_m_cfg");
    apb_p_cfg  = apb_cfg::type_id::create("apb_p_cfg");
    uart_a_cfg = uart_cfg::type_id::create("uart_a_cfg");
    uart_p_cfg = uart_cfg::type_id::create("uart_p_cfg");
    if (!uvm_config_db #(virtual apb_if)::get(this, "", "apb_vif", apb_m_cfg.vif))
      `uvm_fatal(get_name(), "no apb_vif")
    if (!uvm_config_db #(virtual uart_if)::get(this, "", "uart_drv_vif", uart_a_cfg.vif))
      `uvm_fatal(get_name(), "no uart_drv_vif")
    if (!uvm_config_db #(virtual uart_if)::get(this, "", "uart_mon_vif", uart_p_cfg.vif))
      `uvm_fatal(get_name(), "no uart_mon_vif")
    apb_p_cfg.vif       = apb_m_cfg.vif;
    apb_p_cfg.is_active = UVM_PASSIVE;
    apb_p_cfg.has_cov   = 0;
    uart_p_cfg.is_active = UVM_PASSIVE;
    uart_p_cfg.has_cov   = 0;
    uvm_config_db #(apb_cfg)::set(this, "env.apb_m", "cfg", apb_m_cfg);
    uvm_config_db #(apb_cfg)::set(this, "env.apb_p", "cfg", apb_p_cfg);
    uvm_config_db #(uart_cfg)::set(this, "env.uart_a", "cfg", uart_a_cfg);
    uvm_config_db #(uart_cfg)::set(this, "env.uart_p", "cfg", uart_p_cfg);
    if (bug == 1) apb_master_driver::type_id::set_type_override(apb_bad_driver::get_type());
    env = vip_env::type_id::create("env", this);
  endfunction
  function void end_of_elaboration_phase(uvm_phase phase);
    `uvm_info(get_name(), $sformatf("seed %0d, BUG=%0d", $get_initial_random_seed(), bug), UVM_NONE)
  endfunction
  // one numbered step in the log; PASS when no error was reported since the count `b0`
  function int unsigned errs_all();
    uvm_report_server rs = uvm_report_server::get_server();
    return rs.get_severity_count(UVM_ERROR) + rs.get_severity_count(UVM_FATAL);
  endfunction
  function void checkpoint(string what, int unsigned b0);
    n_cp++;
    `uvm_info("CHECKPOINT", $sformatf("%0d. %s ... %s", n_cp, what, errs_all() == b0 ? "PASS" : "FAIL"), UVM_NONE)
  endfunction
  function void report_phase(uvm_phase phase);
    uvm_report_server rs = uvm_report_server::get_server();
    int unsigned n = rs.get_severity_count(UVM_ERROR) + rs.get_severity_count(UVM_FATAL);
    `uvm_info(get_name(), n == 0 ? "TEST PASSED" : $sformatf("TEST FAILED (%0d errors)", n), UVM_NONE)
  endfunction
endclass
