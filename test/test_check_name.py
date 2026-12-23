# SPDX-License-Identifier: Apache-2.0
"""Tests for check_name.py. Run with: pytest test_check_name.py"""

import pytest

from check_name import BadName, read_name


def source(tmp_path, line):
    path = tmp_path / "project.v"
    path.write_text(f"module top;\n\n  {line}\nendmodule\n", encoding="utf-8")
    return path


@pytest.mark.parametrize("name", ["A", "THOMAS", "MAXIMILLIANA", "thomas", "MARY ANN", "J.R. O'NEIL!", "R2-D2"])
def test_good_names(tmp_path, name):
    assert read_name(source(tmp_path, f'localparam NAME = "{name}";')) == name


def test_spacing_and_comments_do_not_matter(tmp_path):
    assert read_name(source(tmp_path, 'localparam  NAME="AB" ;  // me')) == "AB"


@pytest.mark.parametrize("line, says", [
    ('localparam NAME = "";', "empty"),
    ('localparam NAME = "ABCDEFGHIJKLM";', "13 characters"),
    ('localparam NAME = "ÉMILE";', "É"),
    ('localparam NAME = "A_B";', "_"),
    ('localparam NAME = "   ";', "at least one letter"),
    ('localparam NAME = "-!-";', "at least one letter"),
    ("localparam NAME = “THOMAS”;", "straight quotes"),
    ('localparam NAME = THOMAS;', "quotes"),
    ('localparam NAME = "THOMAS"', "semicolon"),
])
def test_bad_names(tmp_path, line, says):
    with pytest.raises(BadName) as caught:
        read_name(source(tmp_path, line))
    assert says in caught.value.message
    assert caught.value.line == 3


@pytest.mark.parametrize("line", ['localparam NOM = "THOMAS";', '// localparam NAME = "THOMAS";'])
def test_missing_line(tmp_path, line):
    with pytest.raises(BadName) as caught:
        read_name(source(tmp_path, line))
    assert 'localparam NAME = "THOMAS";' in caught.value.message
