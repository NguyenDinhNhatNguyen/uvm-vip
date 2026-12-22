// I2C master VIP against the slave VIP: writes, write pointer + repeated START + read, a wrong address,
// random transfers, then the same random mix with clock stretching by the slave.
class vip_i2c_test extends vip_base_test;
  `uvm_component_utils(vip_i2c_test)
  vip_i2c_env env4;
  i2c_cfg     m_cfg, s_cfg, p_cfg;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_cfg = i2c_cfg::type_id::create("m_cfg");
    s_cfg = i2c_cfg::type_id::create("s_cfg");
    p_cfg = i2c_cfg::type_id::create("p_cfg");
    if (!uvm_config_db #(virtual i2c_if)::get(this, "", "i2c_vif", m_cfg.vif))
      `uvm_fatal(get_name(), "no i2c_vif")
    s_cfg.vif       = m_cfg.vif;
    s_cfg.is_master = 0;
    s_cfg.has_cov   = 0;
    p_cfg.vif       = m_cfg.vif;
    p_cfg.is_active = UVM_PASSIVE;
    m_cfg.has_cov   = 0;
    uvm_config_db #(i2c_cfg)::set(this, "env4.i2c_m", "cfg", m_cfg);
    uvm_config_db #(i2c_cfg)::set(this, "env4.i2c_s", "cfg", s_cfg);
    uvm_config_db #(i2c_cfg)::set(this, "env4.i2c_p", "cfg", p_cfg);
    if (bug == 5) i2c_slave_driver::type_id::set_type_override(i2c_bad_slave_driver::get_type());
    env4 = vip_i2c_env::type_id::create("env4", this);
  endfunction
  task xfer(bit [9:0] a, bit r, bit [7:0] w[$], int unsigned nrd, bit rs, bit ten = 0);
    i2c_one_seq s = i2c_one_seq::type_id::create("s");
    s.ten = ten; s.a = a; s.r = r; s.wdata = w; s.nrd = nrd; s.end_rs = rs;
    s.start(env4.i2c_m.sequencer);
  endtask
  task rand_mix(int unsigned n);
    bit [7:0] w[$];
    for (int k = 0; k < n; k++) begin
      bit       ten = s_cfg.ten_bit;
      bit [9:0] a   = s_cfg.slave_addr;
      bit       r   = $urandom_range(1);
      if ($urandom_range(99) < 20) begin
        if (!ten) a = 10'h051;
        else case ($urandom_range(2))
          0: a[0] = !a[0];                     // the low byte is wrong
          1: a[9] = !a[9];                     // the first byte is wrong
          2: begin ten = 0; a = a[6:0]; end    // 7-bit address
        endcase
      end
      w.delete();
      if (!r) repeat ($urandom_range(5)) w.push_back($urandom);
      // the last transfer ends with a STOP, so the monitor closes it before the next phase
      xfer(a, r, w, r ? $urandom_range(6, 1) : 0, (k < n - 1) ? $urandom_range(1) : 0, ten);
    end
  endtask
  task run_phase(uvm_phase phase);
    int unsigned b;
    phase.raise_objection(this);
    repeat (5) @(posedge m_cfg.vif.clk);

    b = errs_all();
    xfer(s_cfg.slave_addr, 0, '{8'h10, 8'h00, 8'hFF, 8'h5A, 8'hA5}, 0, 0);
    checkpoint("write: pointer 0x10, then 00 FF 5A A5", b);

    b = errs_all();
    xfer(s_cfg.slave_addr, 0, '{8'h10}, 0, 1);
    xfer(s_cfg.slave_addr, 1, '{}, 4, 0);
    checkpoint("write pointer 0x10, repeated START, read 4 bytes back", b);

    b = errs_all();
    xfer(7'h51, 0, '{8'h01, 8'h02}, 0, 0);
    xfer(7'h51, 1, '{}, 2, 0);
    checkpoint("wrong address 0x51: NACK, master stops", b);

    b = errs_all();
    rand_mix(40);
    checkpoint("40 random transfers, 20 percent to a wrong address, random repeated START", b);

    b = errs_all();
    s_cfg.stretch = 7;
    rand_mix(20);
    s_cfg.stretch = 0;
    checkpoint("20 random transfers with the slave stretching SCL for 7 clocks after each ACK", b);

    b = errs_all();
    s_cfg.ten_bit         = 1;
    s_cfg.slave_addr      = 10'h2A7;
    env4.i2c_chk.ten_bit    = 1;
    env4.i2c_chk.slave_addr = 10'h2A7;
    xfer(10'h2A7, 0, '{8'h20, 8'h12, 8'h34, 8'h56}, 0, 0, 1);
    xfer(10'h2A7, 0, '{8'h20}, 0, 1, 1);
    xfer(10'h2A7, 1, '{}, 3, 0, 1);
    checkpoint("10-bit address 0x2A7: write, then pointer, repeated START and read back", b);

    b = errs_all();
    rand_mix(40);
    s_cfg.stretch = 7;
    rand_mix(20);
    s_cfg.stretch = 0;
    checkpoint("60 random transfers to the 10-bit slave, 20 percent to a wrong or 7-bit address, 20 with stretching", b);

    repeat (20) @(posedge m_cfg.vif.clk);
    phase.drop_objection(this);
  endtask
endclass
