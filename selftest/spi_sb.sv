// Three views of each transfer must agree: the master driver (mosi sent, miso received), the slave driver
// (miso sent, mosi received) and the passive monitor on the bus. One scoreboard per slave: master items for
// another slave are not looked at.
`uvm_analysis_imp_decl(_mst)
`uvm_analysis_imp_decl(_slv)
`uvm_analysis_imp_decl(_mon)
class spi_sb extends uvm_scoreboard;
  `uvm_component_utils(spi_sb)
  uvm_analysis_imp_mst #(spi_item, spi_sb) mst_imp;
  uvm_analysis_imp_slv #(spi_item, spi_sb) slv_imp;
  uvm_analysis_imp_mon #(spi_item, spi_sb) mon_imp;
  spi_item     m_q[$], s_q[$], p_q[$];
  int unsigned n_chk, n_err;
  int unsigned slave_id = 0;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    mst_imp = new("mst_imp", this);
    slv_imp = new("slv_imp", this);
    mon_imp = new("mon_imp", this);
  endfunction
  function void write_mst(spi_item t); if (t.slave != slave_id) return; m_q.push_back(t); check(); endfunction
  function void write_slv(spi_item t); s_q.push_back(t); check(); endfunction
  function void write_mon(spi_item t); p_q.push_back(t); check(); endfunction
  function void check();
    spi_item m, s, p;
    while (m_q.size() && s_q.size() && p_q.size()) begin
      m = m_q.pop_front();
      s = s_q.pop_front();
      p = p_q.pop_front();
      n_chk++;
      if (!m.compare(p) || !s.compare(p)) begin
        n_err++;
        `uvm_error("SPI_SB", $sformatf("MISMATCHED transfer %0d mode %0d: MASTER %s SLAVE %s MONITOR %s",
                   n_chk, p.mode, m.convert2string(), s.convert2string(), p.convert2string()))
      end
    end
  endfunction
  function void check_phase(uvm_phase phase);
    if (m_q.size() || s_q.size() || p_q.size())
      `uvm_error("SPI_SB", $sformatf("unmatched items at end: master %0d slave %0d monitor %0d", m_q.size(), s_q.size(), p_q.size()))
  endfunction
  function void report_phase(uvm_phase phase);
    `uvm_info("SPI_SB", $sformatf("summary: %0d transfers compared, %0d errors", n_chk, n_err), UVM_NONE)
  endfunction
endclass
