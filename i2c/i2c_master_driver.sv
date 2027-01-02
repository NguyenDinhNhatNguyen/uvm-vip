// SDA changes one clock after SCL falls (hold), SCL is released after a half period (setup),
// the high period starts when SCL is really high, so a slave can stretch the clock.
// cfg.multi_master = 1: START only on a free bus, the SCL high period ends when any master pulls SCL low, and a master
// that sends 1 but reads 0 has lost the arbitration: it leaves the bus and sends the whole item again (UM10204 3.1.7, 3.1.8).
class i2c_master_driver extends uvm_driver #(i2c_item);
  `uvm_component_utils(i2c_master_driver)
  i2c_cfg        cfg;
  virtual i2c_if vif;
  int unsigned   n_al;      // arbitrations lost
  bit            lost;      // the current attempt lost the arbitration
  bit            own;       // multi_master: START sent and no STOP since then
  bit            busy;      // multi_master: another START was seen and no STOP since then
  int unsigned   n_free;    // multi_master: clocks since the bus is free
  uvm_analysis_port #(i2c_item) sent_ap;   // item with addr_ack and read data filled
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    sent_ap = new("sent_ap", this);
    if (!uvm_config_db #(i2c_cfg)::get(this, "", "cfg", cfg) || cfg.vif == null)
      `uvm_fatal(get_name(), "No i2c_cfg with a vif in the config db (key \"cfg\")")
    vif = cfg.vif;
  endfunction
  task run_phase(uvm_phase phase);
    i2c_item req;
    set_scl(1);
    set_sda(1);
    if (cfg.multi_master) fork watch(); join_none
    forever begin
      seq_item_port.get_next_item(req);
      drive(req);
      sent_ap.write(req);
      seq_item_port.item_done();
    end
  endtask
  task set_scl(bit b);
    if (cfg.master_id == 0) vif.m_scl <= b;
    else vif.mx_scl[cfg.master_id] <= b;
  endtask

  task set_sda(bit b);
    if (cfg.master_id == 0) vif.m_sda <= b;
    else vif.mx_sda[cfg.master_id] <= b;
  endtask

  task half();
    repeat (cfg.half_period) @(posedge vif.clk);
  endtask
  task scl_high();
    set_scl(1);
    @(posedge vif.clk iff vif.SCL === 1'b1);
  endtask

  // high period, called when SCL is high. r is SDA at the last clock with SCL high
  task high(output bit r);
    r = vif.SDA;
    repeat (cfg.half_period) begin
      @(posedge vif.clk);
      if (cfg.multi_master && vif.SCL !== 1'b1) return;   // another master ended the high period
      r = vif.SDA;
    end
  endtask

  // nonblocking: all masters see a free bus at the same clock
  task watch();
    bit pscl = 1, psda = 1, b;
    forever begin
      @(posedge vif.clk);
      if (vif.SCL !== 1'b1) b = 1;
      else if (pscl && psda !== vif.SDA) b = psda;   // SDA fell: START, SDA rose: STOP
      busy   <= b;
      n_free <= b ? 0 : n_free + 1;
      pscl = vif.SCL;
      psda = vif.SDA;
    end
  endtask

  // virtual so a test can inject a bug
  virtual task wait_free();
    @(posedge vif.clk iff (!busy && n_free >= cfg.bus_free && vif.SCL === 1'b1 && vif.SDA === 1'b1));
  endtask

  virtual function bit is_lost(bit sent, bit seen);
    return cfg.multi_master && sent && !seen;
  endfunction
  // START from an idle bus, or repeated START when SCL is low after a transfer
  task send_start();
    bit r;
    if (cfg.multi_master && !own) wait_free();
    else begin
      @(posedge vif.clk);
      if (vif.SCL !== 1'b1) begin
        set_sda(1);
        half();
        scl_high();
        high(r);
      end
    end
    own = 1;
    set_sda(0);
    high(r);
    set_scl(0);
  endtask
  task send_stop();
    @(posedge vif.clk);
    set_sda(0);
    half();
    scl_high();
    half();
    set_sda(1);
    if (cfg.multi_master) @(posedge vif.clk iff vif.SDA === 1'b1);   // a slower master with the same transfer
    half();
    own = 0;
  endtask
  // one SCL period: put b on SDA while SCL is low, return SDA sampled at the end of the high period
  // mine: this master sends the bit, so a 0 in place of its 1 means that another master won
  task bit_cycle(bit b, bit mine, output bit r);
    @(posedge vif.clk);
    set_sda(b);
    half();
    scl_high();
    high(r);
    if (mine && is_lost(b, r)) lost = 1;   // both lines are released already
    else set_scl(0);
  endtask
  task send_byte(bit [7:0] d, output bit ack);
    bit r, a;
    for (int i = 7; i >= 0; i--) begin
      bit_cycle(d[i], 1, r);
      if (lost) return;
    end
    bit_cycle(1, 0, a);
    ack = !a;
  endtask
  task recv_byte(bit last, output bit [7:0] d);
    bit r;
    for (int i = 7; i >= 0; i--) begin
      bit_cycle(1, 0, r);
      d[i] = r;
    end
    bit_cycle(last, 1, r);   // ACK every byte but the last one
  endtask
  task drive(i2c_item t);
    bit [7:0] wr[$] = t.data;
    forever begin
      lost = 0;
      attempt(t);
      if (!lost) return;
      n_al++;
      own    = 0;
      t.data = wr;
    end
  endtask

  task attempt(i2c_item t);
    bit        ack;
    bit [7:0]  d;
    bit [7:0]  wr[$] = t.data;
    send_start();
    if (t.ten_bit) begin
      send_byte({5'b11110, t.addr[9:8], 1'b0}, ack);
      if (!lost && ack) send_byte(t.addr[7:0], ack);
      if (!lost && ack && t.rw) begin
        send_start();
        send_byte({5'b11110, t.addr[9:8], 1'b1}, ack);
      end
    end
    else send_byte({t.addr[6:0], t.rw}, ack);
    if (lost) return;
    t.addr_ack  = ack;
    t.data_nack = 0;
    t.data.delete();
    if (ack) begin
      if (!t.rw)
        foreach (wr[i]) begin
          send_byte(wr[i], ack);
          if (lost) return;
          t.data.push_back(wr[i]);
          if (!ack) begin
            t.data_nack = 1;
            break;
          end
        end
      else
        for (int i = 0; i < t.n_read; i++) begin
          recv_byte(i == t.n_read - 1, d);
          if (lost) return;
          t.data.push_back(d);
        end
    end
    if (!t.rs || !ack || t.data_nack) send_stop();
  endtask
endclass
