// I2C master agent and slave agent on one bus, plus a passive agent that only watches.
class vip_i2c_env extends uvm_env;
  `uvm_component_utils(vip_i2c_env)
  i2c_agent i2c_m, i2c_s, i2c_p;
  i2c_sb    i2c_chk;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    i2c_m   = i2c_agent::type_id::create("i2c_m", this);
    i2c_s   = i2c_agent::type_id::create("i2c_s", this);
    i2c_p   = i2c_agent::type_id::create("i2c_p", this);
    i2c_chk = i2c_sb::type_id::create("i2c_chk", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    i2c_m.m_driver.sent_ap.connect(i2c_chk.mst_imp);
    i2c_p.ap.connect(i2c_chk.mon_imp);
  endfunction
endclass
