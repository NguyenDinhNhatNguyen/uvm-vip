// APB master VIP against APB slave VIP on bus apb1: directed and random traffic, 0 to 5 wait states,
// PSLVERR at or above MEM_BYTES. apb_sb checks the master stream against its memory model and the passive monitor.
class vip_apb_slave_test extends vip_base_test;
  `uvm_component_utils(vip_apb_slave_test)
  vip_slave_env env2;
  apb_cfg       m_cfg, p_cfg, s_cfg;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_cfg = apb_cfg::type_id::create("m_cfg");
    p_cfg = apb_cfg::type_id::create("p_cfg");
    s_cfg = apb_cfg::type_id::create("s_cfg");
    if (!uvm_config_db #(virtual apb_if)::get(this, "", "apb1_vif", m_cfg.vif))
      `uvm_fatal(get_name(), "no apb1_vif")
    p_cfg.vif       = m_cfg.vif;
    p_cfg.is_active = UVM_PASSIVE;
    p_cfg.has_cov   = 0;
    s_cfg.vif       = m_cfg.vif;
    s_cfg.has_cov   = 0;
    s_cfg.max_wait  = 5;
    s_cfg.err_base  = MEM_BYTES;
    uvm_config_db #(apb_cfg)::set(this, "env2.apb_m", "cfg", m_cfg);
    uvm_config_db #(apb_cfg)::set(this, "env2.apb_p", "cfg", p_cfg);
    uvm_config_db #(apb_cfg)::set(this, "env2.apb_s", "cfg", s_cfg);
    if (bug == 6) apb_slave_driver::type_id::set_type_override(apb_bad_slave_driver::get_type());
    env2 = vip_slave_env::type_id::create("env2", this);
  endfunction
  task run_phase(uvm_phase phase);
    apb_dir_seq  s = apb_dir_seq::type_id::create("s");
    apb_rand_seq r = apb_rand_seq::type_id::create("r");
    apb_one_read_seq    one = apb_one_read_seq::type_id::create("one");
    vip_timeout_catcher c   = vip_timeout_catcher::type_id::create("c");
    int unsigned b;
    phase.raise_objection(this);
    @(posedge m_cfg.vif.PCLK iff m_cfg.vif.PRESETn === 1'b1);

    b = errs_all();
    s.start(env2.apb_m.sequencer);
    checkpoint("slave agent: 4 words written and read back, PSLVERR above the memory", b);

    b = errs_all();
    r.n = 400;
    r.addr_lo = 0;
    r.addr_hi = MEM_BYTES + 'h3C;
    r.start(env2.apb_m.sequencer);
    checkpoint("slave agent: 400 random transfers, byte strobes, back-to-back, wait states", b);

    // the slave answers after more clocks than ready_timeout, the driver has to give up
    b = errs_all();
    uvm_report_cb::add(null, c);
    m_cfg.vif.checks_on = 0;               // leaving ACCESS without PREADY breaks A_STABLE_WAIT on purpose
    s_cfg.min_wait = m_cfg.ready_timeout + 16;
    s_cfg.max_wait = s_cfg.min_wait;
    one.start(env2.apb_m.sequencer);
    repeat (40) @(posedge m_cfg.vif.PCLK);  // the slave model finishes its wait states
    m_cfg.vif.checks_on = 1;
    s_cfg.min_wait = 0;
    s_cfg.max_wait = 5;
    uvm_report_cb::delete(null, c);
    if (c.n != 1) `uvm_error(get_name(), $sformatf("PREADY timeout errors EXPECTED 1 ACTUAL %0d", c.n))
    s.start(env2.apb_m.sequencer);
    checkpoint("PREADY timeout: one driver error, then normal transfers", b);

    repeat (10) @(posedge m_cfg.vif.PCLK);
    phase.drop_objection(this);
  endtask
endclass
