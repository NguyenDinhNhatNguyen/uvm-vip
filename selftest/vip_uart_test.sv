// Every frame format (5 to 8 bits, none/even/odd parity, 1 or 2 stop bits) at 8 and 16 clocks per bit,
// with 20 percent of the frames carrying an injected parity or stop-bit error.
class vip_uart_test extends vip_base_test;
  `uvm_component_utils(vip_uart_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    uart_rand_seq r;
    int unsigned  cpbs[2] = '{8, 16};
    int unsigned  b;
    phase.raise_objection(this);
    foreach (cpbs[c]) begin
      b = errs_all();
      for (int nb = 5; nb <= 8; nb++)
        for (int p = 0; p < 3; p++)
          for (int sb = 1; sb <= 2; sb++) begin
            uart_a_cfg.clks_per_bit = cpbs[c];
            uart_a_cfg.data_bits    = nb;
            uart_a_cfg.parity       = uart_parity_e'(p);
            uart_a_cfg.stop_bits    = sb;
            uart_p_cfg.clks_per_bit = (bug == 3) ? cpbs[c] + cpbs[c] / 4 : cpbs[c];
            uart_p_cfg.data_bits    = nb;
            uart_p_cfg.parity       = uart_parity_e'(p);
            uart_p_cfg.stop_bits    = sb;
            r = uart_rand_seq::type_id::create("r");
            r.n       = 6;
            r.err_pct = 20;
            r.start(env.uart_a.sequencer);
            repeat (2 * cpbs[c]) @(posedge uart_a_cfg.vif.clk);   // line idle before the next format
          end
      checkpoint($sformatf("24 frame formats at %0d clocks per bit, 6 frames each", cpbs[c]), b);
    end

    b = errs_all();
    r = uart_rand_seq::type_id::create("r");
    r.n          = 40;
    r.glitch_max = uart_a_cfg.clks_per_bit / 2 - 1;
    r.start(env.uart_a.sequencer);
    repeat (2 * uart_a_cfg.clks_per_bit) @(posedge uart_a_cfg.vif.clk);
    checkpoint("low pulses shorter than half a bit before 40 frames are ignored", b);
    phase.drop_objection(this);
  endtask
endclass
