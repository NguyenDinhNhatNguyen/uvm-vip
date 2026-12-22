// One transfer from START (or repeated START) to STOP (or the next repeated START).
// Write: data holds the bytes sent. Read: n_read bytes are read, data holds what came back.
// ten_bit: 10-bit address. The master sends 11110 A9 A8 W, A7..A0, and for a read a repeated START and 11110 A9 A8 R.
// addr_ack is 1 when a slave answered the address. A write stops at the first NACKed data byte.
class i2c_item extends uvm_sequence_item;
  `uvm_object_utils(i2c_item)
  rand bit          ten_bit;
  rand bit [9:0]    addr;
  rand bit          rw;        // 1 = read
  rand bit [7:0]    data[$];
  rand int unsigned n_read;
  rand bit          rs;        // end with a repeated START instead of a STOP
  bit               addr_ack;
  bit               data_nack; // write: a data byte was not acknowledged
  constraint c_len { data.size() <= 8; n_read <= 8; rw -> data.size() == 0; !rw -> n_read == 0; soft rs == 0; }
  constraint c_addr { soft ten_bit == 0; !ten_bit -> addr < 128; }
  function new(string name = "i2c_item");
    super.new(name);
  endfunction
  function string convert2string();
    string s = "";
    foreach (data[i]) s = {s, $sformatf(" %02h", data[i])};
    return $sformatf("%s%s addr=0x%02h %s %0d bytes:%s%s", rw ? "RD" : "WR", ten_bit ? "10" : "", addr, addr_ack ? "ACK" : "NACK", data.size(), s, rs ? " then Sr" : "");
  endfunction
  function void do_copy(uvm_object rhs);
    i2c_item r;
    super.do_copy(rhs);
    $cast(r, rhs);
    ten_bit = r.ten_bit; addr = r.addr; rw = r.rw; data = r.data; n_read = r.n_read; rs = r.rs; addr_ack = r.addr_ack; data_nack = r.data_nack;
  endfunction
  function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    i2c_item r;
    $cast(r, rhs);
    // a 10-bit address that nobody answers: the bus does not show the direction and maybe not the low byte
    if (ten_bit && !addr_ack)
      return r.ten_bit && !r.addr_ack && addr[9:8] == r.addr[9:8] && data == r.data;
    return ten_bit == r.ten_bit && addr == r.addr && rw == r.rw && addr_ack == r.addr_ack && data == r.data;
  endfunction
endclass

typedef uvm_sequencer #(i2c_item) i2c_sequencer;
