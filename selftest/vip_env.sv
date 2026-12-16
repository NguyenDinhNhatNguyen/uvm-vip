class vip_env extends uvm_env;
  `uvm_component_utils(vip_env)
  apb_agent  apb_m, apb_p;
  uart_agent uart_a, uart_p;
  apb_sb     apb_chk;
  uart_sb    uart_chk_a, uart_chk_p;   // driver vs own monitor, driver vs passive monitor
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    apb_m      = apb_agent::type_id::create("apb_m", this);
    apb_p      = apb_agent::type_id::create("apb_p", this);
    uart_a     = uart_agent::type_id::create("uart_a", this);
    uart_p     = uart_agent::type_id::create("uart_p", this);
    apb_chk    = apb_sb::type_id::create("apb_chk", this);
    uart_chk_a = uart_sb::type_id::create("uart_chk_a", this);
    uart_chk_p = uart_sb::type_id::create("uart_chk_p", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    apb_m.ap.connect(apb_chk.act_imp);
    apb_p.ap.connect(apb_chk.pas_imp);
    uart_a.driver.sent_ap.connect(uart_chk_a.exp_imp);
    uart_a.ap.connect(uart_chk_a.got_imp);
    uart_a.driver.sent_ap.connect(uart_chk_p.exp_imp);
    uart_p.ap.connect(uart_chk_p.got_imp);
  endfunction
endclass
