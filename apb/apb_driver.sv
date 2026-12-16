// IDLE -> SETUP -> ACCESS (+ wait states) -> IDLE. Signals change with nonblocking assignments after the clock edge.
class apb_master_driver extends uvm_driver #(apb_item);
  `uvm_component_utils(apb_master_driver)
  apb_cfg        cfg;
  virtual apb_if vif;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(apb_cfg)::get(this, "", "cfg", cfg) || cfg.vif == null)
      `uvm_fatal(get_name(), "No apb_cfg with a vif in the config db (key \"cfg\")")
    vif = cfg.vif;
  endfunction
  task run_phase(uvm_phase phase);
    apb_item req;
    idle_bus();
    forever begin
      @(posedge vif.PCLK iff vif.PRESETn === 1'b1);
      seq_item_port.get_next_item(req);
      drive(req);
      seq_item_port.item_done();
    end
  endtask
  function void idle_bus();
    vif.PSEL    <= 0;
    vif.PENABLE <= 0;
    vif.PWRITE  <= 0;
    vif.PADDR   <= 0;
    vif.PWDATA  <= 0;
  endfunction
  // setup phase in this clock, access phase in the next, then wait for PREADY
  virtual task drive(apb_item t);
    int unsigned n = 0;
    vif.PADDR   <= t.addr;
    vif.PWRITE  <= t.write;
    vif.PWDATA  <= t.write ? t.data : '0;
    vif.PSEL    <= 1;
    vif.PENABLE <= 0;
    @(posedge vif.PCLK);
    vif.PENABLE <= 1;
    forever begin
      @(posedge vif.PCLK);
      if (vif.PREADY === 1'b1) break;
      on_wait_state(t, n);
      if (++n >= cfg.ready_timeout) begin
        `uvm_error(get_name(), $sformatf("PREADY timeout after %0d clocks: %s", n, t.convert2string()))
        break;
      end
    end
    t.waits  = n;
    t.slverr = vif.PSLVERR;
    if (!t.write) t.data = vif.PRDATA;
    idle_bus();
    repeat (t.idle) @(posedge vif.PCLK);
  endtask
  // hook for extended drivers (error injection); does nothing here
  virtual task on_wait_state(apb_item t, int unsigned n);
  endtask
endclass
