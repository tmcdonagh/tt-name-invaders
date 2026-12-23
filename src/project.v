/*
 * Name Invaders: shoot down the letters of your name before they land.
 *
 * Copyright (c) 2026 Thomas McDonagh
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_tmcdonagh_name_invaders (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // ==========================================================================
  // Put your name here, then commit. Up to 12 characters: A-Z 0-9 space - ' . !
  localparam NAME = "THOMAS";
  // ==========================================================================

  // --------------------------------------------------------------------------
  // Buttons: the gamepad, or switches 1 to 4 if you don't have one

  // The switches can change at any moment, so let them settle for two clocks before using them.
  reg [3:0] settling, switches;
  always @(posedge clk) begin
    if (!rst_n) {switches, settling} <= 0;
    else {switches, settling} <= {settling, ui_in[3:0]};
  end

  wire pad_left, pad_right, pad_a, pad_b, pad_start;

  gamepad_pmod_single gamepad (
      .rst_n(rst_n),
      .clk(clk),
      .pmod_latch(ui_in[4]),
      .pmod_clk(ui_in[5]),
      .pmod_data(ui_in[6]),
      .left(pad_left),
      .right(pad_right),
      .a(pad_a),
      .b(pad_b),
      .start(pad_start),
      // Buttons this game doesn't use:
      .y(),
      .select(),
      .up(),
      .down(),
      .x(),
      .l(),
      .r(),
      .is_present()
  );

  wire left = pad_left | switches[0];
  wire right = pad_right | switches[1];
  wire fire = pad_a | pad_b | switches[2];
  wire start = pad_start | switches[3];

  // --------------------------------------------------------------------------
  // The game and the picture talk to each other. The game says where everything is. While the
  // picture draws that, it notices what touches what, and tells the game.

  // From the game to the picture:
  wire [31:0] alive;
  wire [47:0] shields;
  wire [9:0] fleet_x, fleet_y, ship_x, shot_x, shot_y, bomb_x, bomb_y;
  wire shot_on, bomb_on, show_ship, playing;
  wire [1:0] lives;
  wire [11:0] score;
  wire [2:0] random_column;

  // From the picture to the game:
  wire picture_done;
  wire letter_hit, ship_hit, shot_hits_block, bomb_hits_block;
  wire touches_left, touches_right, at_shields, landed;
  wire bomb_here;
  wire [4:0] letter_number;
  wire [5:0] block_number;
  wire [9:0] pixel_x, pixel_y;

  game game (
      .clk(clk),
      .rst_n(rst_n),
      .left(left),
      .right(right),
      .fire(fire),
      .start(start),
      .alive(alive),
      .shields(shields),
      .fleet_x(fleet_x),
      .fleet_y(fleet_y),
      .ship_x(ship_x),
      .shot_x(shot_x),
      .shot_y(shot_y),
      .shot_on(shot_on),
      .bomb_x(bomb_x),
      .bomb_y(bomb_y),
      .bomb_on(bomb_on),
      .show_ship(show_ship),
      .playing(playing),
      .lives(lives),
      .score(score),
      .random_column(random_column),
      .picture_done(picture_done),
      .letter_hit(letter_hit),
      .letter_number(letter_number),
      .ship_hit(ship_hit),
      .shot_hits_block(shot_hits_block),
      .bomb_hits_block(bomb_hits_block),
      .block_number(block_number),
      .touches_left(touches_left),
      .touches_right(touches_right),
      .at_shields(at_shields),
      .landed(landed),
      .bomb_here(bomb_here),
      .pixel_x(pixel_x),
      .pixel_y(pixel_y)
  );

  wire hsync, vsync;
  wire [1:0] red, green, blue;

  picture #(
      .LETTERS($bits(NAME) / 8),
      .NAME(NAME)
  ) picture (
      .clk(clk),
      .rst_n(rst_n),
      .alive(alive),
      .shields(shields),
      .fleet_x(fleet_x),
      .fleet_y(fleet_y),
      .ship_x(ship_x),
      .shot_x(shot_x),
      .shot_y(shot_y),
      .shot_on(shot_on),
      .bomb_x(bomb_x),
      .bomb_y(bomb_y),
      .bomb_on(bomb_on),
      .show_ship(show_ship),
      .playing(playing),
      .lives(lives),
      .score(score),
      .random_column(random_column),
      .picture_done(picture_done),
      .letter_hit(letter_hit),
      .letter_number(letter_number),
      .ship_hit(ship_hit),
      .shot_hits_block(shot_hits_block),
      .bomb_hits_block(bomb_hits_block),
      .block_number(block_number),
      .touches_left(touches_left),
      .touches_right(touches_right),
      .at_shields(at_shields),
      .landed(landed),
      .bomb_here(bomb_here),
      .pixel_x(pixel_x),
      .pixel_y(pixel_y),
      .hsync(hsync),
      .vsync(vsync),
      .rgb({red, green, blue})
  );

  // --------------------------------------------------------------------------
  // Pins of the Tiny VGA Pmod
  assign uo_out = {hsync, blue[0], green[0], red[0], vsync, blue[1], green[1], red[1]};

  // The bidirectional pins aren't used.
  assign uio_out = 0;
  assign uio_oe  = 0;
  wire _unused = &{ena, uio_in, ui_in[7], 1'b0};

endmodule
