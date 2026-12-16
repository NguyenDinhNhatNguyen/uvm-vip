//***************************************************************************************************************
// Testbench-only APB4 slave (PSTRB byte writes, PPROT ignored): WORDS 32 bit words of memory, random 0 to MAXW wait states per transfer,
// PSLVERR (no write, PRDATA 0) for addresses at or above WORDS * 4. Memory is 0 after reset.
// +BUG=2 flips bit 3 of PRDATA when PADDR[2] is 1 (a read-path bug the scoreboard must catch).
//***************************************************************************************************************
`timescale 1ns/1ps

module apb_mem_slave #(parameter int WORDS = 64, parameter int MAXW = 3) (
  input  logic        PCLK,
  input  logic        PRESETn,
  input  logic [31:0] PADDR,
  input  logic        PSEL,
  input  logic        PENABLE,
  input  logic        PWRITE,
  input  logic [31:0] PWDATA,
  input  logic [3:0]  PSTRB,
  output logic [31:0] PRDATA,
  output logic        PREADY,
  output logic        PSLVERR
);

  localparam int AW = $clog2(WORDS);

  logic [31:0] mem [WORDS];
  int          wait_left;
  int          bug = 0;

  initial void'($value$plusargs("BUG=%d", bug));

  wire          err    = (PADDR >= WORDS * 4);
  wire [AW-1:0] idx    = PADDR[2 +: AW];
  wire          access = PSEL && PENABLE;

  assign PREADY  = access && (wait_left == 0);
  assign PSLVERR = PREADY && err;
  assign PRDATA  = (access && !PWRITE && !err) ? (mem[idx] ^ ((bug == 2 && PADDR[2]) ? 32'h8 : 32'h0)) : 32'h0;

  always @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      wait_left <= 0;
      for (int i = 0; i < WORDS; i++) mem[i] <= '0;
    end
    else begin
      if (PSEL && !PENABLE)    wait_left <= $urandom_range(MAXW, 0);
      else if (access && !PREADY) wait_left <= wait_left - 1;
      if (PREADY && PWRITE && !err)
        for (int b = 0; b < 4; b++) if (PSTRB[b]) mem[idx][8*b +: 8] <= PWDATA[8*b +: 8];
    end
  end

endmodule
