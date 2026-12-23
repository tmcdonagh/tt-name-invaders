/*
 * The rules of the game: everything that moves, and everything that can be shot.
 *
 * Copyright (c) 2026 Thomas McDonagh
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module game (
    input wire clk,
    input wire rst_n,

    input wire left,
    input wire right,
    input wire fire,
    input wire start,

    // Where everything is
    output reg [31:0] alive,  // one bit for each letter: four rows of eight
    output reg [47:0] shields,  // one bit for each block: three rows of four shields of four
    output reg [9:0] fleet_x,
    output reg [9:0] fleet_y,
    output reg [9:0] ship_x,
    output reg [9:0] shot_x,
    output reg [9:0] shot_y,
    output reg shot_on,
    output reg [9:0] bomb_x,
    output reg [9:0] bomb_y,
    output reg bomb_on,
    output wire show_ship,
    output reg playing,  // 0 while the game plays itself
    output reg [1:0] lives,
    output reg [11:0] score,  // three digits of four bits each
    output reg [2:0] random_column,  // where the next bomb comes from

    // What the picture noticed
    input wire picture_done,  // one clock after each picture, 60 times a second
    input wire letter_hit,
    input wire [4:0] letter_number,
    input wire ship_hit,
    input wire shot_hits_block,
    input wire bomb_hits_block,
    input wire [5:0] block_number,
    input wire touches_left,
    input wire touches_right,
    input wire at_shields,
    input wire landed,
    input wire bomb_here,  // now drawing the bottom of the lowest letter in random_column
    input wire [9:0] pixel_x,
    input wire [9:0] pixel_y
);

  // Try changing these. Positions and speeds are in pixels, and times in pictures (60 a second).
  localparam [1:0] LIVES = 3;  // 3 at most
  localparam [9:0] SHIP_SPEED = 4;
  localparam [9:0] SHOT_SPEED = 8;  // has to be 8 or less, or shots jump over things
  localparam [9:0] BOMB_SPEED = 4;
  localparam [9:0] FLEET_STEP = 4;
  localparam [9:0] FLEET_DROP = 16;
  localparam [7:0] HIT_TIME = 64;
  localparam [7:0] GAME_OVER_TIME = 128;

  localparam [9:0] FLEET_START_X = 136;
  localparam [9:0] FLEET_START_Y = 48;
  localparam [9:0] SHIP_START = 304;
  localparam [9:0] SHIP_END = 640 - 32;

  reg [5:0] remaining;  // how many letters are left
  reg [2:0] wave;
  reg fleet_right;  // which way the fleet is going
  reg [3:0] fleet_wait;  // pictures since the last step
  reg edge_seen;  // a letter touches the edge the fleet is going to
  reg landed_seen;
  reg bomb_ready;
  reg [7:0] pause;  // everything stands still until this gets to 0
  reg over;
  reg start_before;
  reg demo_right;

  // The ship blinks after it was hit.
  assign show_ship = (pause == 0) || pause[3];

  // The fewer letters are left, the shorter the fleet waits between steps. Later waves wait less.
  wire [3:0] quarter = remaining[5:2];
  wire [3:0] wait_time = (quarter > {1'b0, wave} + 1) ? quarter - {1'b0, wave} : 1;

  // While nobody plays, the ship goes from side to side and keeps shooting.
  wire go_left = playing ? left && !right : !demo_right;
  wire go_right = playing ? right && !left : demo_right;
  wire shoot = playing ? fire : 1'b1;

  wire new_game = start && !start_before && (!playing || over);
  wire game_ends = over && (pause == 1);
  wire fleet_gone = (remaining == 0);

  // Random numbers: a shift register that feeds back on itself. Pressing fire stirs it.
  reg [15:0] random;
  always @(posedge clk) begin
    if (!rst_n) random <= 16'hACE1;
    else if (random == 0) random <= 16'hACE1;
    else random <= {random[14:0], random[15] ^ random[13] ^ random[12] ^ random[10] ^ fire};
  end

  always @(posedge clk) begin
    if (!rst_n) begin
      playing <= 0;
      start_before <= 0;
      demo_right <= 1;
      random_column <= 0;
      score <= 0;
      lives <= LIVES;
      over <= 0;
      pause <= 0;
      wave <= 0;
      ship_x <= SHIP_START;
      {shot_x, shot_y, shot_on} <= 0;
      {bomb_x, bomb_y, bomb_on, bomb_ready} <= 0;
      {edge_seen, landed_seen} <= 0;
      new_fleet;

    end else if (picture_done) begin
      // ----------------------------------------------------------------------
      // The picture is finished, so move everything for the next one.
      start_before <= start;
      random_column <= random[2:0];
      edge_seen <= 0;
      landed_seen <= 0;
      bomb_ready <= 0;

      if (new_game || game_ends) begin
        playing <= new_game;
        score <= 0;
        lives <= LIVES;
        over <= 0;
        pause <= 0;
        wave <= 0;
        ship_x <= SHIP_START;
        shot_on <= 0;
        bomb_on <= 0;
        new_fleet;

      end else if (pause != 0) begin
        pause <= pause - 1;
        if (pause == 1) ship_x <= SHIP_START;

      end else if (landed_seen) begin
        over <= 1;
        pause <= GAME_OVER_TIME;

      end else if (fleet_gone) begin
        if (wave != 7) wave <= wave + 1;
        shot_on <= 0;
        bomb_on <= 0;
        new_fleet;

      end else begin
        // The ship
        if (go_left && ship_x >= SHIP_SPEED) ship_x <= ship_x - SHIP_SPEED;
        if (go_right && ship_x <= SHIP_END - SHIP_SPEED) ship_x <= ship_x + SHIP_SPEED;
        if (ship_x < 64) demo_right <= 1;
        if (ship_x > SHIP_END - 64) demo_right <= 0;

        // Your shot
        if (shot_on) begin
          shot_y <= shot_y - SHOT_SPEED;
          if (shot_y <= 40) shot_on <= 0;
        end else if (shoot) begin
          shot_on <= 1;
          shot_x <= ship_x + 14;
          shot_y <= 440;
        end

        // Their bomb
        if (bomb_on) begin
          bomb_y <= bomb_y + BOMB_SPEED;
          if (bomb_y >= 472) bomb_on <= 0;
        end else begin
          bomb_on <= bomb_ready;
        end

        // The fleet
        if (fleet_wait + 1 < wait_time) begin
          fleet_wait <= fleet_wait + 1;
        end else begin
          fleet_wait <= 0;
          if (edge_seen) begin
            fleet_y <= fleet_y + FLEET_DROP;
            fleet_right <= !fleet_right;
          end else begin
            fleet_x <= fleet_right ? fleet_x + FLEET_STEP : fleet_x - FLEET_STEP;
          end
        end
      end

    end else begin
      // ----------------------------------------------------------------------
      // The picture is being drawn. Remember what it notices.
      if (fleet_right ? touches_right : touches_left) edge_seen <= 1;
      if (landed) landed_seen <= 1;
      if (at_shields) shields <= 0;

      // The next bomb starts here, unless a lower letter comes along.
      if (bomb_here && !bomb_on) begin
        bomb_x <= pixel_x;
        bomb_y <= pixel_y;
        bomb_ready <= 1;
      end

      // The picture is a few clocks behind, so check that the letter isn't gone already.
      if (shot_on && letter_hit && alive[letter_number]) begin
        alive[letter_number] <= 0;
        remaining <= remaining - 1;
        shot_on <= 0;
        add_a_point;
      end

      if (shot_on && shot_hits_block) begin
        shields[block_number] <= 0;
        shot_on <= 0;
      end

      if (bomb_on && bomb_hits_block) begin
        shields[block_number] <= 0;
        bomb_on <= 0;
      end

      if (bomb_on && ship_hit) begin
        bomb_on <= 0;
        shot_on <= 0;
        lives <= lives - 1;
        over <= (lives == 1);
        pause <= (lives == 1) ? GAME_OVER_TIME : HIT_TIME;
      end
    end
  end

  task new_fleet;
    begin
      alive <= 32'hFFFF_FFFF;
      remaining <= 32;
      shields <= 48'hFFFF_FFFF_FFFF;
      fleet_x <= FLEET_START_X;
      fleet_y <= FLEET_START_Y;
      fleet_right <= 1;
      fleet_wait <= 0;
    end
  endtask

  // Counts like you do on paper: 9 becomes 0, and one more for the next digit. Stops at 999.
  task add_a_point;
    begin
      if (score != 12'h999) begin
        if (score[3:0] != 9) begin
          score[3:0] <= score[3:0] + 1;
        end else begin
          score[3:0] <= 0;
          if (score[7:4] != 9) begin
            score[7:4] <= score[7:4] + 1;
          end else begin
            score[7:4] <= 0;
            score[11:8] <= score[11:8] + 1;
          end
        end
      end
    end
  endtask

endmodule
