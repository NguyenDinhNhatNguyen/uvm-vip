// Turns the expected PREADY timeout error of apb_master_driver into an info and counts it.
class vip_timeout_catcher extends uvm_report_catcher;
  `uvm_object_utils(vip_timeout_catcher)
  int unsigned n;
  function new(string name = "vip_timeout_catcher");
    super.new(name);
  endfunction
  function action_e catch();
    if (get_severity() == UVM_ERROR && uvm_is_match("PREADY timeout*", get_message())) begin
      n++;
      set_severity(UVM_INFO);
    end
    return THROW;
  endfunction
endclass
