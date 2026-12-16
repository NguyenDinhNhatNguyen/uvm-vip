// One transfer with CS_n low: `bits` bits each way. Master driver: sends mosi, fills miso.
// Slave driver: sends miso, fills mosi. Monitor: fills both. Only bits [bits-1:0] are used.
class spi_item extends uvm_sequence_item;
  `uvm_object_utils(spi_item)
  rand bit [31:0]   mosi;
  rand bit [31:0]   miso;
  rand int unsigned bits;
  bit  [1:0]        mode;   // {cpol, cpha} seen by the monitor
  constraint c_bits { bits inside {[1:32]}; soft bits == 8; }
  function new(string name = "spi_item");
    super.new(name);
  endfunction
  function bit [31:0] mask();
    return (bits >= 32) ? 32'hFFFF_FFFF : ((32'h1 << bits) - 1);
  endfunction
  function string convert2string();
    return $sformatf("%0d bits mosi=0x%08h miso=0x%08h", bits, mosi & mask(), miso & mask());
  endfunction
  function void do_copy(uvm_object rhs);
    spi_item r;
    super.do_copy(rhs);
    $cast(r, rhs);
    mosi = r.mosi; miso = r.miso; bits = r.bits; mode = r.mode;
  endfunction
  function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    spi_item r;
    $cast(r, rhs);
    return bits == r.bits && (mosi & mask()) == (r.mosi & r.mask()) && (miso & mask()) == (r.miso & r.mask());
  endfunction
endclass

typedef uvm_sequencer #(spi_item) spi_sequencer;
