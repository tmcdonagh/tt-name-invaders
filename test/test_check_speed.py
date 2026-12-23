# SPDX-License-Identifier: Apache-2.0
"""Tests for check_speed.py. Run with: pytest test_check_speed.py"""

import pytest

from check_speed import TooSlow, check

LOG = """Info: Max frequency for clock 'clk$SB_IO_IN_$glb_clk': {before} MHz (PASS at 12.00 MHz)
Info: Routing..
Info: Max frequency for clock        'clk$SB_IO_IN_$glb_clk': {after} MHz (PASS at 12.00 MHz)
"""


def test_the_speed_after_routing_counts():
    assert check(LOG.format(before="20.00", after="38.51")) == 38.51


@pytest.mark.parametrize("speed", ["23.52", "25.19"])
def test_too_slow(speed):
    with pytest.raises(TooSlow) as caught:
        check(LOG.format(before="40.00", after=speed))
    assert speed in str(caught.value)


def test_just_fast_enough():
    assert check(LOG.format(before="20.00", after="25.20")) == 25.2


def test_no_speed_in_the_log():
    with pytest.raises(TooSlow) as caught:
        check("ERROR: something else went wrong\n")
    assert "no speed" in str(caught.value)
