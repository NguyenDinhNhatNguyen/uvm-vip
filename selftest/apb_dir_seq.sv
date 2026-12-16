// Directed APB steps: 4 words written and read back, then one write and one read above the memory (PSLVERR).
class apb_dir_seq extends apb_base_seq;
  `uvm_object_utils(apb_dir_seq)
  function new(string name = "apb_dir_seq");
    super.new(name);
  endfunction
  task body();
    bit [31:0] d;
    bit        e;
    for (int i = 0; i < 4; i++) write(i * 4, 32'hA5A50000 + i, e);
    for (int i = 0; i < 4; i++) begin
      read(i * 4, d, e);
      if (d != 32'hA5A50000 + i || e) `uvm_error(get_name(), $sformatf("directed read %0d: data 0x%08h slverr %0b", i, d, e))
    end
    write(MEM_BYTES, 32'h1, e);
    if (!e) `uvm_error(get_name(), "no PSLVERR on a write above the memory")
    read(MEM_BYTES + 4, d, e);
    if (!e) `uvm_error(get_name(), "no PSLVERR on a read above the memory")
  endtask
endclass
