// Two I2C master agents and one slave agent on one bus, plus a passive agent that only watches.
class vip_i2c_mm_env extends uvm_env;

  `uvm_component_utils(vip_i2c_mm_env)

  i2c_agent i2c_m[2], i2c_s, i2c_p;
  i2c_mm_sb i2c_chk;
  uvm_tlm_analysis_fifo #(i2c_item) bus;   // what the passive monitor saw, for the order of the winners

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    foreach (i2c_m[i]) i2c_m[i] = i2c_agent::type_id::create($sformatf("i2c_m%0d", i), this);
    i2c_s   = i2c_agent::type_id::create("i2c_s", this);
    i2c_p   = i2c_agent::type_id::create("i2c_p", this);
    i2c_chk = i2c_mm_sb::type_id::create("i2c_chk", this);
    bus     = new("bus", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    i2c_m[0].m_driver.sent_ap.connect(i2c_chk.m0_imp);
    i2c_m[1].m_driver.sent_ap.connect(i2c_chk.m1_imp);
    i2c_p.ap.connect(i2c_chk.mon_imp);
    i2c_p.ap.connect(bus.analysis_export);
  endfunction

endclass
