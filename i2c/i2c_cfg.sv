class i2c_cfg extends uvm_object;
  `uvm_object_utils(i2c_cfg)
  virtual i2c_if          vif;
  uvm_active_passive_enum is_active   = UVM_ACTIVE;
  bit                     has_cov     = 1;
  bit                     is_master   = 1;      // active agent: 1 master driver, 0 slave responder
  int unsigned            half_period = 5;      // clk cycles per SCL half period, at least 2
  bit                     ten_bit     = 0;      // slave responder: answers a 10-bit address
  int unsigned            master_id    = 0;     // active master: 0 to 3, one number per master on the bus
  bit                     multi_master = 0;     // active master: clock synchronization, arbitration and bus busy check
  int unsigned            bus_free     = 10;    // multi_master: clocks the bus must be idle before a START. Above half_period, or a
                                                // waiting master always starts before the one that sent the STOP
  bit [9:0]               slave_addr  = 10'h050; // slave responder: its address, bits 6:0 when ten_bit = 0
  int unsigned            stretch     = 0;      // slave responder: clocks it holds SCL low after each ACK
  function new(string name = "i2c_cfg");
    super.new(name);
  endfunction
  function string convert2string();
    return $sformatf("SCL half period %0d clocks, slave address 0x%02h, stretch %0d clocks", half_period, slave_addr, stretch);
  endfunction
endclass
