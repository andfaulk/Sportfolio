# Balance notes

Knobs live in three places:

- `scripts/core/game_state.gd`: the constants block at the top (spend rate, skill curve, match time, firmware-upgrade and Firmware-point formulas)
- `data/*.json`: sports, venues, equipment, upgrades, achievements
- `tools/gen_legacy_tree.py`: tree node costs (`COST_MULT`) and effects; rerun it to rewrite `data/legacy_tree.json`

## Formulas

| Thing | Formula |
| --- | --- |
| Item cost | base × sport cost scale × growth^level (growth 1.15–1.9) |
| Skill level from XP | XP(L) = 60 × (1.15^L − 1) |
| Cage swing XP | 1 swing each; timing sets XP: perfect 4, great 2.5, good 1.5, foul 0.6, whiff 0.2 (× combo, × XP multipliers) |
| Win purse | fans per win × spend per fan × money multipliers, paid on each win |
| Win chance | 0.5 + 0.03 × (skill − venue difficulty) + bonuses, clamped to 5–95% |
| Fans per win | venue fans × sport fan gain × fan multipliers × (1 + 0.01 × skill) |
| Fan gain per win | fans per win × (1 − fans ÷ cap); diehards get 8% of that against their own cap |
| Income per second | (casual + 3 × diehard × sulk) × spend per fan × 0.005 × money multipliers |
| Firmware points | floor(cbrt(lifetime fans ÷ 50)) − already paid, + 3 per venue above your best firmware upgrade |

## Early game: hands-on first, one unlock at a time

Nothing runs on its own at the start (dev note, Dec 22, 2026). Minigames earn data bits; the unlock path is in `data/milestones.json` (10 bits → Shop, first finished walk → Vision Lab, Vision 5 → Batting Cage, baseball skill 8 → games, first win → money and the dog, $300 → venues and mail, High School → new sports, College → firmware). Software costs bits: Learning Rate (8, ×1.5, +25% hands-on bits), Gyro Stabilizer (6, ×1.9, max 5) → Leg Actuators (15) → Balance Model (30), Wide-Angle Lens (25) → Motion Prediction (45), Swing Model (120, ×2.5, max 5), Processor Core (150 / 2,500 / 80K / 2.5M bits, with batting), Neural Net (400, ×1.6). Money automation: Neighborhood League ($300). Starting money is $0. The pitching machine never runs out of balls.

Walking physics are tuned with `tests/walk_check.gd` (a simulated player reacting 0.22 s late). Movement upgrades at level 0 / 1 / 3 / 5: about 11 / 0.3 / 0 / 0 falls a run and 182 / 53 / 22 / 12 s to finish.

Robot parts are skill-gated: each item has an `unlock_skill` (0, 2, 5, 8, 12, 18 by slot), and you can own at most (skill − unlock_skill + 1) levels. This stops a rich sport from buying a new sport's gear outright (dev note, Dec 22, 2026). The greedy bot already bought cheapest-first, so its pacing barely changed.

## Headless sim (greedy bot)

Until it owns automation the bot plays by hand for its first `active_min` minutes (default 60). It walks the course (time per course from `walk_check.gd` by upgrade level) until it finishes once, tracks targets (a lock every 2.6 s, faster with lens and prediction) until batting opens, then swings every 1.7 s at average quality 1.9 (times the timing bonus, capped at 1.3). When baseball has a core it trains vision instead. It starts a pickup game 1.5 s after the last one ends.

Run:

```
tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/balance_sim.gd -- hours=6 retire=1
```

Latest run (Dec 22, 2026, after the lab and minigames rework):

| Milestone | Time |
| --- | --- |
| Shop unlocked (10 bits) | 1 min 11 s (the sim is slow here; by hand it's ~30 s of steps) |
| Vision Lab (first full walk) | 3 min |
| Batting Cage (Vision 5) | 3 min 48 s |
| Pickup games (skill 8) | 4 min 51 s |
| Money (first win) | 4 min 56 s |
| Venues and mail ($300) | 7 min 36 s |
| First Processor Core | 12 min |
| High School (baseball) | 15 min |
| Neighborhood League bought | 16 min |
| Golf unlocked (bought) | 27 min |
| First firmware upgrade (College) | 35 min |
| Pro (baseball) | ~53 min |
| World Stage (baseball) | ~2 h 15 min |
| Firmware Tree complete (40 nodes) | ~5 h |
| Plateau (all pools near cap) | ~4–6 h |

Targets from research: first prestige at 20–40 minutes ✓. Our 3-sport MVP takes 2–8 hours to "credits" ✓; the full game should reach 6–12 hours to credits and 15–25 hours to 100% achievements.

## Known balance issues to look at

- Curling's income is about equal to baseball's at the cap. The design wants niche sports to feel like a power spike per fan. Consider spend 2,000 or higher diehard share.
- Data bits pile up unspent after ~30 minutes (432K at 45 min). Software needs more late items (a good home for new robot upgrade types).
- The walk and vision models in the sim are guesses from `walk_check.gd` and a fixed lock rate. Playtest both: if the first walk takes much longer than ~3 minutes, soften the base course in `walk_sim.gd` (gravity, beam noise).
- The bot's swing quality (1.9 average) is a guess. Playtest the cage: a skilled player gets close to 4 per swing, which would roughly halve the time to High School.
- After the first firmware upgrade the mid game still snowballs fast (College to Pro in about 20 minutes). If the later venues should also "take a bit of time", raise Pro and World Stage costs next.
- The sim upgrades firmware whenever the next venue is more than 20 minutes away. Real players may upgrade later and get bigger payouts. Check that waiting longer feels rewarded.
- Equipment for niche sports is costly (cost scale 4,000). Check that curling still feels worth buying parts for.
