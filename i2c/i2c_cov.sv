class i2c_cov extends uvm_subscriber #(i2c_item);
  `uvm_component_utils(i2c_cov)
  i2c_item t;
  covergroup cg;
    cp_rw:    coverpoint t.rw       { bins wr = {0}; bins rd = {1}; }
    cp_ack:   coverpoint t.addr_ack { bins nack = {0}; bins ack = {1}; }
    cp_len:   coverpoint t.data.size() { bins zero = {0}; bins one = {1}; bins few = {[2:4]}; bins many = {[5:8]}; }
    cp_rs:    coverpoint t.rs       { bins end_stop = {0}; bins end_rs = {1}; }
    cp_ten:   coverpoint t.ten_bit  { bins seven = {0}; bins ten = {1}; }
    cx_ten_rw: cross cp_ten, cp_rw;
    cx_rw_ack: cross cp_rw, cp_ack;
    cx_rw_len: cross cp_rw, cp_len;
  endgroup
  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg = new();
  endfunction
  function void write(i2c_item t);
    this.t = t;
    cg.sample();
  endfunction
endclass
