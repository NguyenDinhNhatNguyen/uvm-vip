// The master driver's view and the monitor's view of each transfer must agree, and both must match a model of
// the slave memory: a write sets the pointer with its first byte and stores the rest, a read returns bytes from
// the pointer, both increment it, another address is not acknowledged.
`uvm_analysis_imp_decl(_i2c_mst)
`uvm_analysis_imp_decl(_i2c_mon)
class i2c_sb extends uvm_scoreboard;
  `uvm_component_utils(i2c_sb)
  uvm_analysis_imp_i2c_mst #(i2c_item, i2c_sb) mst_imp;
  uvm_analysis_imp_i2c_mon #(i2c_item, i2c_sb) mon_imp;
  i2c_item     m_q[$], p_q[$];
  bit          ten_bit;
  bit [9:0]    slave_addr = 10'h050;
  bit [7:0]    mem [256];
  bit [7:0]    ptr;
  int unsigned n_chk, n_err;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    mst_imp = new("mst_imp", this);
    mon_imp = new("mon_imp", this);
  endfunction
  function void write_i2c_mst(i2c_item t); m_q.push_back(t); check(); endfunction
  function void write_i2c_mon(i2c_item t); p_q.push_back(t); check(); endfunction
  function void error(string msg);
    n_err++;
    `uvm_error("I2C_SB", msg)
  endfunction
  function void check();
    i2c_item m, p;
    bit [7:0] e;
    while (m_q.size() && p_q.size()) begin
      m = m_q.pop_front();
      p = p_q.pop_front();
      n_chk++;
      if (!m.compare(p))
        error($sformatf("MISMATCHED transfer %0d: MASTER %s MONITOR %s", n_chk, m.convert2string(), p.convert2string()));
      if (p.addr_ack != (p.ten_bit == ten_bit && p.addr == slave_addr))
        error($sformatf("transfer %0d: address ACK EXPECTED %0b ACTUAL %s", n_chk, p.ten_bit == ten_bit && p.addr == slave_addr, p.convert2string()));
      if (m.data_nack)
        error($sformatf("transfer %0d: the slave did not acknowledge a data byte: %s", n_chk, m.convert2string()));
      if (!p.addr_ack) continue;
      if (!p.rw)
        foreach (p.data[i]) if (i == 0) ptr = p.data[0]; else mem[ptr++] = p.data[i];
      else
        foreach (p.data[i]) begin
          e = mem[ptr++];
          if (p.data[i] != e)
            error($sformatf("transfer %0d read byte %0d: EXPECTED 0x%02h ACTUAL 0x%02h", n_chk, i, e, p.data[i]));
        end
    end
  endfunction
  function void check_phase(uvm_phase phase);
    if (m_q.size() || p_q.size())
      `uvm_error("I2C_SB", $sformatf("unmatched items at end: master %0d monitor %0d", m_q.size(), p_q.size()))
  endfunction
  function void report_phase(uvm_phase phase);
    `uvm_info("I2C_SB", $sformatf("summary: %0d transfers compared, %0d errors", n_chk, n_err), UVM_NONE)
  endfunction
endclass
