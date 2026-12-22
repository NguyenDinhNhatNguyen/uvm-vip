// One transfer with given fields. For a write, wdata holds the bytes, the first one is the slave's pointer.
class i2c_one_seq extends uvm_sequence #(i2c_item);
  `uvm_object_utils(i2c_one_seq)
  bit          ten;
  bit [9:0]    a;
  bit          r;
  bit [7:0]    wdata[$];
  int unsigned nrd;
  bit          end_rs;
  i2c_item     rsp;   // the item after the transfer (read data, acks)
  function new(string name = "i2c_one_seq");
    super.new(name);
  endfunction
  task body();
    rsp = i2c_item::type_id::create("t");
    start_item(rsp);
    rsp.ten_bit = ten;
    rsp.addr   = a;
    rsp.rw     = r;
    rsp.data   = wdata;
    rsp.n_read = nrd;
    rsp.rs     = end_rs;
    finish_item(rsp);
  endtask
endclass
