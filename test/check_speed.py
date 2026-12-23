#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Checks that the FPGA build is fast enough for VGA: check_speed.py build/02-nextpnr.log"""

import re
import sys
from pathlib import Path

NEEDED = 25.2  # MHz. A 640x480 picture needs 25.175.


class TooSlow(Exception):
    pass


def check(log):
    """The speed the build reached, in MHz. Raises TooSlow if a monitor couldn't show it."""
    # The log has an estimate first. The last figure is the real one.
    speeds = re.findall(r"Max frequency for clock\s+'clk(?:\$[^']*)?':\s*([\d.]+) MHz", log)
    if not speeds:
        raise TooSlow("The FPGA build reported no speed. Look further up for what went wrong.")
    if float(speeds[-1]) < NEEDED:
        raise TooSlow(
            f"Your design runs at {speeds[-1]} MHz on the FPGA, but a VGA picture needs {NEEDED} MHz. "
            "Try to do less in a single clock, for example by splitting a long calculation into two steps."
        )
    return float(speeds[-1])


if __name__ == "__main__":
    try:
        speed = check(Path(sys.argv[1]).read_text(errors="replace"))
        print(f"Fast enough: {speed} MHz, and VGA needs {NEEDED} MHz")
    except (TooSlow, OSError) as problem:
        print(f"::error::{problem}")
        sys.exit(1)
