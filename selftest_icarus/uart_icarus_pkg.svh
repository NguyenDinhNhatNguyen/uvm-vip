//***************************************************************************************************************
// UART-only self-test for Icarus Verilog with IVL_UVM (https://github.com/AsFigo/ivl_uvm).
// Same idea as vip_uart_test: an active uart_agent drives a line that is looped to a passive uart_agent, and
// a uart_sb rewritten here for Icarus (see selftest/uart_sb.sv for the Questa one) compares what was sent with
// what each monitor saw. Not used by the Questa flow.
// The cfg handles are copied into locals before use, as Icarus cannot read through two class handles.
//***************************************************************************************************************
package uart_icarus_pkg;

  import uvm_pkg::*;
  import uart_pkg::*;
  `include "uvm_macros.svh"

  // Like uart_sb of the Questa self-test: compares what the driver sent with what a monitor received, in
  // order. The frames are kept as packed vectors, because Icarus does not take queues of class handles as
  // class properties.
  `uvm_analysis_imp_decl(_exp)
  `uvm_analysis_imp_decl(_got)

  function automatic bit [18:0] uart_pack(uart_item t);
    return {t.is_break, t.data, t.parity_err, t.frame_err, 4'(t.data_bits), 2'(t.parity), 2'(t.stop_bits)};
  endfunction

  function automatic string uart_unpack_str(bit [18:0] v);
    uart_item t = new("tmp");
    t.is_break   = v[18];
    t.data       = v[17:10];
    t.parity_err = v[9];
    t.frame_err  = v[8];
    t.data_bits  = v[7:4];
    t.parity     = uart_parity_e'(v[3:2]);
    t.stop_bits  = v[1:0];
    return t.convert2string();
  endfunction

  class uart_sb extends uvm_scoreboard;
    `uvm_component_utils(uart_sb)
    uvm_analysis_imp_exp #(uart_item, uart_sb) exp_imp;
    uvm_analysis_imp_got #(uart_item, uart_sb) got_imp;
    bit [18:0]   exp_q[$], got_q[$];
    int unsigned n_chk, n_err, n_break;   // n_break: breaks received
    function new(string name, uvm_component parent);
      super.new(name, parent);
      exp_imp = new("exp_imp", this);
      got_imp = new("got_imp", this);
    endfunction
    function void write_exp(uart_item t); exp_q.push_back(uart_pack(t)); pair(); endfunction
    function void write_got(uart_item t); got_q.push_back(uart_pack(t)); pair(); endfunction
    function void pair();
      bit [18:0] e, g;
      while (exp_q.size() && got_q.size()) begin
        e = exp_q.pop_front();
        g = got_q.pop_front();
        n_chk++;
        if (g[18]) n_break++;
        if (e[18:8] != g[18:8]) begin
          n_err++;
          `uvm_error(get_name(), $sformatf("MISMATCHED: EXPECTED %s ACTUAL %s", uart_unpack_str(e), uart_unpack_str(g)))
        end
        else `uvm_info(get_name(), $sformatf("MATCHED %s", uart_unpack_str(g)), UVM_HIGH)
      end
    endfunction
    function void check_phase(uvm_phase phase);
      if (exp_q.size() || got_q.size())
        `uvm_error(get_name(), $sformatf("unpaired frames at end: sent %0d received %0d", exp_q.size(), got_q.size()))
    endfunction
    function void report_phase(uvm_phase phase);
      `uvm_info(get_name(), $sformatf("summary: %0d frames compared, %0d errors", n_chk, n_err), UVM_NONE)
    endfunction
  endclass

  class uart_icarus_env extends uvm_env;
    `uvm_component_utils(uart_icarus_env)
    uart_agent uart_a, uart_p;
    uart_sb    uart_chk_a, uart_chk_p;   // driver vs own monitor, driver vs passive monitor
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      uart_a     = uart_agent::type_id::create("uart_a", this);
      uart_p     = uart_agent::type_id::create("uart_p", this);
      uart_chk_a = uart_sb::type_id::create("uart_chk_a", this);
      uart_chk_p = uart_sb::type_id::create("uart_chk_p", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      uart_agent  a, p;
      uart_driver d;
      uart_sb     ca, cp;
      uvm_analysis_port #(uart_item) sent;
      super.connect_phase(phase);
      a = uart_a; p = uart_p; ca = uart_chk_a; cp = uart_chk_p;
      d = a.driver;
      sent = d.sent_ap;
      sent.connect(ca.exp_imp);
      a.ap.connect(ca.got_imp);
      sent.connect(cp.exp_imp);
      p.ap.connect(cp.got_imp);
    endfunction
  endclass

  // Every frame format (5 to 8 bits, none/even/odd parity, 1 or 2 stop bits) at 8 and 16 clocks per bit,
  // with 20 percent of the frames carrying an injected parity or stop-bit error, then frames with
  // short low pulses before them, then the steps of vip_uart_flow_test (break, RTS/CTS flow control).
  class uart_icarus_test extends uvm_test;
    `uvm_component_utils(uart_icarus_test)
    uart_icarus_env env;
    uart_cfg     uart_a_cfg, uart_p_cfg;
    int          bug = 0;   // +BUG=3: the passive monitor uses a wrong baud (clks_per_bit + 25 percent)
                            // +BUG=7: the driver ignores cts_n, +BUG=8: break one bit time too short
    int unsigned n_step_err;   // errors found by the steps themselves
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      uart_cfg ac, pc;
      int b;
      super.build_phase(phase);
      if ($value$plusargs("BUG=%d", b)) bug = b;   // a class property is not accepted as the argument
      uart_a_cfg = uart_cfg::type_id::create("uart_a_cfg");
      uart_p_cfg = uart_cfg::type_id::create("uart_p_cfg");
      ac = uart_a_cfg; pc = uart_p_cfg;
      if (!uvm_config_db #(virtual uart_if)::get(this, "", "uart_drv_vif", ac.vif))
        `uvm_fatal(get_name(), "no uart_drv_vif")
      if (!uvm_config_db #(virtual uart_if)::get(this, "", "uart_mon_vif", pc.vif))
        `uvm_fatal(get_name(), "no uart_mon_vif")
      pc.is_active = UVM_PASSIVE;
      pc.has_cov   = 0;
      pc.drive_cts    = 1;
      pc.cts_off_bits = 0;   // cts_n stays at 0 until the flow control steps
      uvm_config_db #(uart_cfg)::set(this, "env.uart_a", "cfg", ac);
      uvm_config_db #(uart_cfg)::set(this, "env.uart_p", "cfg", pc);
      env = uart_icarus_env::type_id::create("env", this);
    endfunction
    task idle(int unsigned bits);
      uart_cfg ac;
      ac = uart_a_cfg;
      repeat (bits * ac.clks_per_bit) @(posedge ac.vif.clk);
    endtask
    task send_frame(bit [7:0] data, bit bad_parity, bit bad_stop, int unsigned idle_bits);
      uart_one_seq      s;
      uart_icarus_env   e;
      uart_agent        a;
      uart_sequencer    sqr;
      e = env; a = e.uart_a; sqr = a.sequencer;
      s = uart_one_seq::type_id::create("s");
      s.data = data; s.bad_parity = bad_parity; s.bad_stop = bad_stop; s.idle_bits = idle_bits;
      s.start(sqr);
    endtask
    task send_break(int unsigned extra_min, int unsigned extra_max);
      uart_break_seq    s;
      uart_icarus_env   e;
      uart_agent        a;
      uart_sequencer    sqr;
      e = env; a = e.uart_a; sqr = a.sequencer;
      s = uart_break_seq::type_id::create("s");
      s.extra_min = (bug == 8) ? extra_min - 1 : extra_min;
      s.extra_max = (bug == 8) ? extra_min - 1 : extra_max;
      s.start(sqr);
    endtask
    function void expect_eq(string what, int unsigned got, int unsigned exp);
      if (got == exp) return;
      n_step_err++;
      `uvm_error(get_name(), $sformatf("%s: %0d, expected %0d", what, got, exp))
    endfunction
    function int unsigned errs();
      uart_icarus_env e;
      uart_agent      a, p;
      uart_monitor    ma, mp;
      uart_sb         ca, cp;
      e = env; a = e.uart_a; p = e.uart_p; ma = a.monitor; mp = p.monitor; ca = e.uart_chk_a; cp = e.uart_chk_p;
      return ca.n_err + cp.n_err + ma.n_cts_err + mp.n_cts_err + n_step_err;
    endfunction
    function void step(string what, int unsigned n_before);
      $display("CHECKPOINT: %s ... %s", what, (errs() == n_before) ? "PASS" : "FAIL");
    endfunction
    // the steps of vip_uart_flow_test
    task flow_steps();
      uart_rand_seq   r;
      uart_cfg        ac, pc;
      uart_icarus_env e;
      uart_agent      a, p;
      uart_driver     d;
      uart_monitor    mp;
      uart_sequencer  sqr;
      uart_sb         ca, cp;
      int unsigned    b, n0, nb0, cpb;
      ac = uart_a_cfg; pc = uart_p_cfg;
      e = env; a = e.uart_a; p = e.uart_p; d = a.driver; mp = p.monitor; sqr = a.sequencer;
      ca = e.uart_chk_a; cp = e.uart_chk_p;
      for (int k = 0; k < 2; k++) begin
        cpb = (k == 0) ? 8 : 16;
        b = errs();
        nb0 = ca.n_break + cp.n_break;
        for (int nb = 5; nb <= 8; nb++)
          for (int par = 0; par < 3; par++)
            for (int sb = 1; sb <= 2; sb++) begin
              ac.clks_per_bit = cpb; ac.data_bits = nb; ac.parity = uart_parity_e'(par); ac.stop_bits = sb;
              pc.clks_per_bit = cpb; pc.data_bits = nb; pc.parity = uart_parity_e'(par); pc.stop_bits = sb;
              send_frame(8'($urandom), 0, 0, 1);
              send_frame(0, par == 2, 1, 0);   // all bits 0, but not a break; 2 is PAR_ODD
              send_break(1, 1);
              send_break(2, 12);
              send_frame(8'($urandom), 0, 0, 1);
              idle(2);
            end
        expect_eq("breaks received by the two monitors", ca.n_break + cp.n_break - nb0, 96);
        step($sformatf("break and all-zero frame with a bad stop bit, 24 formats at %0d clocks per bit", cpb), b);
      end

      b = errs();
      ac.parity = PAR_EVEN; pc.parity = PAR_EVEN; ac.stop_bits = 1; pc.stop_bits = 1;
      ac.flow_ctrl = (bug != 7);
      pc.flow_ctrl = 1;
      n0 = cp.n_chk;
      fork
        begin
          send_frame(8'h55, 0, 0, 1);
          send_frame(8'hA3, 0, 0, 1);
        end
        begin
          @(negedge pc.vif.line);
          idle(3);
          pc.vif.cts_n <= 1;
          idle(40);
          expect_eq("cts_n rose inside a frame, frames received", cp.n_chk - n0, 1);
          pc.vif.cts_n <= 0;
        end
      join
      idle(2);
      step("cts_n rises inside a frame: this frame is complete, the next one waits", b);

      b = errs();
      n0 = d.n_cts_wait;
      nb0 = ca.n_break + cp.n_break;
      pc.cts_off_bits = 20;
      r = uart_rand_seq::type_id::create("r");
      r.n       = 100;
      r.err_pct = 20;
      r.start(sqr);
      repeat (20) begin
        send_break(1, 12);
        send_frame(8'($urandom), 0, 0, $urandom_range(2));
      end
      pc.cts_off_bits = 0;
      idle(50);   // the cts driver may still be in its last high time
      expect_eq("breaks received by the two monitors", ca.n_break + cp.n_break - nb0, 40);
      expect_eq("some frame had to wait for cts_n", d.n_cts_wait > n0, 1);
      step($sformatf("120 frames and 20 breaks with random cts_n, %0d had to wait", d.n_cts_wait - n0), b);

      // The last step of vip_uart_flow_test (a frame against cts_n is reported) needs
      // set_report_severity_id_override, which IVL_UVM does not have. Here +BUG=7 shows that the check works.
      if (bug == 7) $display("uart_icarus_test: %0d frames reported as started against cts_n", mp.n_cts_err);
    endtask
    task run_phase(uvm_phase phase);
      uart_rand_seq  r;
      uart_cfg       ac, pc;
      uart_icarus_env   e;
      uart_agent     a;
      uart_sequencer sqr;
      uart_sb        ca, cp;
      int unsigned   cpb, n_before, frames;
      phase.raise_objection(this);
      ac = uart_a_cfg; pc = uart_p_cfg;
      e = env; a = e.uart_a; sqr = a.sequencer; ca = e.uart_chk_a; cp = e.uart_chk_p;
      for (int k = 0; k < 2; k++) begin
        cpb = (k == 0) ? 8 : 16;
        n_before = ca.n_err + cp.n_err;
        for (int nb = 5; nb <= 8; nb++)
          for (int par = 0; par < 3; par++)
            for (int sb = 1; sb <= 2; sb++) begin
              ac.clks_per_bit = cpb; ac.data_bits = nb; ac.parity = uart_parity_e'(par); ac.stop_bits = sb;
              pc.clks_per_bit = (bug == 3) ? cpb + cpb / 4 : cpb; pc.data_bits = nb; pc.parity = uart_parity_e'(par); pc.stop_bits = sb;
              r = uart_rand_seq::type_id::create("r");
              r.n       = 6;
              r.err_pct = 20;
              r.start(sqr);
              repeat (2 * cpb) @(posedge ac.vif.clk);   // line idle before the next format
            end
        $display("CHECKPOINT: 24 frame formats at %0d clocks per bit, 6 frames each ... %s", cpb,
                 (ca.n_err + cp.n_err == n_before) ? "PASS" : "FAIL");
      end
      n_before = ca.n_err + cp.n_err;
      r = uart_rand_seq::type_id::create("r");
      r.n          = 40;
      r.glitch_max = ac.clks_per_bit / 2 - 1;
      r.start(sqr);
      repeat (2 * ac.clks_per_bit) @(posedge ac.vif.clk);
      $display("CHECKPOINT: low pulses shorter than half a bit before 40 frames are ignored ... %s",
               (ca.n_err + cp.n_err == n_before) ? "PASS" : "FAIL");
      flow_steps();
      frames = ca.n_chk + cp.n_chk;
      $display("uart_icarus_test: %0d frames compared by the scoreboards, %0d errors", frames, ca.n_err + cp.n_err);
      phase.drop_objection(this);
    endtask
  endclass

endpackage
