// One SPI master and three slaves on one bus. Each slave has its own passive agent and scoreboard.
// m_mon keeps what the monitor of the master saw, on all selects.
class vip_spi_multi_env extends uvm_env;
  `uvm_component_utils(vip_spi_multi_env)
  spi_agent spi_m, spi_s[3], spi_p[3];
  spi_sb    spi_chk[3];
  uvm_tlm_analysis_fifo #(spi_item) m_mon;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    spi_m = spi_agent::type_id::create("spi_m", this);
    m_mon = new("m_mon", this);
    foreach (spi_s[i]) begin
      spi_s[i]   = spi_agent::type_id::create($sformatf("spi_s%0d", i), this);
      spi_p[i]   = spi_agent::type_id::create($sformatf("spi_p%0d", i), this);
      spi_chk[i] = spi_sb::type_id::create($sformatf("spi_chk%0d", i), this);
    end
  endfunction
  function void connect_phase(uvm_phase phase);
    spi_m.ap.connect(m_mon.analysis_export);
    foreach (spi_s[i]) begin
      spi_m.m_driver.sent_ap.connect(spi_chk[i].mst_imp);
      spi_s[i].s_driver.sent_ap.connect(spi_chk[i].slv_imp);
      spi_p[i].ap.connect(spi_chk[i].mon_imp);
    end
  endfunction
endclass
