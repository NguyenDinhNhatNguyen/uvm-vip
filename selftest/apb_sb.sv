// Checks the active stream against a memory model (byte writes by PSTRB, PSLVERR at or above err_base), and the passive stream against the active one.
`uvm_analysis_imp_decl(_act)
`uvm_analysis_imp_decl(_pas)
class apb_sb extends uvm_scoreboard;
  `uvm_component_utils(apb_sb)
  uvm_analysis_imp_act #(apb_item, apb_sb) act_imp;
  uvm_analysis_imp_pas #(apb_item, apb_sb) pas_imp;
  apb_item     act_q[$], pas_q[$];
  bit [31:0]   model [bit [31:0]];
  int unsigned n_chk, n_err, n_pair;
  bit [31:0]   err_base = MEM_BYTES;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    act_imp = new("act_imp", this);
    pas_imp = new("pas_imp", this);
  endfunction
  function void write_act(apb_item t);
    bit        exp_err = (t.addr >= err_base);
    bit [31:0] exp_d   = model.exists(t.addr) ? model[t.addr] : 32'h0;
    n_chk++;
    if (t.slverr != exp_err) begin
      n_err++;
      `uvm_error("APB_SB", $sformatf("MISMATCHED slverr: EXPECTED %0b ACTUAL %s", exp_err, t.convert2string()))
    end
    else if (t.write) begin
      if (!exp_err)
        for (int b = 0; b < 4; b++) if (t.strb[b]) exp_d[8*b +: 8] = t.data[8*b +: 8];
      if (!exp_err) model[t.addr] = exp_d;
    end
    else if (!exp_err && t.data != exp_d) begin
      n_err++;
      `uvm_error("APB_SB", $sformatf("MISMATCHED read: EXPECTED 0x%08h ACTUAL %s", exp_d, t.convert2string()))
    end
    act_q.push_back(t);
    pair();
  endfunction
  function void write_pas(apb_item t);
    pas_q.push_back(t);
    pair();
  endfunction
  function void pair();
    apb_item a, p;
    while (act_q.size() && pas_q.size()) begin
      a = act_q.pop_front();
      p = pas_q.pop_front();
      n_pair++;
      if (!a.compare(p)) begin
        n_err++;
        `uvm_error("APB_SB", $sformatf("MISMATCHED passive monitor: ACTIVE %s PASSIVE %s", a.convert2string(), p.convert2string()))
      end
    end
  endfunction
  function void check_phase(uvm_phase phase);
    if (act_q.size() || pas_q.size())
      `uvm_error("APB_SB", $sformatf("unpaired items at end: active %0d passive %0d", act_q.size(), pas_q.size()))
  endfunction
  function void report_phase(uvm_phase phase);
    `uvm_info("APB_SB", $sformatf("summary: %0d transfers checked against the model, %0d active/passive pairs, %0d errors", n_chk, n_pair, n_err), UVM_NONE)
  endfunction
endclass
