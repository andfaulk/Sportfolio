# Sportfolio (working title)

One robot. Every sport. Eventually, alien curling.
A sports-themed incremental game for Steam, built in Godot 4.8.

## Run it

The Godot editor is in `tools/godot/` (downloaded, not committed).

- **Open in the editor:** run `tools/godot/Godot_v4.8-stable_win64.exe`, choose Import, and pick `project.godot`. Press F5 to play.
- **Play directly:** `tools/godot/Godot_v4.8-stable_win64.exe --path .`
- **Debug demo state** (mid-game, never saves): `... --path . -- demo` plus an optional `view=tree|cage|walk|vision|shop|panel|practice|stats|mail|pet|retire|golf|curling|devnote`. `view=fresh` starts a brand-new robot instead (also never saves); add `stage=N` to start at milestone N of the unlock path and `open=shop|panel` to open that screen. Add `autoswing` with `view=cage` to watch perfect swings, or `auto` with `view=walk` / `view=vision` to watch the robot play itself.

Controls: click an activity card in the lab to open its minigame. Gait Trainer: A/D (or arrows) to lean, Space to step. Vision Lab: track the target with the mouse. Batting Cage: Space or click to swing. Esc closes things. In debug builds, F1 leaves a dev note.

## Where things are

| Path | What |
| --- | --- |
| `Multisport Idle design doc.md` | The design doc (living) |
| `docs/research.md` | Research on Cookie Clicker, Melvor, IdleOn, TBH, Obelisk Miner, Moon Sweepers and the market |
| `docs/balance.md` | Formulas, sim results, balance to-dos |
| `assets/ASSET_LIST.md` | **Every image and sound to make**, with exact file names and sizes |
| `data/` | All game content as JSON (sports, venues, equipment, upgrades, Firmware Tree, achievements, ticker) |
| `tools/gen_legacy_tree.py` | Generates `data/legacy_tree.json`; edit the tree here |
| `scripts/core/` | Rules and save data (`game_state.gd`), walking physics (`walk_sim.gd`), data loading, number formatting, art lookup |
| `scripts/ui/` | Lab hub, the three minigames (walk, vision, batting cage), sport panel, shop, Firmware Tree view, robot art, feedback (`juice.gd`), theme |
| `scripts/dev/dev_notes.gd` | F1 dev-notes overlay (debug builds only) |
| `tests/balance_sim.gd` | Headless balance simulation |
| `tests/rules_check.gd` | Rule checks for the unlock path, cores and saves |
| `tests/walk_check.gd` | Proves movement upgrades make walking noticeably easier |

## Adding art and sound

Save a PNG as `assets/sprites/<key>.png`, or a sound as `assets/sfx/<key>.ogg`, using a key from `assets/ASSET_LIST.md`. Open the project in the editor once so Godot imports it. The placeholder is replaced automatically.

## Dev notes (F1) workflow

1. While playing a debug build, press **F1**. The game grabs a screenshot and opens a note box. Movement is paused.
2. Type what's wrong or what should change, then press **Enter**. Esc cancels.
3. The game writes `.devnotes/<timestamp>.png` and `.devnotes/<timestamp>.json`. The JSON holds your note, the scene, the open minigame, the robot's current thought, the selected tab, the open modal, a game state summary and recent engine errors.
4. Ask Claude Code to **"process the dev notes"**. Claude reads every note with `"status": "new"`, looks at its screenshot, fixes the issue, and sets the status to `"done"` with a short `"resolution"`.

`.devnotes/` is git-ignored. The overlay never loads in release exports (`OS.is_debug_build()`), and F1 is not in the input map.
