// Decodes the bus: START, 9 bits per byte (8 data + ACK), STOP or repeated START ends the item.
// Bits are sampled when SCL is seen high. A START or STOP inside a byte is reported as an error.
class i2c_monitor extends uvm_monitor;
  `uvm_component_utils(i2c_monitor)
  i2c_cfg        cfg;
  virtual i2c_if vif;
  uvm_analysis_port #(i2c_item) ap;
  int unsigned   n_start, n_stop, n_rs;
  i2c_item       hold;       // 10-bit address phase without data: part of a read when the next transfer is one
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if (!uvm_config_db #(i2c_cfg)::get(this, "", "cfg", cfg) || cfg.vif == null)
      `uvm_fatal(get_name(), "No i2c_cfg with a vif in the config db (key \"cfg\")")
    vif = cfg.vif;
  endfunction
  task run_phase(uvm_phase phase);
    bit          pscl = 1, psda = 1;
    bit          busy = 0;
    bit          bits[$];
    i2c_item     t;
    forever begin
      @(posedge vif.clk);
      if (pscl === 1'b1 && vif.SCL === 1'b1 && psda !== vif.SDA) begin
        // a START or STOP ends a transfer; a legal one comes one SCL pulse after an ACK clock
        if (busy) begin
          if (bits.size() % 9 != 1)
            `uvm_error(get_name(), $sformatf("%s after %0d bits, inside a byte", vif.SDA ? "STOP" : "START", bits.size() - 1))
          void'(bits.pop_back());
          finish(bits, vif.SDA === 1'b0);
        end
        if (vif.SDA === 1'b0) begin
          if (busy) n_rs++; else n_start++;
          busy = 1;
        end
        else begin
          n_stop++;
          busy = 0;
        end
        bits.delete();
      end
      else if (busy && pscl === 1'b0 && vif.SCL === 1'b1) bits.push_back(vif.SDA);
      pscl = vif.SCL;
      psda = vif.SDA;
    end
  endtask
  // bits: 9 per byte. Byte 0 is the address, byte 1 the low part of a 10-bit one in a write. The data bytes follow.
  function void finish(bit bits[$], bit rs);
    i2c_item     t;
    int unsigned nb = bits.size() / 9;
    bit [7:0]    b;
    if (nb == 0) return;
    t = i2c_item::type_id::create("t");
    for (int k = 0; k < nb; k++) begin
      for (int i = 0; i < 8; i++) b[7 - i] = bits[9 * k + i];
      if (k == 0) begin
        t.ten_bit  = (b[7:3] == 5'b11110);
        t.addr     = t.ten_bit ? {b[2:1], 8'h00} : b[7:1];
        t.rw       = b[0];
        t.addr_ack = !bits[8];
        if (t.ten_bit && t.rw && hold != null) t.addr[7:0] = hold.addr[7:0];
      end
      else if (k == 1 && t.ten_bit && !t.rw) begin
        t.addr[7:0] = b;
        t.addr_ack  = t.addr_ack && !bits[17];
      end
      else t.data.push_back(b);
    end
    t.rs     = rs;
    t.n_read = t.rw ? t.data.size() : 0;
    if (hold != null && !(t.ten_bit && t.rw && t.addr[9:8] == hold.addr[9:8])) publish(hold);
    hold = null;
    if (t.ten_bit && !t.rw && t.addr_ack && t.data.size() == 0 && rs) hold = t;
    else publish(t);
  endfunction
  function void publish(i2c_item t);
    `uvm_info(get_name(), t.convert2string(), UVM_HIGH)
    ap.write(t);
  endfunction
  function void report_phase(uvm_phase phase);
    `uvm_info(get_name(), $sformatf("bus: %0d START, %0d repeated START, %0d STOP", n_start, n_rs, n_stop), UVM_LOW)
  endfunction
endclass
