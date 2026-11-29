# One Up

A math toy made in Godot. You start in a dark void with a single `1` floating in the middle and a grid of dots slowly waving behind it. If you ever remove the last number, a new `1` pops up in the middle of your view. From there you drag numbers around, smash them together, pull them apart and line them up until they turn into answers.

There's no story and no score. You poke at math and watch what it does. A new canvas asks you to pick a preset, which decides what math is switched on. Counting gives you `+`, `−`, `=` and numbers up to 20, then Times, Fractions, Powers and Everything each add more, all the way to `i`, `e`, `sin` and `log`. You can change the preset or turn any operator on or off later in the settings.

The dark void and glowing numbers are a nod to Alan Becker's "Animation vs. Math".

## What you can do

- Pick `+`, drop a `3` onto a `4`, and you get `7`.
- Pick `×` and Shift-drag an `8`. It splits into `4 × 2`, and splitting the `4` gives `2 × 2 × 2`. A prime like `7` shakes its head and tells you why it can't split.
- Put `=` at the end of a row like `1 + 2 × 3` and a `7` appears after it.
- Fractions stay exact, so `1/3 + 1/6` gives `1/2`, and a typed `1.5` counts as `3/2`. Anything that can't stay exact, like `√2`, shows with `≈`.
- `e ^ (i × π) + 1` comes out as a clean `0`.

Your cursor is the operator you picked, so scrolling turns it from `+` into `×` and back. Numbers from 1 to 10 pulse their own value (a `3` beats three times, then rests), so you can count along.

## Download

Grab the Linux or Windows file from the [latest release](https://github.com/RomanticTinkerer/OneUp/releases/latest). Each one is a single file, so there's nothing to install. Both are for 64-bit Intel and AMD computers. On Linux, run `chmod +x OneUp-v1.0-linux.x86_64` first. Windows may warn you because the `.exe` isn't signed: click "More info", then "Run anyway".

## Run it from source

You need Godot 4.7 or newer.

```
godot --path .
```

Or open the folder in the Godot editor and press F5.

Each canvas saves itself every 60 seconds and whenever you pause or quit. On Linux the saves live in `~/.local/share/godot/app_userdata/One Up/saves/`.

## Controls

| Input | Does |
|---|---|
| Drag a number | move it |
| Drop a number onto another | merge them with the current operator |
| Shift + drag a number | pull it apart (`8` → `4 × 2` → `2 × 2 × 2`) |
| Ctrl + drag | copy |
| Double-click a number | copy it (except with a one-number operator picked) |
| Click a number with a one-number operator picked (`√`, `\|x\|`, `!`, `%`, `sin`, `cos`, `tan`, `log`, `ln`) | apply it to that number (`-3` → `3` with `\|x\|`) |
| Scroll wheel | pick an operator |
| Click empty space | place the operator |
| E, or just start typing a number | open the number entry at the cursor (Enter or a click on empty space adds, Esc cancels) |
| Type `pi`, `tau`, `phi` or `e` in the entry | it turns into `π`, `τ`, `φ` or `e` as you type (`τ` and `φ` come with `π`'s switch) |
| Type a number, then click a number | apply the current operator to it |
| Ctrl + Z | undo |
| Ctrl + Shift + Z, or Ctrl + Y | redo |
| Right click or Delete | remove |
| Drag empty space, right/middle drag, or WASD | pan |
| Ctrl + scroll (or `+` to zoom in) | zoom |
| Esc | pause, settings, save |
| F11 or Alt+Enter | toggle fullscreen |

A dim line in the bottom-left corner shows what you can do right now.

## Build

With Godot's export templates installed:

```
mkdir -p build
godot --headless --path . --export-release Linux
godot --headless --path . --export-release Windows
```

## Checks

Each one prints `all good`, or exits with an error and names the case that failed.

```
godot --headless --path . --script res://tests/check.gd          # math
godot --headless --path . --script res://tests/check_save.gd     # saves
godot --headless --path . --script res://tests/check_flow.gd     # menus
godot --headless --path . --script res://tests/check_sandbox.gd  # mouse and keyboard on the canvas
```

The design notes are in [PLAN.md](PLAN.md). Text is set in Liberation Serif, bundled under the SIL Open Font License ([fonts/LICENSE.txt](fonts/LICENSE.txt)).

How it's made: I write long, detailed prompts describing what to build, Claude writes most of the code from them, and I review, test and ship it.
