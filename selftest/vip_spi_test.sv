// All four SPI modes, MSB and LSB first, lengths 1, 8, 16, 32 and random, corner data 0 and all ones.
class vip_spi_test extends vip_base_test;
  `uvm_component_utils(vip_spi_test)
  vip_spi_env env3;
  spi_cfg     m_cfg, s_cfg, p_cfg;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_cfg = spi_cfg::type_id::create("m_cfg");
    s_cfg = spi_cfg::type_id::create("s_cfg");
    p_cfg = spi_cfg::type_id::create("p_cfg");
    if (!uvm_config_db #(virtual spi_if)::get(this, "", "spi_vif", m_cfg.vif))
      `uvm_fatal(get_name(), "no spi_vif")
    s_cfg.vif       = m_cfg.vif;
    s_cfg.is_master = 0;
    s_cfg.has_cov   = 0;
    p_cfg.vif       = m_cfg.vif;
    p_cfg.is_active = UVM_PASSIVE;
    m_cfg.has_cov   = 0;
    uvm_config_db #(spi_cfg)::set(this, "env3.spi_m", "cfg", m_cfg);
    uvm_config_db #(spi_cfg)::set(this, "env3.spi_s", "cfg", s_cfg);
    uvm_config_db #(spi_cfg)::set(this, "env3.spi_p", "cfg", p_cfg);
    if (bug == 4) spi_slave_driver::type_id::set_type_override(spi_bad_slave_driver::get_type());
    env3 = vip_spi_env::type_id::create("env3", this);
  endfunction
  function void set_mode(int unsigned mode, bit lsb);
    spi_cfg c[3] = '{m_cfg, s_cfg, p_cfg};
    foreach (c[i]) begin
      c[i].cpol      = mode[1];
      c[i].cpha      = mode[0];
      c[i].lsb_first = lsb;
    end
    m_cfg.vif.cpol = mode[1];
  endfunction
  task xfer(int unsigned n, bit [31:0] mo, bit [31:0] mi);
    spi_one_seq sm = spi_one_seq::type_id::create("sm");
    spi_one_seq ss = spi_one_seq::type_id::create("ss");
    sm.n_bits = n; sm.d_mosi = mo; sm.d_miso = 0;
    ss.n_bits = n; ss.d_mosi = 0;  ss.d_miso = mi;
    fork
      ss.start(env3.spi_s.sequencer);
      sm.start(env3.spi_m.sequencer);
    join
  endtask
  task run_phase(uvm_phase phase);
    int unsigned lens[5] = '{1, 8, 16, 32, 0};
    int unsigned b, n;
    phase.raise_objection(this);
    repeat (5) @(posedge m_cfg.vif.clk);
    for (int mode = 0; mode < 4; mode++) begin
      b = errs_all();
      for (int lsb = 0; lsb < 2; lsb++) begin
        set_mode(mode, lsb);
        foreach (lens[i]) begin
          n = lens[i] ? lens[i] : $urandom_range(32, 2);
          xfer(n, 32'h0, 32'hFFFF_FFFF);
          xfer(n, 32'hFFFF_FFFF, 32'h0);
          repeat (4) xfer(n, $urandom, $urandom);
        end
      end
      checkpoint($sformatf("SPI mode %0d, MSB and LSB first, 1/8/16/32/random bits, 6 transfers each", mode), b);
    end
    repeat (10) @(posedge m_cfg.vif.clk);
    phase.drop_objection(this);
  endtask
endclass
