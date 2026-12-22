// Slave responder with 256 bytes of memory and an address pointer, like a small EEPROM:
// a write sets the pointer with its first data byte and stores the next bytes from there,
// a read returns bytes from the pointer. Both increment the pointer. Another address gets no ACK.
// A START or STOP at any point ends the current transfer (watch process).
// release_after_ack() is virtual so a test can inject a bug.
class i2c_slave_driver extends uvm_driver #(i2c_item);
  `uvm_component_utils(i2c_slave_driver)
  i2c_cfg        cfg;
  virtual i2c_if vif;
  bit [7:0]      mem [256];
  bit [7:0]      ptr;
  event          start_ev, stop_ev;
  bit            got_start;   // the last bus condition was a START
  bit            addressed;   // 10-bit: our full address was received and no STOP since then
  bit            p_scl, c_scl;   // SCL at the previous and the current clock, for edge detection
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(i2c_cfg)::get(this, "", "cfg", cfg) || cfg.vif == null)
      `uvm_fatal(get_name(), "No i2c_cfg with a vif in the config db (key \"cfg\")")
    vif = cfg.vif;
  endfunction
  task run_phase(uvm_phase phase);
    vif.s_scl <= 1;
    vif.s_sda <= 1;
    fork
      watch();
    join_none
    @(start_ev);
    forever begin
      fork : xfer_blk
        transfer();
        @(start_ev or stop_ev);
      join_any
      disable xfer_blk;
      vif.s_scl <= 1;
      vif.s_sda <= 1;
      // a repeated START ends one transfer and begins the next one at once
      if (!got_start) @(start_ev);
    end
  endtask
  // START: SDA falls while SCL stays high. STOP: SDA rises while SCL stays high.
  task watch();
    bit pscl = 1, psda = 1;
    forever begin
      @(posedge vif.clk);
      if (pscl === 1'b1 && vif.SCL === 1'b1 && psda !== vif.SDA)
        if (vif.SDA === 1'b0) begin
          got_start = 1;
          -> start_ev;
        end
        else begin
          got_start = 0;
          addressed = 0;
          -> stop_ev;
        end
      pscl = vif.SCL;
      psda = vif.SDA;
    end
  endtask
  // edges are found from two samples, so an edge right after a stretch is not missed
  task tick();
    @(posedge vif.clk);
    p_scl = c_scl;
    c_scl = vif.SCL;
  endtask
  task scl_rise();
    do tick(); while (!(p_scl === 1'b0 && c_scl === 1'b1));
  endtask
  task scl_fall();
    do tick(); while (!(p_scl === 1'b1 && c_scl === 1'b0));
  endtask
  // hold SCL low after an ACK; the caller puts the next data bit on SDA first
  task stretch();
    if (cfg.stretch == 0) return;
    vif.s_scl <= 0;
    repeat (cfg.stretch) tick();
    vif.s_scl <= 1;
  endtask
  // called at the SCL fall that ends the ACK clock
  virtual task release_after_ack();
    vif.s_sda <= 1;
  endtask
  task recv_byte(output bit [7:0] d);
    for (int i = 7; i >= 0; i--) begin
      scl_rise();
      d[i] = vif.SDA;
    end
  endtask
  // after the 8th bit: ACK low for the 9th clock, release at its end
  task ack();
    scl_fall();
    vif.s_sda <= 0;
    scl_fall();
    release_after_ack();
  endtask
  task transfer();
    bit [7:0] a, d;
    bit       first = 1;
    bit       m_ack;
    p_scl = vif.SCL;
    c_scl = vif.SCL;
    recv_byte(a);
    if (cfg.ten_bit ? (a[7:1] != {5'b11110, cfg.slave_addr[9:8]} || (a[0] && !addressed)) : (a[7:1] != cfg.slave_addr[6:0])) begin
      addressed = 0;
      wait (0);   // not for us: stay off the bus until START or STOP
    end
    ack();
    if (cfg.ten_bit && !a[0]) begin
      stretch();
      recv_byte(d);
      addressed = (d == cfg.slave_addr[7:0]);
      if (!addressed) wait (0);
      ack();
    end
    if (!a[0]) begin
      stretch();
      forever begin
        recv_byte(d);
        if (first) ptr = d;
        else mem[ptr++] = d;
        first = 0;
        ack();
        stretch();
      end
    end
    else begin
      d = mem[ptr++];
      vif.s_sda <= d[7];
      stretch();
      forever begin
        for (int i = 7; i >= 0; i--) begin
          vif.s_sda <= d[i];
          scl_fall();
        end
        vif.s_sda <= 1;
        scl_rise();
        m_ack = !vif.SDA;
        scl_fall();
        if (!m_ack) wait (0);   // master NACK: last byte, wait for STOP or repeated START
        d = mem[ptr++];
        vif.s_sda <= d[7];
        stretch();
      end
    end
  endtask
endclass
