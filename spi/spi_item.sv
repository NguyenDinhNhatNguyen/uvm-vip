// One transfer with one select low: `bits` bits each way. Master driver: sends mosi, fills miso.
// Slave driver: sends miso, fills mosi and slave. Monitor: fills all. Only bits [bits-1:0] are used.
class spi_item extends uvm_sequence_item;
  `uvm_object_utils(spi_item)
  rand bit [31:0]   mosi;
  rand bit [31:0]   miso;
  rand int unsigned bits;
  rand int unsigned slave;  // the select that is low, 0 to 7
  bit  [1:0]        mode;   // {cpol, cpha} seen by the monitor
  constraint c_bits { bits inside {[1:32]}; soft bits == 8; }
  constraint c_slave { slave inside {[0:7]}; soft slave == 0; }
  function new(string name = "spi_item");
    super.new(name);
  endfunction
  function bit [31:0] mask();
    return (bits >= 32) ? 32'hFFFF_FFFF : ((32'h1 << bits) - 1);
  endfunction
  function string convert2string();
    return $sformatf("slave %0d %0d bits mosi=0x%08h miso=0x%08h", slave, bits, mosi & mask(), miso & mask());
  endfunction
  function void do_copy(uvm_object rhs);
    spi_item r;
    super.do_copy(rhs);
    $cast(r, rhs);
    mosi = r.mosi; miso = r.miso; bits = r.bits; slave = r.slave; mode = r.mode;
  endfunction
  function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    spi_item r;
    $cast(r, rhs);
    return slave == r.slave && bits == r.bits && (mosi & mask()) == (r.mosi & r.mask()) && (miso & mask()) == (r.miso & r.mask());
  endfunction
endclass

typedef uvm_sequencer #(spi_item) spi_sequencer;
