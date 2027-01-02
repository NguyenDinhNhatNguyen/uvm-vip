class spi_cov extends uvm_subscriber #(spi_item);
  `uvm_component_utils(spi_cov)
  spi_item t;
  covergroup cg;
    cp_mode: coverpoint t.mode;
    cp_bits: coverpoint t.bits { bins one = {1}; bins b8 = {8}; bins b16 = {16}; bins b32 = {32}; bins other = default; }
    cp_mosi: coverpoint ((t.mosi & t.mask()) == 0 ? 0 : (t.mosi & t.mask()) == t.mask() ? 2 : 1) { bins zero = {0}; bins mid = {1}; bins ones = {2}; }
    cp_slave: coverpoint t.slave { bins first = {0}; bins others = {[1:7]}; }
    cx_mode_bits: cross cp_mode, cp_bits;   // the default bin of cp_bits is not crossed
  endgroup
  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg = new();
  endfunction
  function void write(spi_item t);
    this.t = t;
    cg.sample();
  endfunction
endclass
