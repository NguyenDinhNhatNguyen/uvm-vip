// One transfer with given data. The master sequence sets mosi, the slave sequence sets miso.
class spi_one_seq extends uvm_sequence #(spi_item);
  `uvm_object_utils(spi_one_seq)
  bit [31:0]   d_mosi, d_miso;
  int unsigned n_bits = 8;
  int unsigned slave_no = 0;   // the slave driver does not use it, it answers on its own select
  function new(string name = "spi_one_seq");
    super.new(name);
  endfunction
  task body();
    spi_item t = spi_item::type_id::create("t");
    start_item(t);
    if (!t.randomize() with { bits == n_bits; slave == slave_no; mosi == d_mosi; miso == d_miso; })
      `uvm_fatal(get_name(), "randomize failed")
    finish_item(t);
  endtask
endclass
