# SPDX-License-Identifier: Apache-2.0
"""Watches the VGA pins of a design, like a monitor does."""

from collections import Counter
from pathlib import Path

from cocotb.triggers import ClockCycles, FallingEdge, SimTimeoutError, ValueChange, with_timeout

CLOCK_NS = 40  # set in tb.v
WIDTH, HEIGHT = 640, 480
LINE, LINES = 800, 525  # clocks per line and lines per picture, borders included
HSYNC = range(640 + 16, 640 + 16 + 96)  # where in a line the horizontal pulse is
TOP = 33  # lines between the end of the vertical pulse and the picture
VSYNC = range(LINE * (TOP + 480 + 10), LINE * LINES)


async def start(dut, ui_in=0):
    """Sets the inputs and resets the design."""
    dut.ena.value = 1
    dut.ui_in.value = ui_in
    dut.uio_in.value = 0
    await reset(dut)


async def reset(dut):
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1


def split(pins):
    """The Tiny VGA Pmod: hsync, vsync and a color as RRGGBB."""
    def bit(n):
        return pins >> n & 1

    color = bit(0) << 5 | bit(4) << 4 | bit(1) << 3 | bit(5) << 2 | bit(2) << 1 | bit(6)
    return bit(7), bit(3), color


class Frame:
    """One picture. pixels[y][x] is the color as RRGGBB, 0 to 63."""

    def __init__(self, pixels, border):
        self.pixels = pixels
        self.border = border  # colors seen outside the picture

    def colors(self):
        return Counter(color for row in self.pixels for color in row)


async def capture(dut):
    """Waits for the next picture and returns it. Fails if the sync timing is wrong."""
    # tb.v does the recording: waking up Python on every clock would be very slow.
    dut.record.value = 1
    try:
        await with_timeout(ValueChange(dut.recorded), 3 * LINE * LINES * CLOCK_NS, "ns")
    except SimTimeoutError:
        raise AssertionError("There is no vertical sync, so a monitor would show nothing") from None
    dut.record.value = 0
    # Some versions of Icarus add comment lines.
    lines = Path("picture.hex").read_text().splitlines()
    values = [value for line in lines if not line.startswith("//") for value in line.split()]
    assert "xx" not in values and len(values) == LINE * LINES, "Some pins have no clear value (x)"
    seen = {value: split(int(value, 16)) for value in set(values)}
    pins = [seen[value] for value in values]
    for i, (hsync, vsync, _) in enumerate(pins):
        assert hsync == (i % LINE not in HSYNC), f"Horizontal sync is wrong at line {i // LINE}, clock {i % LINE}"
        assert vsync == (i not in VSYNC), f"Vertical sync is wrong at line {i // LINE}, clock {i % LINE}"

    pixels, border = [], set()
    for line in range(LINES):
        colors = [color for _, _, color in pins[line * LINE : (line + 1) * LINE]]
        if line in range(TOP, TOP + HEIGHT):
            pixels.append(colors[:WIDTH])
            colors = colors[WIDTH:]
        border.update(colors)
    return Frame(pixels, border)
