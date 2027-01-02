class spi_cfg extends uvm_object;
  `uvm_object_utils(spi_cfg)
  virtual spi_if          vif;
  uvm_active_passive_enum is_active   = UVM_ACTIVE;
  bit                     has_cov     = 1;
  bit                     is_master   = 1;   // active agent: 1 drives SCLK, the selects, MOSI; 0 answers on MISO
  int unsigned            slave_id    = 0;   // 0 to 7: the select a slave agent answers to, or a passive agent watches
  bit                     cpol        = 0;
  bit                     cpha        = 0;
  bit                     lsb_first   = 0;
  int unsigned            half_period = 4;   // clk cycles per SCLK half period, at least 2 for the slave model
  function new(string name = "spi_cfg");
    super.new(name);
  endfunction
  function string convert2string();
    return $sformatf("mode %0d (CPOL %0b CPHA %0b), %s first, SCLK half period %0d clocks",
                     {cpol, cpha}, cpol, cpha, lsb_first ? "LSB" : "MSB", half_period);
  endfunction
endclass
