// uvm_reg through apb_reg_adapter: reset values, then write/read with mirror check.
// Prediction is explicit: a uvm_reg_predictor fed by the passive APB monitor.
class vip_reg_test extends vip_base_test;
  `uvm_component_utils(vip_reg_test)
  vip_mem_reg_block                 regs;
  apb_reg_adapter                   adapter;
  uvm_reg_predictor #(apb_item)     predictor;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    regs = vip_mem_reg_block::type_id::create("regs");
    regs.build();
    adapter   = apb_reg_adapter::type_id::create("adapter");
    predictor = uvm_reg_predictor #(apb_item)::type_id::create("predictor", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    regs.default_map.set_sequencer(env.apb_m.sequencer, adapter);
    regs.default_map.set_auto_predict(0);
    predictor.map     = regs.default_map;
    predictor.adapter = adapter;
    env.apb_p.ap.connect(predictor.bus_in);
  endfunction
  task run_phase(uvm_phase phase);
    uvm_reg_hw_reset_seq rst_seq = uvm_reg_hw_reset_seq::type_id::create("rst_seq");
    uvm_status_e         st;
    uvm_reg_data_t       d;
    int unsigned         b;
    phase.raise_objection(this);
    @(posedge apb_m_cfg.vif.PCLK iff apb_m_cfg.vif.PRESETn === 1'b1);

    b = errs_all();
    rst_seq.model = regs;
    rst_seq.start(null);
    checkpoint("uvm_reg_hw_reset_seq: all registers read their reset value", b);

    b = errs_all();
    repeat (20) begin
      foreach (regs.r[i]) begin
        d = {$urandom};
        regs.r[i].write(st, d);
        if (st != UVM_IS_OK) `uvm_error(get_name(), $sformatf("write r%0d status %s", i, st.name()))
      end
      foreach (regs.r[i]) begin
        regs.r[i].mirror(st, UVM_CHECK);
        if (st != UVM_IS_OK) `uvm_error(get_name(), $sformatf("mirror r%0d status %s", i, st.name()))
      end
    end
    checkpoint("80 register writes, each read back with mirror(UVM_CHECK) against the predicted value", b);

    repeat (10) @(posedge apb_m_cfg.vif.PCLK);
    phase.drop_objection(this);
  endtask
endclass
