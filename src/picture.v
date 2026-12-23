/*
 * Draws the game, and notices what touches what while drawing it.
 *
 * Copyright (c) 2026 Thomas McDonagh
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module picture #(
    parameter LETTERS = 1,
    parameter [LETTERS*8-1:0] NAME = "A"
) (
    input wire clk,
    input wire rst_n,

    // Where everything is. See game.v.
    input wire [31:0] alive,
    input wire [47:0] shields,
    input wire [9:0] fleet_x,
    input wire [9:0] fleet_y,
    input wire [9:0] ship_x,
    input wire [9:0] shot_x,
    input wire [9:0] shot_y,
    input wire shot_on,
    input wire [9:0] bomb_x,
    input wire [9:0] bomb_y,
    input wire bomb_on,
    input wire show_ship,
    input wire playing,
    input wire [1:0] lives,
    input wire [11:0] score,
    input wire [2:0] random_column,

    // What touches what
    output wire picture_done,
    output wire letter_hit,
    output wire [4:0] letter_number,
    output wire ship_hit,
    output wire shot_hits_block,
    output wire bomb_hits_block,
    output wire [5:0] block_number,
    output wire touches_left,
    output wire touches_right,
    output wire at_shields,
    output wire landed,
    output wire bomb_here,
    output wire [9:0] pixel_x,
    output wire [9:0] pixel_y,

    // To the monitor
    output reg hsync,
    output reg vsync,
    output reg [5:0] rgb
);

  // Colors are two bits each of red, green and blue.
  localparam [5:0] BACKGROUND = 6'b00_00_00;
  localparam [5:0] ROW_1 = 6'b11_01_00;
  localparam [5:0] ROW_2 = 6'b11_11_00;
  localparam [5:0] ROW_3 = 6'b00_11_00;
  localparam [5:0] ROW_4 = 6'b01_01_11;
  localparam [5:0] SHIP = 6'b00_11_11;
  localparam [5:0] SHIELD = 6'b00_10_01;
  localparam [5:0] SHOT = 6'b11_11_11;
  localparam [5:0] BOMB = 6'b11_00_01;
  localparam [5:0] TEXT = 6'b10_10_10;

  // Your ship. A 1 is a lit dot.
  localparam [8*16-1:0] SHIP_DOTS = {
    16'b0000000110000000,
    16'b0000001111000000,
    16'b0000001111000000,
    16'b0011111111111100,
    16'b0111111111111110,
    16'b1111111111111111,
    16'b1111111111111111,
    16'b1111111111111111
  };

  // --------------------------------------------------------------------------
  // The monitor draws one pixel per clock, left to right and top to bottom.
  // This counts along: (pixel_x, pixel_y) is the pixel being drawn right now.
  wire hsync_0, vsync_0, visible;

  hvsync_generator sync_generator (
      .clk(clk),
      .reset(~rst_n),
      .hsync(hsync_0),
      .vsync(vsync_0),
      .display_on(visible),
      .hpos(pixel_x),
      .vpos(pixel_y)
  );

  assign picture_done = (pixel_x == 0) && (pixel_y == 481);

  // --------------------------------------------------------------------------
  // Working out a pixel takes four steps of one clock each, so that each step is short enough
  // for 25 MHz. The number at the end of a name is the step it belongs to.

  // Step 1: how far is this pixel from everything?
  wire [9:0] from_shot_x = pixel_x - shot_x;  // left of the shot this wraps to a big number
  wire [9:0] from_shot_y = pixel_y - shot_y;
  wire [9:0] from_bomb_x = pixel_x - bomb_x;
  wire [9:0] from_bomb_y = pixel_y - bomb_y;
  wire [9:0] from_ship_x = pixel_x - ship_x;
  wire [9:0] from_shields = pixel_x - 64;

  reg visible_1, shot_1, bomb_1, ship_1, block_1, text_1;
  reg left_edge_1, right_edge_1, shield_zone_1, landing_zone_1;
  reg [9:0] from_fleet_x_1, from_fleet_y_1;
  reg [3:0] ship_column_1;
  reg [2:0] dot_row_1;  // of the ship and the text, which are both lined up with 16 pixels
  reg [5:0] block_1_number;
  reg [5:0] text_place_1;  // the text line has 40 places
  reg [2:0] text_column_1;

  always @(posedge clk) begin
    if (!rst_n) begin
      {visible_1, shot_1, bomb_1, ship_1, block_1, text_1} <= 0;
      {left_edge_1, right_edge_1, shield_zone_1, landing_zone_1} <= 0;
      {from_fleet_x_1, from_fleet_y_1, ship_column_1, dot_row_1} <= 0;
      {block_1_number, text_place_1, text_column_1} <= 0;
    end else begin
      visible_1 <= visible;
      shot_1 <= shot_on && from_shot_x < 4 && from_shot_y < 8;
      bomb_1 <= bomb_on && from_bomb_x < 4 && from_bomb_y < 8;
      ship_1 <= show_ship && from_ship_x < 32 && pixel_y >= 448 && pixel_y < 464;

      // Four shields, 128 pixels apart. Each covers the middle half of its 128 pixels.
      block_1 <= from_shields < 512 && (from_shields[6] ^ from_shields[5])
                 && pixel_y >= 384 && pixel_y < 408;
      block_1_number <= {pixel_y[4:3], from_shields[8:7], from_shields[6], from_shields[4]};

      left_edge_1 <= pixel_x < 4;
      right_edge_1 <= pixel_x >= 636;
      shield_zone_1 <= pixel_y >= 384;
      landing_zone_1 <= pixel_y >= 440;

      from_fleet_x_1 <= pixel_x - fleet_x;
      from_fleet_y_1 <= pixel_y - fleet_y;
      ship_column_1 <= from_ship_x[4:1];
      dot_row_1 <= pixel_y[3:1];
      text_1 <= pixel_y[9:4] == 1;
      text_place_1 <= pixel_x[9:4];
      text_column_1 <= pixel_x[3:1];
    end
  end

  // Step 2: which letter of the fleet is here, and which part of it?
  // Letters are 48 pixels apart, which is three times 16: two for the letter and one for the gap.
  reg visible_2, shot_2, bomb_2, ship_2, block_2, text_2, in_letter_2;
  reg left_edge_2, right_edge_2, shield_zone_2, landing_zone_2;
  reg [2:0] letter_column_2, dot_column_2, dot_row_2;
  reg [1:0] letter_row_2;
  reg [5:0] block_2_number;
  reg [2:0] text_column_2, text_row_2;
  reg [5:0] text_place_2;

  wire [4:0] sixteens_x = from_fleet_x_1[8:4];
  wire [4:0] sixteens_y = from_fleet_y_1[8:4];
  wire [4:0] column = sixteens_x / 3;
  wire [4:0] part_x = sixteens_x % 3;
  wire [4:0] row = sixteens_y / 3;
  wire [4:0] part_y = sixteens_y % 3;

  always @(posedge clk) begin
    if (!rst_n) begin
      {visible_2, shot_2, bomb_2, ship_2, block_2, text_2, in_letter_2} <= 0;
      {left_edge_2, right_edge_2, shield_zone_2, landing_zone_2} <= 0;
      {letter_column_2, letter_row_2, dot_column_2, dot_row_2, block_2_number} <= 0;
      {text_column_2, text_row_2, text_place_2} <= 0;
    end else begin
      {visible_2, shot_2, bomb_2, block_2, text_2} <= {visible_1, shot_1, bomb_1, block_1, text_1};
      ship_2 <= ship_1 && SHIP_DOTS[7'd127-{dot_row_1, ship_column_1}];
      {left_edge_2, right_edge_2} <= {left_edge_1, right_edge_1};
      {shield_zone_2, landing_zone_2} <= {shield_zone_1, landing_zone_1};
      block_2_number <= block_1_number;

      in_letter_2 <= visible_1 && from_fleet_x_1 < 8 * 48 && from_fleet_y_1 < 4 * 48
                     && part_x != 2 && part_y != 2;
      letter_column_2 <= column[2:0];
      letter_row_2 <= row[1:0];
      dot_column_2 <= {part_x[0], from_fleet_x_1[3:2]};
      dot_row_2 <= {part_y[0], from_fleet_y_1[3:2]};

      text_place_2 <= text_place_1;
      text_column_2 <= text_column_1;
      text_row_2 <= dot_row_1;
    end
  end

  // Step 3: is it still there?
  reg visible_3, shot_3, bomb_3, ship_3, block_3, letter_3, text_3;
  reg left_edge_3, right_edge_3, shield_zone_3, landing_zone_3, bomb_here_3;
  reg [4:0] number_3;
  reg [2:0] dot_column_3, dot_row_3;
  reg [5:0] block_3_number;
  reg [63:0] text_shape;

  always @(posedge clk) begin
    if (!rst_n) begin
      {visible_3, shot_3, bomb_3, ship_3, block_3, letter_3, text_3} <= 0;
      {left_edge_3, right_edge_3, shield_zone_3, landing_zone_3, bomb_here_3} <= 0;
      {number_3, dot_column_3, dot_row_3, block_3_number} <= 0;
    end else begin
      {visible_3, shot_3, bomb_3, ship_3} <= {visible_2, shot_2, bomb_2, ship_2};
      block_3 <= block_2 && shields[block_2_number];
      block_3_number <= block_2_number;
      letter_3 <= in_letter_2 && alive[{letter_row_2, letter_column_2}];
      number_3 <= {letter_row_2, letter_column_2};
      dot_column_3 <= dot_column_2;
      dot_row_3 <= dot_row_2;
      text_3 <= text_2 && (text_shape[6'd63-{text_row_2, text_column_2}] || small_ship);
      {left_edge_3, right_edge_3} <= {left_edge_2, right_edge_2};
      {shield_zone_3, landing_zone_3} <= {shield_zone_2, landing_zone_2};
      // The bottom middle of a letter. The game takes the last one of a picture, so the lowest.
      bomb_here_3 <= letter_column_2 == random_column && dot_row_2 == 7 && dot_column_2 == 2;
    end
  end

  assign letter_number = number_3;
  assign block_number = block_3_number;
  assign letter_hit = letter_3 && shot_3;
  assign ship_hit = ship_3 && bomb_3;
  assign shot_hits_block = block_3 && shot_3;
  assign bomb_hits_block = block_3 && bomb_3;
  assign touches_left = letter_3 && left_edge_3;
  assign touches_right = letter_3 && right_edge_3;
  assign at_shields = letter_3 && shield_zone_3;
  assign landed = letter_3 && landing_zone_3;
  assign bomb_here = letter_3 && bomb_here_3;

  // Step 4: which color is it?
  wire letter_dot = name_dots[{which_letter[number_3*4+:4], 6'd63 - {dot_row_3, dot_column_3}}];
  reg [5:0] row_color;
  always @(*) begin
    case (number_3[4:3])
      0: row_color = ROW_1;
      1: row_color = ROW_2;
      2: row_color = ROW_3;
      default: row_color = ROW_4;
    endcase
  end

  always @(posedge clk) begin
    if (!rst_n) begin
      rgb <= 0;
    end else begin
      if (!visible_3) rgb <= 0;  // monitors need black outside the picture
      else if (shot_3) rgb <= SHOT;
      else if (bomb_3) rgb <= BOMB;
      else if (letter_3 && letter_dot) rgb <= row_color;
      else if (ship_3) rgb <= SHIP;
      else if (block_3) rgb <= SHIELD;
      else if (text_3) rgb <= TEXT;
      else rgb <= BACKGROUND;
    end
  end

  // The sync signals have to be as late as the colors. The sync generator already takes one step.
  reg [1:0] hsync_later, vsync_later;
  always @(posedge clk) begin
    if (!rst_n) begin
      {hsync, hsync_later, vsync, vsync_later} <= 6'h3F;
    end else begin
      {hsync, hsync_later} <= {hsync_later, hsync_0};
      {vsync, vsync_later} <= {vsync_later, vsync_0};
    end
  end

  // --------------------------------------------------------------------------
  // Your name, without its spaces. These never change, so they become part of the chip itself.

  // How many of the first `count` characters aren't a space
  function integer without_spaces(input integer count);
    integer i;
    begin
      without_spaces = 0;
      for (i = 0; i < count; i = i + 1)
        if (NAME[(LETTERS-1-i)*8+:8] != " ") without_spaces = without_spaces + 1;
    end
  endfunction

  localparam USED = without_spaces(LETTERS);

  wire [16*64-1:0] name_dots;
  wire [LETTERS*64-1:0] all_dots;
  genvar i;
  generate
    for (i = 0; i < LETTERS; i = i + 1) begin : each_letter
      letter #(.CHAR(NAME[(LETTERS-1-i)*8+:8])) shape (.picture(all_dots[i*64+:64]));
      if (NAME[(LETTERS-1-i)*8+:8] != " ") begin : used
        assign name_dots[without_spaces(i)*64+:64] = all_dots[i*64+:64];
      end
    end
    for (i = USED; i < 16; i = i + 1) begin : unused
      assign name_dots[i*64+:64] = 64'd0;
    end
  endgenerate

  // The fleet repeats the name: which letter of the name is at each of the 32 places?
  wire [32*4-1:0] which_letter;
  generate
    for (i = 0; i < 32; i = i + 1) begin : each_place
      localparam [31:0] LETTER = i % USED;
      assign which_letter[i*4+:4] = LETTER[3:0];
    end
  endgenerate

  // --------------------------------------------------------------------------
  // The line at the top: PRESS START during the demo, the score and your lives during a game

  wire [16*64-1:0] digits;
  generate
    for (i = 0; i < 10; i = i + 1) begin : each_digit
      localparam [31:0] CHAR = "0" + i;
      letter #(.CHAR(CHAR[7:0])) shape (.picture(digits[i*64+:64]));
    end
  endgenerate
  assign digits[16*64-1:10*64] = 0;

  localparam [11*8-1:0] PRESS_START = "PRESS START";
  wire [16*64-1:0] press_start;
  generate
    for (i = 0; i < 11; i = i + 1) begin : each_text
      letter #(.CHAR(PRESS_START[(10-i)*8+:8])) shape (.picture(press_start[i*64+:64]));
    end
  endgenerate
  assign press_start[16*64-1:11*64] = 0;

  wire [5:0] place_in_text = text_place_2 - 14;
  reg [3:0] digit;
  always @(*) begin
    case (text_place_2[1:0])
      2: digit = score[11:8];
      3: digit = score[7:4];
      default: digit = score[3:0];
    endcase

    text_shape = 0;
    if (!playing) begin
      if (place_in_text < 16) text_shape = press_start[place_in_text[3:0]*64+:64];
    end else if (text_place_2 >= 2 && text_place_2 <= 4) begin
      text_shape = digits[digit*64+:64];
    end
  end

  // One small ship for each life, in places 32 and 33, 34 and 35, 36 and 37
  wire small_ship = playing && text_place_2[5:3] == 4 && text_place_2[2:1] < lives
                    && SHIP_DOTS[7'd127-{text_row_2, text_place_2[0], text_column_2}];

endmodule
