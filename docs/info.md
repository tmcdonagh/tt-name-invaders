## How it works

A Space Invaders game on a 640x480 VGA picture. The invaders are 32 letters that repeat a name.

There is no picture memory. The design works out every pixel while the monitor is drawing it. The same logic notices when a shot, bomb, letter, shield or ship are in the same pixel, and that is how hits are found. Everything moves once per picture, below the visible part.

The letters are constants, so only the letters in the name become logic.

## How to test

Give it a 25.175 MHz clock (25 MHz also works on most monitors), connect a VGA monitor and reset it. It plays itself and shows PRESS START.

Play with a gamepad, or with `ui[0]` left, `ui[1]` right, `ui[2]` fire and `ui[3]` start. Keep the switches for `ui[4]` to `ui[6]` off, because the gamepad uses those pins.

## External hardware

- [Tiny VGA Pmod](https://github.com/mole99/tiny-vga) on the output pins, and a VGA monitor
- Optional: [Gamepad Pmod](https://github.com/psychogenic/gamepad-pmod) on the input pins
