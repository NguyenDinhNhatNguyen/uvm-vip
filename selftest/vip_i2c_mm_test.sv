// Two I2C masters on one bus. Directed: both start together and one of them must win at a known bit.
// Random: both send all the time. Not used: one master sends a repeated START or STOP while the other one still sends
// data after the same bits, UM10204 3.1.8 leaves that undefined. So every write has its own pointer byte per master,
// and a read ends with a STOP.
class vip_i2c_mm_test extends vip_base_test;

  `uvm_component_utils(vip_i2c_mm_test)

  vip_i2c_mm_env env4;
  i2c_cfg        m_cfg[2], s_cfg, p_cfg;
  bit            timed_out;
  int unsigned   al0[2], chk0, same0;   // counters at the start of a step

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    virtual i2c_if v;
    super.build_phase(phase);
    if (!uvm_config_db #(virtual i2c_if)::get(this, "", "i2c_vif", v))
      `uvm_fatal(get_name(), "no i2c_vif")
    foreach (m_cfg[i]) begin
      m_cfg[i] = i2c_cfg::type_id::create($sformatf("m_cfg%0d", i));
      m_cfg[i].vif          = v;
      m_cfg[i].has_cov      = 0;
      m_cfg[i].master_id    = i;
      m_cfg[i].multi_master = 1;
      uvm_config_db #(i2c_cfg)::set(this, $sformatf("env4.i2c_m%0d", i), "cfg", m_cfg[i]);
    end
    s_cfg = i2c_cfg::type_id::create("s_cfg");
    p_cfg = i2c_cfg::type_id::create("p_cfg");
    s_cfg.vif       = v;
    s_cfg.is_master = 0;
    s_cfg.has_cov   = 0;
    p_cfg.vif       = v;
    p_cfg.is_active = UVM_PASSIVE;
    uvm_config_db #(i2c_cfg)::set(this, "env4.i2c_s", "cfg", s_cfg);
    uvm_config_db #(i2c_cfg)::set(this, "env4.i2c_p", "cfg", p_cfg);
    if (bug == 11) i2c_master_driver::type_id::set_inst_override(i2c_deaf_master_driver::get_type(), "env4.i2c_m1.m_driver", this);
    if (bug == 12) i2c_master_driver::type_id::set_inst_override(i2c_rude_master_driver::get_type(), "env4.i2c_m1.m_driver", this);
    env4 = vip_i2c_mm_env::type_id::create("env4", this);
  endfunction

  task xfer(int unsigned id, bit [9:0] a, bit r, bit [7:0] w[$], int unsigned nrd, bit rs = 0);
    i2c_one_seq s = i2c_one_seq::type_id::create("s");
    s.a = a; s.r = r; s.wdata = w; s.nrd = nrd; s.end_rs = rs;
    s.start(env4.i2c_m[id].sequencer);
  endtask

  task automatic rand_mix(int unsigned id, int unsigned n);
    bit [7:0] w[$];
    for (int k = 0; k < n; k++) begin
      bit       r = $urandom_range(1);
      bit [9:0] a = ($urandom_range(99) < 20) ? 10'h051 : s_cfg.slave_addr;
      w.delete();
      if (!r) begin
        w.push_back({id[0], 7'($urandom)});
        repeat ($urandom_range(5)) w.push_back($urandom);
      end
      xfer(id, a, r, w, r ? $urandom_range(3, 1) : 0, (!r && k < n - 1) ? $urandom_range(1) : 0);
      if ($urandom_range(3) == 0) repeat ($urandom_range(200)) @(posedge s_cfg.vif.clk);
    end
  endtask

  function void step_start();
    i2c_item t;
    while (env4.bus.try_get(t));
    foreach (al0[i]) al0[i] = env4.i2c_m[i].m_driver.n_al;
    chk0  = env4.i2c_chk.n_chk;
    same0 = env4.i2c_chk.n_same;
  endfunction

  // transfers on the bus, arbitrations lost by each master, transfers that both masters sent together
  function void expect_step(int unsigned n_bus, int unsigned al_0, int unsigned al_1, int unsigned same = 0);
    int unsigned b = env4.i2c_chk.n_chk - chk0, s = env4.i2c_chk.n_same - same0;
    int unsigned a0 = env4.i2c_m[0].m_driver.n_al - al0[0], a1 = env4.i2c_m[1].m_driver.n_al - al0[1];
    if (b != n_bus || a0 != al_0 || a1 != al_1 || s != same)
      `uvm_error(get_name(), $sformatf("EXPECTED %0d transfers, lost %0d and %0d, %0d shared ACTUAL %0d, lost %0d and %0d, %0d shared",
                                       n_bus, al_0, al_1, same, b, a0, a1, s))
  endfunction

  // the next transfer on the bus must be this one
  function void expect_bus(bit [9:0] a, bit r, int d0 = -1, int len = -1);
    i2c_item t;
    if (!env4.bus.try_get(t)) `uvm_error(get_name(), "a transfer is missing on the bus")
    else if (t.addr != a || t.rw != r || (d0 >= 0 && (t.data.size() == 0 || t.data[0] != d0)) || (len >= 0 && t.data.size() != len))
      `uvm_error(get_name(), $sformatf("order on the bus: EXPECTED addr=0x%02h %s first byte 0x%02h length %0d ACTUAL %s",
                                       a, r ? "RD" : "WR", d0, len, t.convert2string()))
  endfunction

  task idle(int unsigned n);
    repeat (n) @(posedge s_cfg.vif.clk);
  endtask

  task steps();
    int unsigned  b;
    bit [9:0]     a = s_cfg.slave_addr;

    b = errs_all(); step_start();
    fork
      xfer(0, 10'h051, 0, '{8'h01, 8'h02}, 0);
      xfer(1, a, 0, '{8'h90, 8'h11, 8'h22}, 0);
    join
    idle(20);
    expect_step(2, 1, 0);
    expect_bus(a, 0, 8'h90);
    expect_bus(10'h051, 0);
    checkpoint("different addresses: 0x50 wins against 0x51, then 0x51 is sent", b);

    b = errs_all(); step_start();
    fork
      xfer(0, a, 1, '{}, 2);
      xfer(1, a, 0, '{8'h90, 8'h33}, 0);
    join
    idle(20);
    expect_step(2, 1, 0);
    expect_bus(a, 0, 8'h90);
    expect_bus(a, 1);
    checkpoint("same address: the write wins against the read", b);

    b = errs_all(); step_start();
    fork
      xfer(0, a, 0, '{8'h10, 8'h5A, 8'hF0}, 0);
      xfer(1, a, 0, '{8'h10, 8'h5A, 8'hF1}, 0);
    join
    idle(20);
    expect_step(2, 0, 1);
    expect_bus(a, 0, 8'h10);
    expect_bus(a, 0, 8'h10);
    checkpoint("the last bit of the third data byte decides", b);

    b = errs_all(); step_start();
    fork
      xfer(0, a, 1, '{}, 2);
      xfer(1, a, 1, '{}, 4);
    join
    idle(20);
    expect_step(2, 1, 0);
    expect_bus(a, 1, -1, 4);
    expect_bus(a, 1, -1, 2);
    checkpoint("reads of 2 and 4 bytes: the NACK loses against the ACK", b);

    b = errs_all(); step_start();
    fork
      xfer(0, a, 0, '{8'h20, 8'h77, 8'h88}, 0);
      xfer(1, a, 0, '{8'h20, 8'h77, 8'h88}, 0);
    join
    idle(20);
    expect_step(1, 0, 0, 1);
    checkpoint("the same transfer from both masters: one on the bus, none is lost", b);

    b = errs_all(); step_start();
    fork
      xfer(0, a, 0, '{8'h30, 8'h01, 8'h02, 8'h03}, 0);
      begin
        idle(150);
        xfer(1, 10'h000, 0, '{}, 0);
      end
    join
    idle(20);
    expect_step(2, 0, 0);
    expect_bus(a, 0, 8'h30);
    expect_bus(10'h000, 0);
    checkpoint("a master that is asked while the bus is busy waits for the STOP", b);

    b = errs_all(); step_start();
    m_cfg[1].half_period = 9;
    s_cfg.stretch        = 7;
    fork
      xfer(0, a, 0, '{8'h40, 8'h0F}, 0);
      xfer(1, a, 0, '{8'hC0, 8'h0E}, 0);
    join
    idle(20);
    expect_step(2, 0, 1);
    // the slow master must win too: it may not look at SDA after the fast one ended the high period
    step_start();
    fork
      xfer(0, a, 0, '{8'hC0, 8'h0F}, 0);
      xfer(1, a, 0, '{8'h40, 8'h0E}, 0);
    join
    idle(20);
    expect_step(2, 1, 0);
    expect_bus(a, 0, 8'h40);
    fork
      rand_mix(0, 20);
      rand_mix(1, 20);
    join
    idle(20);
    m_cfg[1].half_period = 5;
    s_cfg.stretch        = 0;
    checkpoint("SCL half periods of 5 and 9 clocks, and a slave that stretches SCL", b);

    b = errs_all(); step_start();
    fork
      rand_mix(0, 100);
      rand_mix(1, 100);
    join
    idle(20);
    foreach (al0[i])
      if (env4.i2c_m[i].m_driver.n_al == al0[i]) `uvm_error(get_name(), $sformatf("master %0d never lost an arbitration", i))
    if (env4.i2c_chk.n_chk - chk0 + env4.i2c_chk.n_same - same0 != 200)
      `uvm_error(get_name(), $sformatf("%0d transfers on the bus and %0d shared, expected 200 together",
                                       env4.i2c_chk.n_chk - chk0, env4.i2c_chk.n_same - same0))
    checkpoint($sformatf("200 random transfers from two masters, %0d and %0d arbitrations lost, %0d shared",
               env4.i2c_m[0].m_driver.n_al - al0[0], env4.i2c_m[1].m_driver.n_al - al0[1], env4.i2c_chk.n_same - same0), b);
  endtask

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    idle(5);
    fork
      begin
        fork
          steps();
          begin
            idle(400000);
            timed_out = 1;
          end
        join_any
        disable fork;
      end
    join
    if (timed_out) `uvm_error(get_name(), "the steps did not finish, a master hangs")
    phase.drop_objection(this);
  endtask

endclass
