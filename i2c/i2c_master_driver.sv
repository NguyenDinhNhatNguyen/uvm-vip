// Single master. SDA changes one clock after SCL falls (hold), SCL is released after a half period (setup),
// the high period starts when SCL is really high, so a slave can stretch the clock.
class i2c_master_driver extends uvm_driver #(i2c_item);
  `uvm_component_utils(i2c_master_driver)
  i2c_cfg        cfg;
  virtual i2c_if vif;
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
    vif.m_scl <= 1;
    vif.m_sda <= 1;
    forever begin
      seq_item_port.get_next_item(req);
      drive(req);
      sent_ap.write(req);
      seq_item_port.item_done();
    end
  endtask
  task half();
    repeat (cfg.half_period) @(posedge vif.clk);
  endtask
  task scl_high();
    vif.m_scl <= 1;
    @(posedge vif.clk iff vif.SCL === 1'b1);
  endtask
  // START from an idle bus, or repeated START when SCL is low after a transfer
  task send_start();
    @(posedge vif.clk);
    if (vif.SCL !== 1'b1) begin
      vif.m_sda <= 1;
      half();
      scl_high();
      half();
    end
    vif.m_sda <= 0;
    half();
    vif.m_scl <= 0;
  endtask
  task send_stop();
    @(posedge vif.clk);
    vif.m_sda <= 0;
    half();
    scl_high();
    half();
    vif.m_sda <= 1;
    half();
  endtask
  // one SCL period: put b on SDA while SCL is low, return SDA sampled at the end of the high period
  task bit_cycle(bit b, output bit r);
    @(posedge vif.clk);
    vif.m_sda <= b;
    half();
    scl_high();
    half();
    r = vif.SDA;
    vif.m_scl <= 0;
  endtask
  task send_byte(bit [7:0] d, output bit ack);
    bit r, a;
    for (int i = 7; i >= 0; i--) bit_cycle(d[i], r);
    bit_cycle(1, a);
    ack = !a;
  endtask
  task recv_byte(bit last, output bit [7:0] d);
    bit r;
    for (int i = 7; i >= 0; i--) begin
      bit_cycle(1, r);
      d[i] = r;
    end
    bit_cycle(last, r);   // ACK every byte but the last one
  endtask
  task drive(i2c_item t);
    bit        ack;
    bit [7:0]  d;
    bit [7:0]  wr[$] = t.data;
    send_start();
    if (t.ten_bit) begin
      send_byte({5'b11110, t.addr[9:8], 1'b0}, ack);
      if (ack) send_byte(t.addr[7:0], ack);
      if (ack && t.rw) begin
        send_start();
        send_byte({5'b11110, t.addr[9:8], 1'b1}, ack);
      end
    end
    else send_byte({t.addr[6:0], t.rw}, ack);
    t.addr_ack  = ack;
    t.data_nack = 0;
    t.data.delete();
    if (ack) begin
      if (!t.rw)
        foreach (wr[i]) begin
          send_byte(wr[i], ack);
          t.data.push_back(wr[i]);
          if (!ack) begin
            t.data_nack = 1;
            break;
          end
        end
      else
        for (int i = 0; i < t.n_read; i++) begin
          recv_byte(i == t.n_read - 1, d);
          t.data.push_back(d);
        end
    end
    if (!t.rs || !ack || t.data_nack) send_stop();
  endtask
endclass
