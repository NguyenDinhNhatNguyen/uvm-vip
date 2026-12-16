// One transfer from START (or repeated START) to STOP (or the next repeated START).
// Write: data holds the bytes sent. Read: n_read bytes are read, data holds what came back.
// addr_ack is 1 when a slave answered the address. A write stops at the first NACKed data byte.
class i2c_item extends uvm_sequence_item;
  `uvm_object_utils(i2c_item)
  rand bit [6:0]    addr;
  rand bit          rw;        // 1 = read
  rand bit [7:0]    data[$];
  rand int unsigned n_read;
  rand bit          rs;        // end with a repeated START instead of a STOP
  bit               addr_ack;
  bit               data_nack; // write: a data byte was not acknowledged
  constraint c_len { data.size() <= 8; n_read <= 8; rw -> data.size() == 0; !rw -> n_read == 0; soft rs == 0; }
  function new(string name = "i2c_item");
    super.new(name);
  endfunction
  function string convert2string();
    string s = "";
    foreach (data[i]) s = {s, $sformatf(" %02h", data[i])};
    return $sformatf("%s addr=0x%02h %s %0d bytes:%s%s", rw ? "RD" : "WR", addr, addr_ack ? "ACK" : "NACK", data.size(), s, rs ? " then Sr" : "");
  endfunction
  function void do_copy(uvm_object rhs);
    i2c_item r;
    super.do_copy(rhs);
    $cast(r, rhs);
    addr = r.addr; rw = r.rw; data = r.data; n_read = r.n_read; rs = r.rs; addr_ack = r.addr_ack; data_nack = r.data_nack;
  endfunction
  function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    i2c_item r;
    $cast(r, rhs);
    return addr == r.addr && rw == r.rw && addr_ack == r.addr_ack && data == r.data;
  endfunction
endclass

typedef uvm_sequencer #(i2c_item) i2c_sequencer;
