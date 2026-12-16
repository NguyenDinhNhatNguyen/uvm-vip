// Second APB bus with no RTL: master agent, passive monitor agent and slave agent (responder).
class vip_slave_env extends uvm_env;
  `uvm_component_utils(vip_slave_env)
  apb_agent       apb_m, apb_p;
  apb_slave_agent apb_s;
  apb_sb          apb_chk;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    apb_m   = apb_agent::type_id::create("apb_m", this);
    apb_p   = apb_agent::type_id::create("apb_p", this);
    apb_s   = apb_slave_agent::type_id::create("apb_s", this);
    apb_chk = apb_sb::type_id::create("apb_chk", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    apb_m.ap.connect(apb_chk.act_imp);
    apb_p.ap.connect(apb_chk.pas_imp);
  endfunction
endclass
