// n random frames; err_pct percent of them carry an injected parity or stop-bit error.
// With glitch_max > 0 a low pulse of 1 to glitch_max clocks comes before every frame.
class uart_rand_seq extends uvm_sequence #(uart_item);
  `uvm_object_utils(uart_rand_seq)
  int unsigned n = 10;
  int unsigned err_pct = 0;
  int unsigned glitch_max = 0;
  function new(string name = "uart_rand_seq");
    super.new(name);
  endfunction
  task body();
    repeat (n) begin
      uart_item t = uart_item::type_id::create("t");
      start_item(t);
`ifdef IVL_UVM
      begin
        int unsigned r = $urandom_range(99);
        t.data        = (r < 5) ? 8'h00 : (r < 10) ? 8'hFF : 8'($urandom_range(8'hFE, 8'h01));
        t.idle_bits   = $urandom_range(2);
        t.glitch_clks = 0;
      end
`else  // IVL_UVM
      if (!t.randomize() with { data dist {8'h00 := 5, 8'hFF := 5, [8'h01:8'hFE] :/ 90}; }) `uvm_fatal(get_name(), "randomize failed")
`endif  // IVL_UVM
      t.bad_parity = ($urandom_range(99) < err_pct);
      t.bad_stop   = ($urandom_range(99) < err_pct);
      if (glitch_max > 0) t.glitch_clks = $urandom_range(glitch_max, 1);
      finish_item(t);
    end
  endtask
endclass

// One frame with the given data and errors.
class uart_one_seq extends uvm_sequence #(uart_item);
  `uvm_object_utils(uart_one_seq)
  bit [7:0]    data;
  bit          bad_parity, bad_stop;
  int unsigned idle_bits = 1;
  function new(string name = "uart_one_seq");
    super.new(name);
  endfunction
  task body();
    uart_item t = uart_item::type_id::create("t");
    start_item(t);
    t.data       = data;
    t.bad_parity = bad_parity;
    t.bad_stop   = bad_stop;
    t.idle_bits  = idle_bits;
    finish_item(t);
  endtask
endclass

// One break, extra_min to extra_max bit times longer than a frame.
class uart_break_seq extends uvm_sequence #(uart_item);
  `uvm_object_utils(uart_break_seq)
  int unsigned extra_min = 1;
  int unsigned extra_max = 12;
  function new(string name = "uart_break_seq");
    super.new(name);
  endfunction
  task body();
    uart_item t = uart_item::type_id::create("t");
    start_item(t);
    t.send_break  = 1;
    t.break_extra = $urandom_range(extra_max, extra_min);
    finish_item(t);
  endtask
endclass
