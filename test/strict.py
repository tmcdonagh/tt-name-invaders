# SPDX-License-Identifier: Apache-2.0
"""Checks every rule of the game as it was written. Run with: make strict"""

import re
from pathlib import Path

import cocotb
from cocotb.triggers import RisingEdge, Timer

from check_name import read_name
from vga import CLOCK_NS, capture, reset, start

SRC = Path(__file__).resolve().parent.parent / "src"
NAME = read_name().upper().replace(" ", "")
ROWS = [0b110100, 0b111100, 0b001100, 0b010111]
LEFT, RIGHT, FIRE, START = 1, 2, 4, 8
ALL = 2**32 - 1
WHOLE = 2**48 - 1


def letters():
    found = {}
    for char, body in re.findall(r'"(.)":\s*drawing = \{(.*?)\};', (SRC / "letter.v").read_text(), re.S):
        found[char] = re.findall(r"8'b([01_]{8})", body)
    return found


class Game:
    """Reads and changes the registers of the game."""

    def __init__(self, dut):
        object.__setattr__(self, "regs", dut.user_project.game)
        object.__setattr__(self, "dut", dut)

    def __getattr__(self, name):
        return int(getattr(self.regs, name).value)

    def __setattr__(self, name, value):
        getattr(self.regs, name).value = value

    async def pictures(self, count=1):
        """Waits until everything has moved this many times."""
        for _ in range(count):
            await RisingEdge(self.regs.picture_done)
        await Timer(3 * CLOCK_NS, "ns")

    async def play(self):
        """Resets, starts a game with the switch, and lets go of it."""
        await start(self.dut, ui_in=START)
        await self.pictures(1)
        self.dut.ui_in.value = 0
        assert self.playing


async def new_game(dut):
    game = Game(dut)
    await game.play()
    return game


def lit(frame, x, y, width, height):
    return [[frame.pixels[y + b][x + a] for a in range(width)] for b in range(height)]


@cocotb.test()
async def fleet_spells_the_name(dut):
    """Eight letters a row, four rows, the name repeating, spaces skipped."""
    game = await new_game(dut)
    frame = await capture(dut)
    font = letters()
    x, y = 136, 48
    for n in range(32):
        row, column = divmod(n, 8)
        shape = font[NAME[n % len(NAME)]]
        want = [[ROWS[row] if shape[b // 4][a // 4] == "1" else 0 for a in range(32)] for b in range(32)]
        assert lit(frame, x + 48 * column, y + 48 * row, 32, 32) == want, f"Letter {n} is wrong"
    assert game.remaining == 32


@cocotb.test()
async def fleet_steps_and_turns(dut):
    game = await new_game(dut)
    before = game.fleet_x
    await game.pictures(8)
    assert game.fleet_x == before + 4  # 32 letters: one step every 8 pictures
    # The last column touches the right edge.
    game.fleet_x = 640 - (7 * 48 + 32)
    y = game.fleet_y
    await game.pictures(9)
    assert (game.fleet_y, game.fleet_right) == (y + 16, 0)
    x = game.fleet_x
    await game.pictures(8)
    assert (game.fleet_x, game.fleet_y) == (x - 4, y + 16)
    game.fleet_x = 0
    await game.pictures(9)
    assert (game.fleet_y, game.fleet_right) == (y + 32, 1)


@cocotb.test()
async def last_letter_reaches_both_edges(dut):
    """Shot away columns don't count, even when that puts the fleet's corner off the screen."""
    game = await new_game(dut)
    game.alive = 1 << 7  # top right
    game.remaining = 1
    game.fleet_right = 0
    game.fleet_x = (8 - 7 * 48) % 1024
    y = game.fleet_y
    await game.pictures(2)
    assert game.fleet_x == (0 - 7 * 48) % 1024 and game.fleet_y == y
    await game.pictures(1)
    assert (game.fleet_y, game.fleet_right) == (y + 16, 1)
    game.alive = 1  # top left
    game.fleet_x = 640 - 32 - 4
    await game.pictures(1)
    assert game.fleet_x == 640 - 32
    await game.pictures(1)
    assert (game.fleet_y, game.fleet_right) == (y + 32, 0)


@cocotb.test()
async def fleet_speeds_up(dut):
    game = await new_game(dut)
    for remaining, wave, pictures in [(16, 0, 4), (16, 2, 2), (8, 5, 1), (3, 0, 1)]:
        game.remaining = remaining
        game.wave = wave
        game.fleet_x = 100
        game.fleet_right = 1
        game.fleet_wait = 0
        await game.pictures(2 * pictures)
        assert game.fleet_x == 108, f"{remaining} letters in wave {wave}"


@cocotb.test()
async def shot_takes_one_letter(dut):
    game = await new_game(dut)
    game.score = 0x099
    game.shot_x = 136 + 48 * 2 + 14
    game.shot_y = 48 + 48 * 4
    game.shot_on = 1
    await game.pictures(4)
    gone = 3 * 8 + 2
    assert game.alive == ALL & ~(1 << gone)
    assert (game.remaining, game.score, game.shot_on) == (31, 0x100, 0)
    game.score = 0x999
    game.shot_x = 136 + 48 * 5 + 14
    game.shot_y = 48 + 48 * 4
    game.shot_on = 1
    await game.pictures(4)
    assert (game.remaining, game.score) == (30, 0x999)


@cocotb.test()
async def letters_count_once(dut):
    """A shot that keeps going, like in challenge 4 of the README, must not count a letter twice."""
    game = await new_game(dut)
    for n in range(4):
        game.shot_x, game.shot_y, game.shot_on = 136 + 14, 48 + 48 * n + 24, 1
        await game.pictures(2)
    gone = 32 - bin(game.alive).count("1")
    assert gone == 4 and (game.remaining, game.score) == (28, 4)


@cocotb.test()
async def firing(dut):
    game = await new_game(dut)
    game.alive = 1
    dut.ui_in.value = FIRE
    await game.pictures(1)
    assert (game.shot_on, game.shot_x, game.shot_y) == (1, game.ship_x + 14, 440)
    await game.pictures(1)
    assert game.shot_y == 432
    dut.ui_in.value = 0
    game.shot_x = 400
    game.shot_y = 40
    await game.pictures(2)
    assert game.shot_on == 0


@cocotb.test()
async def next_wave(dut):
    game = await new_game(dut)
    game.alive = 0
    game.remaining = 0
    game.shields = 5
    game.score = 0x032
    await game.pictures(1)
    assert (game.alive, game.remaining, game.wave, game.shields) == (ALL, 32, 1, WHOLE)
    assert (game.fleet_x, game.fleet_y, game.score, game.lives) == (136, 48, 0x032, 3)
    game.wave = 7
    game.remaining = 0
    await game.pictures(1)
    assert game.wave == 7


@cocotb.test()
async def bombs_come_from_the_lowest_letter(dut):
    game = await new_game(dut)
    game.alive = ALL & ~(0xFF << 24)  # the bottom row is gone
    game.bomb_on = 0
    await game.pictures(2)
    assert game.bomb_on
    column, offset = divmod(game.bomb_x - game.fleet_x, 48)
    assert 0 <= column < 8 and 10 <= offset <= 18
    assert 48 + 48 * 2 + 28 <= game.bomb_y <= 48 + 48 * 2 + 40


@cocotb.test()
async def bomb_takes_a_life(dut):
    game = await new_game(dut)
    for lives in (2, 1):
        game.ship_x = 100
        game.bomb_x = 110
        game.bomb_y = 440
        game.bomb_on = 1
        await game.pictures(2)
        assert (game.lives, game.bomb_on, game.over) == (lives, 0, 0)
        fleet = game.fleet_x
        await game.pictures(30)
        assert game.fleet_x == fleet and game.pause > 0
        game.pause = 1
        await game.pictures(1)
        assert (game.pause, game.ship_x, game.lives) == (0, 304, lives)
    game.bomb_x = 318
    game.bomb_y = 440
    game.bomb_on = 1
    await game.pictures(2)
    assert (game.lives, game.over, game.playing) == (0, 1, 1)
    game.pause = 1
    await game.pictures(1)
    assert (game.playing, game.over, game.lives, game.alive) == (0, 0, 3, ALL)


@cocotb.test()
async def landing_ends_the_game(dut):
    game = await new_game(dut)
    game.fleet_y = 448 - (3 * 48 + 32) - 16
    await game.pictures(2)
    assert game.over == 0
    game.fleet_y = 448 - (3 * 48 + 32)
    await game.pictures(2)
    assert game.over == 1


@cocotb.test()
async def shields_lose_blocks(dut):
    game = await new_game(dut)
    # Second shield, third block from the left. A shot comes from below, a bomb from above.
    x = 64 + 128 + 32 + 2 * 16 + 6
    game.shot_x, game.shot_y, game.shot_on = x, 416, 1
    game.bomb_on = 0
    game.alive = 1
    await game.pictures(3)
    bit = lambda row: 1 << (row * 16 + 1 * 4 + 2)
    assert (game.shields, game.shot_on) == (WHOLE & ~bit(2), 0)
    game.bomb_x, game.bomb_y, game.bomb_on = x, 372, 1
    await game.pictures(3)
    assert game.shields == WHOLE & ~bit(2) & ~bit(0)
    frame = await capture(dut)
    colors = {row: lit(frame, 64 + 128 + 32 + 2 * 16, 384 + 8 * row, 16, 8) for row in range(3)}
    assert colors[0] == colors[2] == [[0] * 16] * 8
    assert 0 not in sum(colors[1], [])


@cocotb.test()
async def shields_go_when_the_fleet_arrives(dut):
    game = await new_game(dut)
    game.bomb_y, game.bomb_on = 100, 1  # only one bomb at a time, so this keeps others away
    game.fleet_y = 384 - (3 * 48 + 32)
    await game.pictures(2)
    assert game.shields == WHOLE
    game.fleet_y = 384 - (3 * 48 + 32) + 16
    await game.pictures(2)
    assert game.shields == 0


@cocotb.test()
async def ship_moves_and_stops(dut):
    game = await new_game(dut)
    dut.ui_in.value = RIGHT
    await game.pictures(2)
    assert game.ship_x == 312
    dut.ui_in.value = LEFT | RIGHT
    await game.pictures(2)
    assert game.ship_x == 312
    dut.ui_in.value = LEFT
    await game.pictures(1)
    assert game.ship_x == 308
    game.ship_x = 4
    await game.pictures(3)
    assert game.ship_x == 0
    dut.ui_in.value = RIGHT
    game.ship_x = 604
    await game.pictures(3)
    assert game.ship_x == 608


@cocotb.test()
async def demo_plays_itself(dut):
    await start(dut)
    game = Game(dut)
    await game.pictures(3)
    assert game.playing == 0
    x = game.ship_x
    await game.pictures(3)
    assert game.ship_x != x and game.shot_on
    for edge in (0, 608):
        game.ship_x = edge
        await game.pictures(30)
        assert 0 < game.ship_x < 608


@cocotb.test()
async def start_counts_once_per_press(dut):
    await start(dut, ui_in=START)
    game = Game(dut)
    await game.pictures(2)
    assert game.playing
    game.lives = 1
    game.bomb_x, game.bomb_y, game.bomb_on = game.ship_x + 10, 440, 1
    await game.pictures(2)
    assert game.over
    game.pause = 1
    await game.pictures(3)
    assert game.playing == 0, "Start is still held from the last game"
    dut.ui_in.value = 0
    await game.pictures(2)
    dut.ui_in.value = START
    await game.pictures(1)
    assert game.playing


async def gamepad(dut, buttons):
    """Sends one reading like the Gamepad Pmod: twelve bits, b first and r last."""
    names = "b y select start up down left right a x l r".split()
    bits = [1] * 12 if buttons is None else [int(name in buttons) for name in names]
    for bit in bits:
        for pins in (bit << 6, bit << 6 | 1 << 5):
            dut.ui_in.value = pins
            await Timer(10 * CLOCK_NS, "ns")
    for pins in (1 << 4, 0):
        dut.ui_in.value = pins
        await Timer(10 * CLOCK_NS, "ns")


@cocotb.test()
async def gamepad_works(dut):
    await start(dut)
    game = Game(dut)
    await gamepad(dut, ["start"])
    await game.pictures(1)
    assert game.playing
    for buttons, moved in [(["right"], 4), (["left"], -4), ([], 0), (None, 0)]:
        await gamepad(dut, buttons)
        x = game.ship_x
        await game.pictures(1)
        assert game.ship_x == x + moved, f"{buttons}"
    for button in "ab":
        game.shot_on = 0
        await gamepad(dut, [button])
        await game.pictures(1)
        assert game.shot_on
        await gamepad(dut, None)  # unplugged with the button down


@cocotb.test()
async def top_line(dut):
    game = await new_game(dut)
    game.score = 0x407
    game.lives = 2
    frame = await capture(dut)
    font = letters()
    for n, digit in enumerate("407"):
        got = [[int(c != 0) for c in row] for row in lit(frame, 32 + 16 * n, 16, 16, 16)]
        assert got == [[int(font[digit][b // 2][a // 2]) for a in range(16)] for b in range(16)]
    ships = [any(map(any, lit(frame, 512 + 32 * n, 16, 32, 16))) for n in range(3)]
    assert ships == [True, True, False]
    await reset(dut)
    await game.pictures(1)
    frame = await capture(dut)
    for n, char in enumerate("PRESS START"):
        got = [[int(c != 0) for c in row] for row in lit(frame, 224 + 16 * n, 16, 16, 16)]
        want = font.get(char, ["0" * 8] * 8)
        assert got == [[int(want[b // 2][a // 2]) for a in range(16)] for b in range(16)], char
