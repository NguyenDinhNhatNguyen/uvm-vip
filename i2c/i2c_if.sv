//***************************************************************************************************************
// I2C bus (NXP UM10204): open-drain SCL and SDA with pull-ups. Each side only pulls a line low.
// The VIP pulls through m_scl/m_sda (master driver), mx_scl/mx_sda (masters 1 to 3) and s_scl/s_sda (slave driver),
// 0 = pull low.
// A DUT connects its own open-drain outputs, for example: assign SDA = dut_sda_oe ? 1'b0 : 1'bz;
// Timing is counted in clocks of `clk`.
//***************************************************************************************************************
`timescale 1ns/1ps

interface i2c_if (input logic clk);

  tri1  SCL;
  tri1  SDA;
  logic m_scl = 1, m_sda = 1;   // master driver, master_id 0
  logic [3:1] mx_scl = '1, mx_sda = '1;   // master drivers, master_id 1 to 3
  logic s_scl = 1, s_sda = 1;   // slave driver

  assign SCL = (m_scl && (&mx_scl) && s_scl) ? 1'bz : 1'b0;
  assign SDA = (m_sda && (&mx_sda) && s_sda) ? 1'bz : 1'b0;

  bit checks_on = 1;

  // the pull-ups keep both lines at a known level
  A_NO_X: assert property (@(posedge clk) disable iff (!checks_on) !$isunknown({SCL, SDA}))
    else $error("A_NO_X: X on SCL or SDA");

  C_START:   cover property (@(posedge clk) SCL && $past(SCL) && $fell(SDA));
  C_STOP:    cover property (@(posedge clk) SCL && $past(SCL) && $rose(SDA));
  C_STRETCH: cover property (@(posedge clk) m_scl && (&mx_scl) && !SCL);   // masters released SCL, a slave holds it low
  C_ARB:     cover property (@(posedge clk) SCL && m_sda != (&mx_sda));   // master 0 and another master send different bits

endinterface
