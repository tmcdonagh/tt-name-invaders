# SPDX-License-Identifier: Apache-2.0
"""What GitHub checks on every push: a monitor would show a picture, and it moves.

These tests don't look for a particular name, color or speed, so they keep passing when you
change those. "make strict" checks this design exactly as it was written.
"""

import cocotb
from cocotb.triggers import Timer

from vga import CLOCK_NS, capture, reset, start


@cocotb.test()
async def shows_a_moving_picture(dut):
    await start(dut)
    first = await capture(dut)
    assert first.border == {0}, "The colors must be off (black) outside the picture"
    assert len(first.colors()) > 1, "The picture is blank"
    second = await capture(dut)
    assert first.pixels != second.pixels, "Nothing moves"


@cocotb.test()
async def reset_starts_again(dut):
    await start(dut)
    first = await capture(dut)
    await Timer(200_123 * CLOCK_NS, "ns")  # somewhere in the middle of the next picture
    await reset(dut)
    again = await capture(dut)
    assert again.pixels == first.pixels, "After a reset the design should start from the beginning"
