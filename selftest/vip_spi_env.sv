// SPI master agent and slave agent on one bus, plus a passive agent that only watches.
class vip_spi_env extends uvm_env;
  `uvm_component_utils(vip_spi_env)
  spi_agent spi_m, spi_s, spi_p;
  spi_sb    spi_chk;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    spi_m   = spi_agent::type_id::create("spi_m", this);
    spi_s   = spi_agent::type_id::create("spi_s", this);
    spi_p   = spi_agent::type_id::create("spi_p", this);
    spi_chk = spi_sb::type_id::create("spi_chk", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    spi_m.m_driver.sent_ap.connect(spi_chk.mst_imp);
    spi_s.s_driver.sent_ap.connect(spi_chk.slv_imp);
    spi_p.ap.connect(spi_chk.mon_imp);
  endfunction
endclass
