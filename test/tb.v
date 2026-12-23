`default_nettype none
`timescale 1ns / 1ps

/* This testbench just instantiates the module and makes some convenient wires
   that can be driven / tested by the cocotb test.py.
*/
module tb ();

  // Dump the signals to a FST file. You can view it with gtkwave or surfer.
  // It is off by default because a few pictures make a big file: run "make WAVES=1" to get it.
`ifdef WAVES
  initial begin
    $dumpfile("tb.fst");
    $dumpvars(0, tb);
    #1;
  end
`endif

  // Wire up the inputs and outputs:
  reg clk = 0;
  always #20 clk = !clk;  // 25 MHz. Made here because it is much faster than in Python.

  reg rst_n;
  reg ena;
  reg [7:0] ui_in;
  reg [7:0] uio_in;
  wire [7:0] uo_out;
  wire [7:0] uio_out;
  wire [7:0] uio_oe;
`ifdef GL_TEST
  wire VPWR = 1'b1;
  wire VGND = 1'b0;
`endif

  // The design. The Makefile gets its name from top_module in info.yaml.
  `TOP_MODULE user_project (

      // Include power ports for the Gate Level test:
`ifdef GL_TEST
      .VPWR(VPWR),
      .VGND(VGND),
`endif

      .ui_in  (ui_in),    // Dedicated inputs
      .uo_out (uo_out),   // Dedicated outputs
      .uio_in (uio_in),   // IOs: Input path
      .uio_out(uio_out),  // IOs: Output path
      .uio_oe (uio_oe),   // IOs: Enable path (active high: 0=input, 1=output)
      .ena    (ena),      // enable - goes high when design is selected
      .clk    (clk),      // clock
      .rst_n  (rst_n)     // not reset
  );

  // A simple monitor. When asked, it records the pins for one whole picture, starting when the
  // vertical sync pulse ends, and writes them to picture.hex for vga.py to look at.
  localparam CLOCKS = 800 * 525;
  reg [7:0] picture[0:CLOCKS-1];
  reg record = 0;  // set by vga.py
  reg recorded = 0;  // changes when picture.hex is ready
  reg recording = 0;
  reg vsync_before = 1;
  integer n = 0;

  // Pins are read halfway through each clock, when they have settled.
  always @(negedge clk) begin
    vsync_before <= uo_out[3];
    if (recording || (record && !vsync_before && uo_out[3])) begin
      picture[n] = uo_out;
      n = n + 1;
      recording = n < CLOCKS;
      if (!recording) begin
        n = 0;
        $writememh("picture.hex", picture);
        recorded = !recorded;
      end
    end
  end

endmodule
