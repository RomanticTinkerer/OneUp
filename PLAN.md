# One Up: plan

Working title. A math toy in Godot. You stare into a dark, endless void with small dots drifting behind it. A single `1` floats in the middle, and whenever no number is left, a new one appears mid-view. You are the mouse: you poke numbers, smash them together, pull them apart and line them up until they turn into answers.

There's no plot. You interact with math and see what it does. The mood is inspired by Alan Becker's "Animation vs. Math" (dark void, glowing numbers, math as something you physically grab), but the art and names are our own and nothing is copied from the video.

You pick a preset when you start, and it switches on that math. You can change any of that later in the settings.

Engine: Godot 4.7.2 (already at `~/.local/bin/godot`), GDScript, no addons.

## Modes

- **Freeplay** (building this first). Pure sandbox. Spawn anything, any time.
- **Second mode** (later). Not decided yet. Gets planned once freeplay feels good.

## First launch: pick your math

New save → a friendly screen with one big button per preset, each showing its signs. Counting has the focus. The preset decides which operators are switched on. Presets are named after the math, and each one adds to the one before.

| Preset | Switched on |
|---|---|
| Counting | `+ − =`, numbers up to 20, hovering a number shows it as dots (●●●) for anyone who can't read digits yet |
| Times | adds `×`, numbers up to 1000 |
| Fractions | adds `÷ ( )`, fractions, negatives, no number limit |
| Powers | adds `^ √ %`, decimals, `π` |
| Everything | adds `i`, `e`, `! |x|`, `sin cos tan`, `log ln` |

The preset and the switched-on operators live in the save, not globally. So two people on one computer can each have their own canvas with their own math.

**Settings** (any time): shows the canvas's preset with a Change button, plus advanced toggles, one per operator or function, grouped like the table. Changing the preset resets the toggles to it (it asks first). Ticking things by hand never changes the saved preset. While the toggles differ from it, it shows as "Custom" and keeps that preset's number limit.

**Global settings** (shared by every save): glyph size, fractions or decimals, sound, reduce motion, use the normal system cursor.

## The look (2.5D)

- 2D scene, side-on, like looking at a frame of the animation.
- Background: near-black void with two or three layers of small dots at different depths. Pan and the far dots move slower than the near ones, so it feels deep. One shader does all of it, so it's infinite and needs no textures.
- Glyphs: white, softly glowing, big and readable.

## Feel: numbers are alive

- **Pulse.** Every glyph breathes a little (scale and glow). Numbers from 1 to 10 pulse their own value: a `3` goes beat, beat, beat, rest. So you can count along. Bigger numbers just breathe slowly. Each glyph starts at a random phase so the screen doesn't throb in sync.
- **Reacts to the cursor.** Get close and a glyph leans toward the cursor and glows brighter. Hover it and it grows a bit.
- **Bouncy cursor.** We hide the system cursor and draw our own: the current operator sign (`+`, `×`, `√`...) is the cursor. It chases the real mouse on a spring. Swing it fast into a glyph without grabbing and they bump. The cursor bounces back a little and springs home. The glyph squashes but stays put.
- **Pop and shake.** New glyphs pop in. Anything that doesn't work (`÷ 0`, splitting a prime) makes the glyph shake its head with a short hint.
- **Reduce motion** in settings turns off pulse, lean and bounce. **Use system cursor** brings the normal pointer back. These stay for accessibility.

## Controls

| Input | Does |
|---|---|
| Left drag a glyph | move it |
| Drop a number onto another number | merge them (see below) |
| Shift + drag a number | pull it apart into a form (see below) |
| Ctrl + drag | copy it |
| Double-click a number | copy it, just below and to the right (except with a one-number operator picked) |
| Left click a number with a one-number operator picked (`√`, `\|x\|`, `!`, `%`, `sin`, `cos`, `tan`, `log`, `ln`) | apply it to that number in one undo step. Hovering previews it. Dragging one number onto another doesn't merge them with it |
| Scroll wheel | cycle the current operator (only switched-on ones). The cursor turns into that sign |
| Left click empty space | drop the current operator there |
| E, or just start typing | open the number entry at the cursor (`-`, `.` and `/` allowed). Enter spawns it there (a click on empty space spawns it at the click), Backspace edits, Esc cancels. If the preset has a biggest number, anything past it shakes with a hint |
| Type `pi`, `tau`, `phi` or `e` in the entry | the name turns into `π`, `τ`, `φ` or `e` right away. Only a constant on its own works. `π`, `τ`, `φ` need `π` switched on, `e` needs `e` |
| Type a number, then click a number | apply the current operator to it |
| Ctrl + Z | undo the last canvas change (up to 100, not saved to disk, the camera isn't included) |
| Ctrl + Shift + Z, or Ctrl + Y | redo |
| Right click a glyph, or Delete | remove it |
| Drag empty space, right/middle drag, or WASD | pan |
| Ctrl + scroll (or `+` to zoom in) | zoom |
| Esc | pause: save, settings, quit to title |
| F11 or Alt+Enter | toggle fullscreen |

A dim line of hints sits bottom-left and changes with what you're doing: idle, hovering a number, dragging, or typing a number. It doesn't block clicks and hides while paused.

## Forms: Shift + drag pulls a number apart

Shift-drag a number and it splits into a small row using the current operator. You're holding the piece you pulled out, and it snaps back into the row if you drop it close.

| Current operator | Split | Example |
|---|---|---|
| `×` | smallest prime factor comes out | `8` → `4 × 2`, then shift-drag the `4` → `2 × 2 × 2` |
| `+` | a 1 comes out | `3` → `2 + 1` → `1 + 1 + 1` |
| `−` | `n` → `(n+1) − 1` | `5` → `6 − 1` |
| `÷` | fractions open up, whole numbers double | `1/2` → `1 ÷ 2`, `3` → `6 ÷ 2` |
| `^` | perfect powers only | `8` → `2 ^ 3` |
| `√` | `n` → `√(n²)` | `3` → `√9` |

If there's no split (a prime under `×`, a 1 under `+`, `7` under `^`), the glyph shakes and says why: "7 is prime, it can't be split with ×". Splitting a prime all the way down is how you find prime factors on your own.

## Merging: drop one number onto another

While you hold a number over another one, a faint preview shows what you'll get (`2 × 2 = 4`). Let go and they squish together into the answer.

- If the two are neighbors in a row (like after a split), they merge with the operator between them. So `2 × 2 × 2` → drop the last `2` on the middle one → `2 × 4` → `8`. Splitting and merging always undo each other.
- Otherwise they merge with the current wheel operator. Pick `+`, drop `3` onto `4`, get `7`.

## Rows and `=`

Glyphs side by side on one line snap into a row. Put `=` at the right end and the answer appears after it: `1 + 1 =` becomes `1 + 1 = 2`. The equation stays on screen. Drag the answer away to use it. A row that doesn't make sense (`1 + =`) shakes the `=` with a hint.

So you can just smash numbers together, or build long expressions with precedence and parentheses.

## Numbers stay exact when they can

You should see `1/3`, never `0.3333`. But we're not building a full computer algebra system, so:

- **Exact:** whole numbers and fractions (two ints, always reduced), and complex numbers made of those (`2 + 3i`).
- **Approximate:** anything that can't be exact (`√2`, `sin 1`, `2π`) becomes a float and shows with `≈`, like `≈1.41421`.
- **Snap:** a float within 1e-9 of a whole number snaps back to exact. That's how `e^(iπ) + 1` comes out as a clean `0`.
- **Too big:** past 64-bit range, switch to `≈` scientific notation instead of overflowing.
- Precedence and parentheses come from a small shunting-yard parser over the row's tokens. We skip Godot's `Expression` class because it does int or float math only, so `1/3` would come out as `0`.

## Saves

- Title screen: New (asks for a preset, then a name), Load, Rename, Delete. Each save shows its name, preset (or Custom) and when it was last changed.
- A save is one canvas: the preset, the switched-on operators, every glyph (text and position) and the camera.
- One JSON file per save in `user://saves/` (on Linux: `~/.local/share/godot/app_userdata/One Up/saves/`). Global settings go in `user://settings.cfg` via Godot's `ConfigFile`.
- Autosave every 60 s, on pause and on quit.
- No lost work: write `name.json.tmp`, rename it over `name.json`, keep the old one as `name.json.bak`. A broken file on load falls back to the `.bak`.
- Every file has a `version` field so later changes can migrate old saves. It's 2 now. Version 1 files are converted to a preset on load, and their operators are kept.

## Files

```
oneup/
  project.godot
  main.tscn, main.gd        camera, input, spawning, operator wheel, rows, merge/split wiring
  dots.gdshader             the void with parallax dots
  glyph.tscn, glyph.gd      one glyph: pulse, lean, hover, squash
  cursor.gd                 the springy cursor and bumping
  math.gd                   values, row evaluator, split, merge, presets
  settings.gd               autoload: global settings (ConfigFile)
  save.gd                   autoload: list, load, save, rename, delete
  ui/title.tscn             saves list
  ui/preset.tscn            preset picker
  ui/settings.tscn          global settings + advanced operator toggles
  ui/hud.tscn               current operator by the cursor, merge preview, hints
  tests/check.gd            headless self-check
  README.md
```

Check: `godot --headless --path . --script res://tests/check.gd` runs the math cases and a save round trip, and exits non-zero on failure. Math cases: `1+1=2`, `1/3+1/6=1/2`, `2+3×4=14`, `√4=2`, `√2≈1.41421`, `i×i=-1`, `e^(iπ)+1=0`, divide by zero, overflow, plus splits (`8` under `×` → `4 × 2`, `7` under `×` fails) and split-then-merge giving back the start.

## Contracts between the pieces

Glyphs carry plain text, so display, math and saves all speak the same language.

- `Math.eval_row(tokens: Array[String]) -> Dictionary` returns `{ok: true, text: "1/2"}` or `{ok: false, error: "can't divide by 0"}`. Tokens look like `"12"`, `"-1/2"`, `"+"`, `"√"`, `"("`, `"π"`, `"2+3i"`, `"≈1.41421"`.
- `Math.split(text, op) -> Dictionary` returns `{ok: true, tokens: ["4", "×", "2"]}` or `{ok: false, error: "7 is prime"}`.
- `Math.merge(a, op, b)` is `eval_row([a, op, b])`.
- `Math.OPERATORS`: list of `{id, label, preset}`. `Math.PRESETS`: list of `{id, name, ops, max_number}`. `Math.preset(id)` returns one, `Math.preset_label(id, ops)` returns its name or `Custom`.
- `Settings.get(key)`, `Settings.set(key, value)`, signal `changed`.
- `Save.list()`, `Save.load(id)`, `Save.save(id, data)`, `Save.rename(id, new_name)`, `Save.delete(id)`. Data is `{version, name, updated, preset, ops: [...], camera: {x, y, zoom}, glyphs: [{text, x, y}]}`.

## Milestones

Each one ends with something you can open and play with.

- **M0 Void.** Project, dot shader with parallax, camera pan and zoom, the lone `1`.
- **M1 Sandbox.** Drag, copy, spawn by typing, delete, scroll-wheel operators, merging with preview, rows and `=`, with `+ − × ÷` and fractions.
- **M2 Alive.** Pulse, lean and hover, the bouncy cursor, pop and shake, Shift-drag forms.
- **M3 Saves and presets.** Title screen, preset picker, save slots, autosave, safe writes, settings and advanced toggles.
- **M4 The rest of the math.** `^ √ ( ) % ! |x|`, `π e i`, trig, logs, `≈` values, the dots view for Counting.
- **M5 Polish.** Glow tuning, sounds, undo (Ctrl+Z), big-glyph mode.
- **Later.** The second mode, touch and tablet support, web export (handy for schools).

## How the work gets split

Three pieces with no shared files, one worker each:

1. `math.gd` + `tests/check.gd` (pure logic, easiest to verify)
2. `main`, `dots.gdshader`, `glyph`, `cursor.gd`, `ui/hud` (the sandbox and its feel)
3. `save.gd`, `settings.gd`, `ui/title`, `ui/preset`, `ui/settings` (menus and storage)

I `git init` here first so each piece lands as its own small commit, then build, run the check and play it before anything is committed.
