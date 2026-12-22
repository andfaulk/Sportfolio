# Sportfolio (working title)

One athlete. Every sport. Eventually, alien curling.
A sports-themed incremental game for Steam, built in Godot 4.8.

## Run it

The Godot editor is in `tools/godot/` (downloaded, not committed).

- **Open in the editor:** run `tools/godot/Godot_v4.8-stable_win64.exe`, choose Import, and pick `project.godot`. Press F5 to play.
- **Play directly:** `tools/godot/Godot_v4.8-stable_win64.exe --path .`
- **Debug demo state** (mid-game, never saves): `... --path . -- demo` plus an optional `view=tree|cage|retire|golf|curling|devnote`

Controls: WASD or arrows to walk, E to use a station, Space or click to swing in the batting cage, Esc to close things. In debug builds, F1 leaves a dev note.

## Where things are

| Path | What |
| --- | --- |
| `Multisport Idle design doc.md` | The design doc (living) |
| `docs/research.md` | Research on Cookie Clicker, Melvor, IdleOn, TBH, Obelisk Miner, Moon Sweepers and the market |
| `docs/balance.md` | Formulas, sim results, balance to-dos |
| `assets/ASSET_LIST.md` | **Every image and sound to make**, with exact file names and sizes |
| `data/` | All game content as JSON (sports, venues, equipment, upgrades, Legacy Tree, achievements, ticker) |
| `tools/gen_legacy_tree.py` | Generates `data/legacy_tree.json`; edit the tree here |
| `scripts/core/` | Rules and save data (`game_state.gd`), data loading, number formatting, art lookup |
| `scripts/world/` | Backyard, player, loose balls, scout, dog |
| `scripts/ui/` | Sport panel, batting cage, Legacy Tree view, feedback (`juice.gd`), theme |
| `scripts/dev/dev_notes.gd` | F1 dev-notes overlay (debug builds only) |
| `tests/balance_sim.gd` | Headless balance simulation |

## Adding art and sound

Save a PNG as `assets/sprites/<key>.png`, or a sound as `assets/sfx/<key>.ogg`, using a key from `assets/ASSET_LIST.md`. Open the project in the editor once so Godot imports it. The placeholder is replaced automatically.

## Dev notes (F1) workflow

1. While playing a debug build, press **F1**. The game grabs a screenshot and opens a note box. Movement is paused.
2. Type what's wrong or what should change, then press **Enter**. Esc cancels.
3. The game writes `.devnotes/<timestamp>.png` and `.devnotes/<timestamp>.json`. The JSON holds your note, the scene, the player position, the nearby station, the selected tab, the open modal, a game state summary and recent engine errors.
4. Ask Claude Code to **"process the dev notes"**. Claude reads every note with `"status": "new"`, looks at its screenshot, fixes the issue, and sets the status to `"done"` with a short `"resolution"`.

`.devnotes/` is git-ignored. The overlay never loads in release exports (`OS.is_debug_build()`), and F1 is not in the input map.
