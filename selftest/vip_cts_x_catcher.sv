// Turns the expected "cts_n is X or Z" fatal of uart_driver and uart_monitor into an info and counts it.
class vip_cts_x_catcher extends uvm_report_catcher;
  `uvm_object_utils(vip_cts_x_catcher)
  int unsigned n_drv, n_mon;
  function new(string name = "vip_cts_x_catcher");
    super.new(name);
  endfunction
  function action_e catch();
    if (get_severity() == UVM_FATAL && uvm_is_match("*cts_n is X or Z*", get_message())) begin
      if (get_id() == "driver") n_drv++;
      else n_mon++;
      set_severity(UVM_INFO);
      set_action(UVM_DISPLAY);   // without this the run still stops
    end
    return THROW;
  endfunction
endclass
