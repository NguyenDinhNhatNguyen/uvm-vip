// One read of address 0, the result is not checked.
class apb_one_read_seq extends apb_base_seq;
  `uvm_object_utils(apb_one_read_seq)
  function new(string name = "apb_one_read_seq");
    super.new(name);
  endfunction
  task body();
    bit [31:0] d;
    bit        e;
    read(0, d, e);
  endtask
endclass
