# Balance notes

Knobs live in three places:

- `scripts/core/game_state.gd`: the constants block at the top (spend rate, skill curve, match time, retirement and Legacy formulas)
- `data/*.json`: sports, venues, equipment, upgrades, achievements
- `tools/gen_legacy_tree.py`: tree node costs (`COST_MULT`) and effects; rerun it to rewrite `data/legacy_tree.json`

## Formulas

| Thing | Formula |
| --- | --- |
| Item cost | base × sport cost scale × growth^level (growth 1.15–1.9) |
| Skill level from reps | reps(L) = 20 × (1.15^L − 1) |
| Win chance | 0.5 + 0.03 × (skill − venue difficulty) + bonuses, clamped to 5–95% |
| Fans per win | venue fans × sport fan gain × fan multipliers × (1 + 0.01 × skill) |
| Fan gain per win | fans per win × (1 − fans ÷ cap); diehards get 8% of that against their own cap |
| Income per second | (casual + 3 × diehard × sulk) × spend per fan × 0.005 × money multipliers |
| Legacy points | floor(cbrt(lifetime fans ÷ 50)) − already paid, + 3 per venue above your best retirement |

## Headless sim (greedy bot, no hands-on play)

Run:

```
tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/balance_sim.gd -- hours=6 retire=1
```

Latest run (Dec 22, 2026):

| Milestone | Time |
| --- | --- |
| High School (baseball) | 7 min |
| Golf unlocked (bought) | 23 min |
| First retirement (College), golf branch opened | 29 min |
| Curling unlocked free by specializing | 43 min |
| Pro (baseball) | ~1 h |
| World Stage (baseball) | ~2 h 20 min |
| Legacy Tree complete (40 nodes) | ~5 h |
| Plateau (all pools near cap) | ~4–6 h |

Targets from research: first prestige at 20–40 minutes ✓. Our 3-sport MVP takes 2–8 hours to "credits" ✓; the full game should reach 6–12 hours to credits and 15–25 hours to 100% achievements.

## Known balance issues to look at

- Curling's income is about equal to baseball's at the cap. The design wants niche sports to feel like a power spike per fan. Consider spend 2,000 or higher diehard share.
- A human playing the batting cage and chasing scouts will be noticeably faster than the bot. Playtest and adjust early venue costs.
- The bot retires whenever the next venue is more than 20 minutes away. Real players may retire later and get bigger payouts. Check that waiting longer feels rewarded.
- Equipment for niche sports is costly (cost scale 4,000). Check that curling still feels worth buying gear for.
