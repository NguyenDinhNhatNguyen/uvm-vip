// One APB transfer. For a read, data is filled with PRDATA by the driver (active) or the monitor.
class apb_item extends uvm_sequence_item;
  `uvm_object_utils(apb_item)
  rand bit [31:0]   addr;
  rand bit          write;
  rand bit [31:0]   data;
  rand int unsigned idle;     // idle clocks the driver adds after the transfer
  bit               slverr;
  int unsigned      waits;    // wait states seen (PREADY low in ACCESS)
  constraint c_align { soft addr[1:0] == 0; }
  constraint c_idle  { soft idle inside {[0:3]}; }
  function new(string name = "apb_item");
    super.new(name);
  endfunction
  function string convert2string();
    return $sformatf("%s addr=0x%08h data=0x%08h slverr=%0b waits=%0d", write ? "WR" : "RD", addr, data, slverr, waits);
  endfunction
  function void do_copy(uvm_object rhs);
    apb_item r;
    super.do_copy(rhs);
    $cast(r, rhs);
    addr = r.addr; write = r.write; data = r.data; idle = r.idle; slverr = r.slverr; waits = r.waits;
  endfunction
  function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    apb_item r;
    $cast(r, rhs);
    return addr == r.addr && write == r.write && data == r.data && slverr == r.slverr;
  endfunction
endclass

typedef uvm_sequencer #(apb_item) apb_sequencer;
