class vip_apb_test extends vip_base_test;
  `uvm_component_utils(vip_apb_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    apb_dir_seq  s = apb_dir_seq::type_id::create("s");
    apb_rand_seq r = apb_rand_seq::type_id::create("r");
    int unsigned b;
    phase.raise_objection(this);
    @(posedge apb_m_cfg.vif.PCLK iff apb_m_cfg.vif.PRESETn === 1'b1);
    b = errs_all(); checkpoint("reset released", b);

    b = errs_all();
    s.start(env.apb_m.sequencer);
    checkpoint("directed: 4 words written and read back, PSLVERR above the memory", b);

    b = errs_all();
    r.n = 400;
    r.addr_lo = 0;
    r.addr_hi = MEM_BYTES + 'h3C;
    r.start(env.apb_m.sequencer);
    checkpoint("400 random transfers with wait states and errors", b);

    repeat (10) @(posedge apb_m_cfg.vif.PCLK);
    phase.drop_objection(this);
  endtask
endclass
