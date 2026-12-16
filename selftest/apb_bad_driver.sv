// Error injection for BUG=1: moves PADDR in the first wait state, which breaks APB rule A_STABLE_WAIT.
class apb_bad_driver extends apb_master_driver;
  `uvm_component_utils(apb_bad_driver)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual task on_wait_state(apb_item t, int unsigned n);
    if (n == 0) vif.PADDR <= t.addr ^ 32'h4;
  endtask
endclass
