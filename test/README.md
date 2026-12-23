# Tests

| Command | What it does |
|---|---|
| `make` | What GitHub runs: a monitor would show a picture, it moves, and reset works |
| `make strict` | Also checks every rule of the game. Takes about 25 minutes |
| `make WAVES=1` | Also writes every signal to `tb.fst`, for [GTKWave](https://gtkwave.sourceforge.net) or [Surfer](https://surfer-project.org) |
| `pytest` | Tests the two checks below |

- `check_name.py` checks the `NAME` line before anything is built.
- `check_speed.py` checks that the FPGA build is fast enough for VGA.
- `tb.v` holds the design and records the picture, and `vga.py` turns the recording into pixels.

To test the finished chip, copy its netlist (`tt_submission/<your top_module>.v` from the gds action) to `gate_level_netlist.v` and run `make GATES=yes`.
