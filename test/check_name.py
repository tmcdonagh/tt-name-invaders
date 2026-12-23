#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Checks the NAME line in src/project.v, so a typo gets a clear message within seconds."""

import re
import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent / "src" / "project.v"
LONGEST = 12
ALLOWED = re.compile(r"[A-Za-z0-9 .!'-]")
EXAMPLE = 'localparam NAME = "THOMAS";'


class BadName(Exception):
    def __init__(self, line, message):
        super().__init__(message)
        self.line = line
        self.message = message


def read_name(path=PROJECT):
    """The name in the design. Raises BadName if the design can't show it."""
    text = Path(path).read_text(encoding="utf-8", errors="replace")
    for number, line in enumerate(text.splitlines(), 1):
        found = re.match(r"\s*localparam\s+NAME\s*=\s*(.*)", line)
        if found:
            return check(found[1], number)
    raise BadName(1, f"Can't find the line with your name. It should look like this: {EXAMPLE}")


def check(value, line):
    if re.match(r"[“”‘’]", value):
        raise BadName(line, f'Use straight quotes (") around your name, not curly ones: {EXAMPLE}')
    found = re.match(r'"([^"]*)"\s*(;?)', value)
    if not found:
        raise BadName(line, f"Your name needs quotes around it: {EXAMPLE}")
    name, semicolon = found.groups()
    if not semicolon:
        raise BadName(line, f"The line needs a semicolon at the end: {EXAMPLE}")
    if not name:
        raise BadName(line, f"Your name is empty. Put it between the quotes: {EXAMPLE}")
    bad = [c for c in dict.fromkeys(name) if not ALLOWED.match(c)]
    if bad:
        raise BadName(line, f"Your name can only use A-Z, 0-9, spaces and - ' . ! (not {' '.join(bad)}).")
    if len(name) > LONGEST:
        raise BadName(line, f"Your name has {len(name)} characters, and the most that fits is {LONGEST}.")
    if not re.search(r"[A-Za-z0-9]", name):
        raise BadName(line, "Your name needs at least one letter or number.")
    return name


if __name__ == "__main__":
    try:
        print(f"Your name: {read_name()}")
    except BadName as problem:
        # GitHub shows this next to the line in the file.
        print(f"::error file=src/project.v,line={problem.line}::{problem.message}")
        sys.exit(1)
