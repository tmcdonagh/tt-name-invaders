![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg) ![](../../workflows/fpga/badge.svg)

# Name Invaders

The invaders are the letters of your name. Shoot them down before they land.

![A fleet of letters spelling THOMAS over and over, with a ship shooting at it](docs/demo.gif)

This is a [Tiny Tapeout](https://tinytapeout.com) design: a whole game made of logic gates, that can be loaded onto an FPGA today, or made into a real chip. There is no processor and no software in it.

## Put your name in it

1. Press **Use this template** at the top of this page, then **Create a new repository**. Keep it public.
2. In your new repo, open [src/project.v](src/project.v), press the pencil, and change the name near the top:

   ```verilog
   localparam NAME = "THOMAS";
   ```

   Up to 12 characters: A-Z, 0-9, spaces and `-` `'` `.` `!`
3. Press **Commit changes**. GitHub now builds your chip and your FPGA file. This takes about 10 minutes, and you can watch it in the **Actions** tab.
4. Open [flash.mcdonaghcorp.com](https://flash.mcdonaghcorp.com), paste the link of your repo, and load it onto a Tiny Tapeout FPGA board.

If something goes wrong with your name, the Actions tab says what to change.

## What you need

- A Tiny Tapeout FPGA board
- A [Tiny VGA Pmod](https://github.com/mole99/tiny-vga) in the board's output Pmod connector, and a VGA monitor
- A [Gamepad Pmod](https://github.com/psychogenic/gamepad-pmod) in the board's input Pmod connector. Without one, play with the switches.

| | Gamepad | Switch |
|---|---|---|
| Left | left | 1 |
| Right | right | 2 |
| Fire | A or B | 3 |
| Start | Start | 4 |

**Keep switches 5, 6 and 7 off.** The gamepad uses the same pins. With a gamepad, keep 1 to 4 off too.

The 7-segment display flickers while this runs. It shares its pins with the VGA Pmod.

## How to play

- The game plays itself until you press Start.
- You have one shot in the air at a time. Hold fire to keep shooting.
- The fewer letters are left, the faster they move. Every new fleet starts faster.
- Shields stop bombs, and your own shots too.
- You have three lives. If the letters reach your ship, the game is over at once.

## How it works

A monitor draws its picture one dot at a time, 60 pictures a second. The design works out the color of every dot just as the monitor needs it, 25 million times a second.

- [src/project.v](src/project.v) has your name, and connects the buttons, the game and the picture. Start here.
- [src/game.v](src/game.v) has the rules: moving, shooting, lives and score.
- [src/picture.v](src/picture.v) turns the game into colors.
- [src/letter.v](src/letter.v) has the shape of every letter, drawn with 1s and 0s.

The picture also acts as referee. If a dot belongs to your shot and to a letter at the same time, that letter was hit. So the game never has to compare your shot with all 32 letters.

Your name isn't stored in a memory. The tools turn its letters into logic gates, so your name decides how the chip is wired.

## Now try changing...

From easy to hard. The checks on GitHub don't mind any of these.

1. **The colors.** Each one is two bits of red, green and blue at the top of `picture.v`.
2. **Your ship.** Redraw `SHIP_DOTS` in `picture.v` by moving the 1s around.
3. **The difficulty.** `game.v` starts with the number of lives and the speeds. What happens at `BOMB_SPEED = 8`?
4. **A super shot.** Find where a letter gets hit in `game.v`. Which line makes your shot disappear? What if it didn't?
5. **A warning.** Turn the background dark red while your ship is blinking. `picture.v` gets `show_ship` from the game.

## Make it a real chip

A design on an FPGA is gone when you load the next one. To have your name in silicon for good, submit it to a Tiny Tapeout shuttle:

1. Give your design its own name. It has to start with `tt_um_`, and has to be the same in two places: `top_module` in [info.yaml](info.yaml) and the `module` line in [src/project.v](src/project.v). For example `tt_um_yourgithubname_name_invaders`.
2. Put your own title, author and description in [info.yaml](info.yaml), and describe what you changed in [docs/info.md](docs/info.md).
3. For a 3D view of your chip, turn on GitHub Pages: **Settings**, **Pages**, and choose **GitHub Actions** as the source. Until you do, the last step of the gds action (`viewer`) fails. The FPGA flasher doesn't mind that.
4. Check that the gds, docs and test actions are green, then submit your repo at [app.tinytapeout.com](https://app.tinytapeout.com). Submitting costs money, and this design needs four tiles, so check the price first.

An FPGA starts with everything at zero and a chip starts out random, so keep resetting every register you add.

## Testing on your own computer

With Icarus Verilog and Python installed:

```
cd test
pip install -r requirements.txt
make          # what GitHub runs
make strict   # also checks every rule of the game (takes a while)
```

`make strict` stops passing once you change how the game looks or plays. That's fine.

## AI Usage

This project uses AI heavily. Thomas McDonagh came up with the idea, chose what the game should do, including the shields, and approved the design. Claude (Opus 5.6) wrote the Verilog, the tests and the documentation, apart from the parts listed under Credits.

## Credits

- `gamepad_pmod.v` is by Pat Deegan of [Psychogenic Technologies](https://github.com/psychogenic/gamepad-pmod) (Apache 2.0), unchanged.
- The letters come from [font8x8](https://github.com/dhepper/font8x8) by Daniel Hepper, based on IBM's VGA fonts (public domain).
- `hvsync_generator.v` comes from the [Tiny Tapeout VGA Playground](https://github.com/TinyTapeout/vga-playground) (Apache 2.0), unchanged.
- The project layout is Tiny Tapeout's [Verilog template](https://github.com/TinyTapeout/ttsky-verilog-template) (Apache 2.0).
- The idea comes from Space Invaders (Taito, 1978). No code or graphics from it are used.

The rest was made for this project, as described under AI Usage. License: [Apache 2.0](LICENSE).
