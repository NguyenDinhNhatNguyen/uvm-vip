// Slaves 0, 1 and 7 on one bus, each with its own mode and bit order. All slaves have their next answer ready
// during the whole step, so a slave that reacts to the select of another one is seen.
class vip_spi_multi_test extends vip_base_test;
  `uvm_component_utils(vip_spi_multi_test)
  vip_spi_multi_env env4;
  spi_cfg           m_cfg, s_cfg[3], p_cfg[3];
  int unsigned      ids[3] = '{0, 1, 7};
  spi_item          list[$];      // the transfers of one step. slave is the index into ids here
  bit               timed_out;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_cfg = spi_cfg::type_id::create("m_cfg");
    m_cfg.has_cov = 0;
    if (!uvm_config_db #(virtual spi_if)::get(this, "", "spi_vif", m_cfg.vif))
      `uvm_fatal(get_name(), "no spi_vif")
    uvm_config_db #(spi_cfg)::set(this, "env4.spi_m", "cfg", m_cfg);
    foreach (ids[i]) begin
      s_cfg[i] = spi_cfg::type_id::create($sformatf("s_cfg%0d", i));
      s_cfg[i].vif       = m_cfg.vif;
      s_cfg[i].is_master = 0;
      s_cfg[i].has_cov   = 0;
      s_cfg[i].slave_id  = ids[i];
      p_cfg[i] = spi_cfg::type_id::create($sformatf("p_cfg%0d", i));
      p_cfg[i].vif       = m_cfg.vif;
      p_cfg[i].is_active = UVM_PASSIVE;
      p_cfg[i].slave_id  = ids[i];
      uvm_config_db #(spi_cfg)::set(this, $sformatf("env4.spi_s%0d", i), "cfg", s_cfg[i]);
      uvm_config_db #(spi_cfg)::set(this, $sformatf("env4.spi_p%0d", i), "cfg", p_cfg[i]);
    end
    if (bug == 9)  spi_slave_driver::type_id::set_inst_override(spi_stuck_slave_driver::get_type(), "env4.spi_s1.s_driver", this);
    if (bug == 10) spi_master_driver::type_id::set_type_override(spi_two_cs_driver::get_type());
    env4 = vip_spi_multi_env::type_id::create("env4", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    foreach (ids[i]) env4.spi_chk[i].slave_id = ids[i];
  endfunction
  function void set_modes(int unsigned round);
    foreach (ids[i]) begin
      {s_cfg[i].cpol, s_cfg[i].cpha} = 2'(i + round);
      s_cfg[i].lsb_first = i[0] ^ round[1];
      p_cfg[i].cpol = s_cfg[i].cpol; p_cfg[i].cpha = s_cfg[i].cpha; p_cfg[i].lsb_first = s_cfg[i].lsb_first;
    end
  endfunction
  function void add(int unsigned idx, int unsigned bits);
    spi_item t = spi_item::type_id::create("t");
    t.slave = idx; t.bits = bits; t.mosi = $urandom; t.miso = $urandom;
    list.push_back(t);
  endfunction
  // the master uses the mode and the bit order of the slave it talks to
  task master_run();
    foreach (list[k]) begin
      spi_one_seq  s = spi_one_seq::type_id::create("s");
      int unsigned i = list[k].slave;
      m_cfg.cpol = s_cfg[i].cpol; m_cfg.cpha = s_cfg[i].cpha; m_cfg.lsb_first = s_cfg[i].lsb_first;
      m_cfg.vif.cpol = m_cfg.cpol;
      s.n_bits = list[k].bits; s.slave_no = ids[i]; s.d_mosi = list[k].mosi;
      s.start(env4.spi_m.sequencer);
    end
  endtask
  task slave_run(int unsigned i);
    foreach (list[k]) if (list[k].slave == i) begin
      spi_one_seq s = spi_one_seq::type_id::create("s");
      s.n_bits = list[k].bits; s.d_miso = list[k].miso;
      s.start(env4.spi_s[i].sequencer);
    end
  endtask
  // the monitor of the master must have seen the whole list, in order
  function void check_master_monitor();
    spi_item t;
    foreach (list[k]) begin
      if (!env4.m_mon.try_get(t)) begin
        `uvm_error(get_name(), $sformatf("master monitor saw %0d of %0d transfers", k, list.size()))
        return;
      end
      list[k].slave = ids[list[k].slave];
      if (!list[k].compare(t))
        `uvm_error(get_name(), $sformatf("master monitor, transfer %0d: EXPECTED %s ACTUAL %s", k, list[k].convert2string(), t.convert2string()))
    end
    if (env4.m_mon.used() != 0) `uvm_error(get_name(), "master monitor saw more transfers than were sent")
  endfunction
  task run_list();
    int unsigned n0[3], n[3];
    foreach (n[i]) n0[i] = env4.spi_chk[i].n_chk;
    foreach (list[k]) n[list[k].slave]++;
    fork
      fork
        master_run();
        slave_run(0);
        slave_run(1);
        slave_run(2);
      join
      begin
        repeat (1000 + 400 * list.size()) @(posedge m_cfg.vif.clk);
        timed_out = 1;
        `uvm_error(get_name(), "a master or slave transfer did not finish")
      end
    join_any
    disable fork;
    repeat (5) @(posedge m_cfg.vif.clk);
    foreach (n[i]) if (env4.spi_chk[i].n_chk - n0[i] != n[i])
      `uvm_error(get_name(), $sformatf("slave %0d: %0d transfers checked, %0d sent", ids[i], env4.spi_chk[i].n_chk - n0[i], n[i]))
    check_master_monitor();
    if (m_cfg.vif.MISO !== 1'bz)
      `uvm_error(get_name(), $sformatf("MISO is %b with no slave selected, expected Z", m_cfg.vif.MISO))
    list.delete();
  endtask
  task run_phase(uvm_phase phase);
    int unsigned order[10] = '{0, 0, 1, 1, 2, 2, 0, 2, 1, 0};   // all 9 pairs of two slaves in a row
    int unsigned b;
    phase.raise_objection(this);
    repeat (5) @(posedge m_cfg.vif.clk);
    b = errs_all();
    for (int round = 0; round < 4 && !timed_out; round++) begin
      set_modes(round);
      foreach (order[k]) add(order[k], 8);
      run_list();
    end
    checkpoint("slaves 0, 1 and 7 in every order of two, each slave in all 4 modes", b);
    if (timed_out) begin
      phase.drop_objection(this);
      return;
    end
    b = errs_all();
    for (int round = 0; round < 4 && !timed_out; round++) begin
      set_modes(round);
      repeat (50) add($urandom_range(2), $urandom_range(32, 1));
      run_list();
    end
    checkpoint("200 random transfers to 3 slaves, 1 to 32 bits", b);
    phase.drop_objection(this);
  endtask
endclass
