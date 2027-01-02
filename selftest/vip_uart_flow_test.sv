// Break in every frame format, and RTS/CTS flow control. The passive agent is the receiver and drives cts_n.
class vip_uart_flow_test extends vip_base_test;
  `uvm_component_utils(vip_uart_flow_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    uart_p_cfg.drive_cts    = 1;
    uart_p_cfg.cts_off_bits = 0;   // cts_n stays at 0 until the flow control steps
  endfunction
  task idle(int unsigned bits);
    repeat (bits * uart_a_cfg.clks_per_bit) @(posedge uart_a_cfg.vif.clk);
  endtask
  task set_format(int unsigned cpb, int unsigned nb, uart_parity_e p, int unsigned sb);
    uart_a_cfg.clks_per_bit = cpb; uart_a_cfg.data_bits = nb; uart_a_cfg.parity = p; uart_a_cfg.stop_bits = sb;
    uart_p_cfg.clks_per_bit = cpb; uart_p_cfg.data_bits = nb; uart_p_cfg.parity = p; uart_p_cfg.stop_bits = sb;
  endtask
  task send_frame(bit [7:0] data, bit bad_parity = 0, bit bad_stop = 0, int unsigned idle_bits = 1);
    uart_one_seq s = uart_one_seq::type_id::create("s");
    s.data = data; s.bad_parity = bad_parity; s.bad_stop = bad_stop; s.idle_bits = idle_bits;
    s.start(env.uart_a.sequencer);
  endtask
  task send_break(int unsigned extra_min, int unsigned extra_max);
    uart_break_seq s = uart_break_seq::type_id::create("s");
    s.extra_min = (bug == 8) ? extra_min - 1 : extra_min;
    s.extra_max = (bug == 8) ? extra_min - 1 : extra_max;
    s.start(env.uart_a.sequencer);
  endtask
  // both monitors must have reported n breaks since the count n0
  function void check_breaks(int unsigned n0, int unsigned n);
    if (env.uart_chk_a.n_break + env.uart_chk_p.n_break - n0 != 2 * n)
      `uvm_error(get_name(), $sformatf("%0d breaks received by the two monitors, expected %0d",
                                       env.uart_chk_a.n_break + env.uart_chk_p.n_break - n0, 2 * n))
  endfunction
  task run_phase(uvm_phase phase);
    uart_rand_seq r;
    int unsigned  cpbs[2] = '{8, 16};
    logic         xz[2]   = '{1'bx, 1'bz};
    int unsigned  b, n0, nb0;
    vip_cts_x_catcher x_catcher;
    phase.raise_objection(this);

    foreach (cpbs[c]) begin
      b = errs_all();
      nb0 = env.uart_chk_a.n_break + env.uart_chk_p.n_break;
      for (int nb = 5; nb <= 8; nb++)
        for (int p = 0; p < 3; p++)
          for (int sb = 1; sb <= 2; sb++) begin
            set_format(cpbs[c], nb, uart_parity_e'(p), sb);
            send_frame($urandom);
            // the line is 0 for the whole frame (odd parity: with the parity bit inverted) but this is not a
            // break. With 1 stop bit and no idle time the line is 1 for one clock only before the break.
            send_frame(0, uart_parity_e'(p) == PAR_ODD, 1, 0);
            send_break(1, 1);
            send_break(2, 12);
            send_frame($urandom);
            idle(2);
          end
      check_breaks(nb0, 48);
      checkpoint($sformatf("break and all-zero frame with a bad stop bit, 24 formats at %0d clocks per bit", cpbs[c]), b);
    end

    b = errs_all();
    set_format(16, 8, PAR_EVEN, 1);
    uart_a_cfg.flow_ctrl = (bug != 7);
    uart_p_cfg.flow_ctrl = 1;
    n0 = env.uart_chk_p.n_chk;
    fork
      begin
        send_frame(8'h55);
        send_frame(8'hA3);
      end
      begin
        @(negedge uart_p_cfg.vif.line);
        idle(3);
        uart_p_cfg.vif.cts_n <= 1;
        idle(40);
        if (env.uart_chk_p.n_chk != n0 + 1)
          `uvm_error(get_name(), $sformatf("cts_n rose inside a frame: %0d frames received, expected 1", env.uart_chk_p.n_chk - n0))
        uart_p_cfg.vif.cts_n <= 0;
      end
    join
    idle(2);
    checkpoint("cts_n rises inside a frame: this frame is complete, the next one waits", b);

    b = errs_all();
    n0 = env.uart_a.driver.n_cts_wait;
    nb0 = env.uart_chk_a.n_break + env.uart_chk_p.n_break;
    uart_p_cfg.cts_off_bits = 20;
    r = uart_rand_seq::type_id::create("r");
    r.n       = 100;
    r.err_pct = 20;
    r.start(env.uart_a.sequencer);
    repeat (20) begin
      send_break(1, 12);
      send_frame($urandom, 0, 0, $urandom_range(2));
    end
    uart_p_cfg.cts_off_bits = 0;
    idle(50);   // the cts driver may still be in its last high time
    check_breaks(nb0, 20);
    if (env.uart_a.driver.n_cts_wait == n0) `uvm_error(get_name(), "no frame had to wait for cts_n")
    checkpoint($sformatf("120 frames and 20 breaks with random cts_n, %0d had to wait", env.uart_a.driver.n_cts_wait - n0), b);

    // the check itself: the driver ignores cts_n on purpose, so the message of this step is not an error
    b = errs_all();
    uart_a_cfg.flow_ctrl = 0;
    env.uart_p.monitor.set_report_severity_id_override(UVM_ERROR, "monitor", UVM_INFO);
    n0 = env.uart_p.monitor.n_cts_err;
    uart_p_cfg.vif.cts_n <= 1;
    idle(2);
    send_frame(8'h3C);
    uart_p_cfg.cts_max_clks = 1000;   // a slow receiver is allowed, so this frame is not reported
    send_frame(8'hC3);
    uart_p_cfg.cts_max_clks = 1;
    uart_p_cfg.vif.cts_n <= 0;
    idle(2);
    if (env.uart_p.monitor.n_cts_err != n0 + 1)
      `uvm_error(get_name(), $sformatf("%0d frames reported as started against cts_n, expected 1", env.uart_p.monitor.n_cts_err - n0))
    checkpoint("a frame that starts while cts_n is 1 is reported, within cts_max_clks it is not", b);

    // cts_n at X or Z, once before a frame (driver) and once inside a start bit (both monitors)
    x_catcher = new();
    uvm_report_cb::add(null, x_catcher);
    foreach (xz[i]) begin
      b  = errs_all();
      n0 = env.uart_chk_p.n_chk;
      x_catcher.n_drv = 0;
      x_catcher.n_mon = 0;
      uart_a_cfg.flow_ctrl = 1;
      uart_p_cfg.vif.cts_n <= xz[i];
      idle(1);
      fork
        send_frame(8'h96);
        begin
          idle(3);
          uart_p_cfg.vif.cts_n <= 0;   // the frame starts now
          @(negedge uart_p_cfg.vif.line);
          uart_p_cfg.vif.cts_n <= xz[i];
          idle(1);
          uart_p_cfg.vif.cts_n <= 0;
        end
      join
      idle(2);
      if (x_catcher.n_drv != 1 || x_catcher.n_mon != 2)
        `uvm_error(get_name(), $sformatf("cts_n at %b: %0d fatals from the driver and %0d from the monitors, expected 1 and 2",
                                         xz[i], x_catcher.n_drv, x_catcher.n_mon))
      if (env.uart_chk_p.n_chk != n0 + 1)
        `uvm_error(get_name(), $sformatf("%0d frames received, expected 1", env.uart_chk_p.n_chk - n0))
      checkpoint($sformatf("cts_n at %b is a fatal of the driver and of both monitors", xz[i]), b);
    end
    uvm_report_cb::delete(null, x_catcher);
    phase.drop_objection(this);
  endtask
endclass
