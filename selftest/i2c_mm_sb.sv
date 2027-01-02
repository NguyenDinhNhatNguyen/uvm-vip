// i2c_sb for two masters. The items of both masters go into one list, in the order in which the transfers ended.
// Two masters that send the same transfer at the same time both win: the bus shows it once, n_same counts it.
`uvm_analysis_imp_decl(_i2c_m0)
`uvm_analysis_imp_decl(_i2c_m1)

class i2c_mm_sb extends i2c_sb;

  `uvm_component_utils(i2c_mm_sb)

  uvm_analysis_imp_i2c_m0 #(i2c_item, i2c_mm_sb) m0_imp;
  uvm_analysis_imp_i2c_m1 #(i2c_item, i2c_mm_sb) m1_imp;
  i2c_item     last;
  int unsigned last_id;
  int unsigned n_same;
  int unsigned n_sent[2];

  function new(string name, uvm_component parent);
    super.new(name, parent);
    m0_imp = new("m0_imp", this);
    m1_imp = new("m1_imp", this);
  endfunction

  function void write_i2c_m0(i2c_item t); add(0, t); endfunction
  function void write_i2c_m1(i2c_item t); add(1, t); endfunction

  function void add(int unsigned id, i2c_item t);
    i2c_item c;
    $cast(c, t.clone());
    n_sent[id]++;
    if (last != null && last_id != id && m_q.size() == 0 && p_q.size() == 0 && c.compare(last)) begin
      n_same++;
      last = null;
      return;
    end
    last    = c;
    last_id = id;
    write_i2c_mst(c);
  endfunction

endclass
