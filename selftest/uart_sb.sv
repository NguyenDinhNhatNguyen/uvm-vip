// Compares what the driver sent with what a monitor received, in order.
`uvm_analysis_imp_decl(_exp)
`uvm_analysis_imp_decl(_got)
class uart_sb extends uvm_scoreboard;
  `uvm_component_utils(uart_sb)
  uvm_analysis_imp_exp #(uart_item, uart_sb) exp_imp;
  uvm_analysis_imp_got #(uart_item, uart_sb) got_imp;
  uart_item    exp_q[$], got_q[$];
  int unsigned n_chk, n_err, n_break;   // n_break: breaks received
  function new(string name, uvm_component parent);
    super.new(name, parent);
    exp_imp = new("exp_imp", this);
    got_imp = new("got_imp", this);
  endfunction
  function void write_exp(uart_item t); exp_q.push_back(t); pair(); endfunction
  function void write_got(uart_item t); got_q.push_back(t); pair(); endfunction
  function void pair();
    uart_item e, g;
    while (exp_q.size() && got_q.size()) begin
      e = exp_q.pop_front();
      g = got_q.pop_front();
      n_chk++;
      if (g.is_break) n_break++;
      if (e.is_break != g.is_break || e.data != g.data || e.parity_err != g.parity_err || e.frame_err != g.frame_err) begin
        n_err++;
        `uvm_error(get_name(), $sformatf("MISMATCHED: EXPECTED %s ACTUAL %s", e.convert2string(), g.convert2string()))
      end
      else `uvm_info(get_name(), $sformatf("MATCHED %s", g.convert2string()), UVM_HIGH)
    end
  endfunction
  function void check_phase(uvm_phase phase);
    if (exp_q.size() || got_q.size())
      `uvm_error(get_name(), $sformatf("unpaired frames at end: sent %0d received %0d", exp_q.size(), got_q.size()))
  endfunction
  function void report_phase(uvm_phase phase);
    `uvm_info(get_name(), $sformatf("summary: %0d frames compared, %0d errors", n_chk, n_err), UVM_NONE)
  endfunction
endclass
