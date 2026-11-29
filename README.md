# One Up

A math toy made in Godot. You look into a dark void with a single `1` floating in it. Then you drag numbers around, smash them together, pull them apart and line them up until they turn into answers.

There's no story. You play with math and see what it does. It's meant for ages 3 to 16+: you tell it your age when you start a new canvas, and it switches on the math that fits. You can change any of that in the settings.

## Run it

You need Godot 4.7 or newer.

```
godot --path .
```

Or open the folder in the Godot editor and press F5.

## Controls

| Input | Does |
|---|---|
| Drag a number | move it |
| Drop a number onto another | merge them with the current operator |
| Shift + drag a number | pull it apart (`8` → `4 × 2` → `2 × 2 × 2`) |
| Ctrl + drag | copy |
| Scroll wheel | pick an operator |
| Click empty space | place the operator |
| E, or just start typing a number | open the number entry at the cursor (Enter adds, Esc cancels) |
| Ctrl + Z | undo |
| Ctrl + Shift + Z, or Ctrl + Y | redo |
| Right click or Delete | remove |
| Right/middle drag, or WASD | pan |
| Ctrl + scroll, or `+` / `-` | zoom |
| Esc | pause, settings, save |

A small line in the bottom-left corner shows what you can do right now. Put `=` at the end of a row and the answer shows up after it.

## Checks

```
godot --headless --path . --script res://tests/check.gd
godot --headless --path . --script res://tests/check_save.gd
```

The full design lives in [PLAN.md](PLAN.md).

How it's made: I write long, detailed prompts describing what to build, Claude writes most of the code from them, and I review, test and ship it.
