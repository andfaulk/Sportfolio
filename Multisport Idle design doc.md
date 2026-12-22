# Multisport Idle design doc

Dec 22, 2026 · @Andrew Faulk · working title in the build: **Sportfolio**

> Living document. Research behind these choices is in [docs/research.md](docs/research.md). Current balance numbers are in [docs/balance.md](docs/balance.md). Art and sound to-do list is in [assets/ASSET_LIST.md](assets/ASSET_LIST.md).

## Overview

Multisport Idle (working name) is a 2D incremental game about one athlete trying to become known and liked by everyone in the world, then the universe. You get there by mastering sports, starting with mainstream ones like baseball and ending with niche ones like curling and dressage, then alien sports.

**Target:** PC, sold on Steam. Premium, $4.99–$7.99, no microtransactions. Paid expansion later (alien sports), Melvor-style.

**Design pillars**

1. Collect resources and spend them on items and upgrades.
2. Convert resources into other resources to unlock more upgrades.
3. Progress through sports and venues to reach bigger resource pools.
4. Earn achievements and upgrades that make collecting faster. Achievements add income directly ("Hype").
5. Retire to reset with permanent boosts (prestige), spent on a branching **Legacy Tree**.
6. **Every interaction has feedback.** Every click, purchase, hit, unlock and denied action gets visible motion and a sound hook. Nothing feels abrupt or silent.

**Differentiators**

- Focus on one individual athlete, not a team or franchise (competitor Sport Star is a team manager).
- Sports get more niche as you progress, which drives the comedy and the store-page hook.
- A world-famous athlete can end up in a backyard croquet game.
- Market gap (research): sports idlers on Steam are tiny single-sport games. No multi-sport single-athlete incremental exists.

## Core loop and currencies

Practice turns into skill, skill wins fans, and fans pay money that buys more ways to practice.

1. **Practice** a sport (by hand in the backyard, or idle in a practice slot) to earn reps.
2. Reps raise **Skill** in that sport (level curve: each level costs 15% more reps).
3. Skill wins matches (a match every 5 s per sport), which earn **Fans**.
4. Fans spend money every second, which earns **Money**.
5. Money buys equipment, global upgrades, venue climbs and new sports.
6. Fame across all sports raises global **Popularity**, the win condition.
7. **Retire** from a sport to earn **Legacy points**, spend them on the Legacy Tree, and choose a sport to specialize in.

| Currency | Scope | Earned by | Spent on |
| --- | --- | --- | --- |
| Reps / Skill | Per sport | Practice slots, batting cage, loose balls | Win chance, fans per win, venue requirements |
| Fans (casual, diehard) | Per sport | Wins (losses give 15%) | Generate money and popularity |
| Money | Global | Fan spending | Equipment, upgrades, venues, new sports |
| Popularity | Global | Unique fans across sports | Goal meter, fame multiplier, celebrity bump |
| Legacy points | Global | Retiring | Legacy Tree nodes |

Hype: every achievement gives +3% income in every sport (Cookie Clicker's "milk" idea).

## Fans and popularity

Each sport has its own fan pool, pools overlap, and popularity counts unique people who know you.

- **Casual fans** follow several sports, so pools overlap.
- **Diehard fans** follow only one sport and can only be won through it. Diehards spend 3× a casual fan. Reaching 100% popularity requires every sport.
- **Mainstream sports** have large pools with low spending per fan. **Niche sports** have small pools with high spending per fan.
- Each pool saturates (gains shrink as you approach the cap), so growth in one sport slows and pushes the player toward new sports.
- **Venue level caps reach:** the share of a sport's pool you can win depends on that sport's venue level.
- **Celebrity bump:** starting a new sport brings 2% of your unique fans as curious casual fans. Diehards ignore fame and must be earned.
- **Fame multiplier:** fans per win × (1 + 0.1 × log10(unique fans)).

**Popularity (unique casual fans)**, assuming sports are independent, where p is the share of each sport's casual audience won:

```latex
\text{Unique} = \text{Population} \times \left(1 - \prod_{s}(1 - p_s)\right)
```

Diehards add on top, since they belong to one pool only.

## Sport tiers

Sport tier sets pool size and spending per fan. New sports are gated by money (buy the backyard setup, such as a curling rink) **or** by specializing in them when you retire (free). Numbers in the MVP data are in bold. The others are still placeholders.

| Tier | Sports | Pool per sport | Spend per fan |
| --- | --- | --- | --- |
| 1 Mainstream | Soccer, Basketball, **Baseball** | **1B** | **$1** |
| 2 Popular | Football, Hockey, Tennis, **Golf** | **300M** | **$5** |
| 3 Global | Cricket, Volleyball, Track | 100M | $20 |
| 4 Niche | Bowling, Archery, Fencing, Lacrosse | 20M | $100 |
| 5 Ultra-niche | **Curling**, Croquet, Polo, Bobsled, Dressage | **2M** | **$1K** |
| 6 Orbital (alien) | Zero-G Curling, Asteroid Golf, Moon Polo | 500M | $5K |
| 7 Galactic (alien) | Gravball, Nebula Racing, Black Hole Darts | 10B | $50K |

Alien tiers bring back large pools and high spending, so the endgame feels like a power spike.

## Venue tiers

Venue level is a separate ladder from sport tier and is tracked per sport. Every sport starts at the backyard, so a superstar golfer can still be playing backyard croquet. Each climb needs a skill level **and** money.

| Level | Venue | Reach | Fans per win | Skill needed | Cost (× sport scale) |
| --- | --- | --- | --- | --- | --- |
| 1 | Backyard | 1% | 5 | 0 | free |
| 2 | High school | 5% | 20 | 12 | $500 |
| 3 | College | 15% | 100 | 26 | $50K |
| 4 | Pro | 40% | 450 | 44 | $60M |
| 5 | World stage | 100% | 2,000 | 68 | $200B |
| 6 | Orbital arena | Alien sports | — | — | — |

**Scope controls**

- Share venue art by sport family (ice sports share a rink, field sports share a field with different markings).
- Later sports climb faster through fame carryover and Legacy Tree boosts.
- Hands-on play happens mainly in the backyard. Higher venues are mostly idle simulation with a scoreboard.

## Retirement (prestige)

Retirement is per sport: retire from one sport to reset it and replay it faster with permanent boosts. You can retire once a sport reaches **College**.

**On retiring from a sport**

- That sport's skill, equipment and venue level reset (back to the backyard, or High School with the Varsity Letter node).
- Diehard fans stay, but they "sulk": their spending drops to 25% and recovers 1% per win.
- 75% of casual fans fade (Legacy Fans nodes reduce this).
- You earn **Legacy points**:
  - **From fans:** your lifetime total for a sport is floor(cbrt(lifetime fans in that sport ÷ 50)). Each retirement pays only the part you haven't been paid yet. This is the Cookie Clicker rule: you need 8× the fans for 2× the points, so quick retire loops can't farm points.
  - **Venue bonus:** +3 for each venue higher than you've ever retired from in that sport (one-time milestone bounty).
- You **choose a sport to specialize in** (see the Legacy Tree).

**Later option (not in v1):** a second prestige layer, "Next Generation," where your child takes over with an inherited legacy multiplier and every sport resets.

## Legacy Tree (branching upgrades)

A Path of Exile / Shelldivers-style passive tree you pan and zoom. Defined in `data/legacy_tree.json`, generated by `tools/gen_legacy_tree.py` (edit names, effects, costs and layout there).

**Shape**

- **Rookie hub** in the center (owned from the start), ringed by 6 global nodes: Quick Learner, Fame Engine, Crowd Magnet, Comfy Couch (offline time), Celebrity, Garage Sale Finds (cheaper sports).
- **One branch per sport** radiating outward. Each branch has a root node, then three paths:
  - **Training:** reps, then win chance, then a keystone (×2 reps, +5% win).
  - **Business:** income, then fans, then a keystone (×2 income, +50% fans).
  - **Legacy (middle):** cheaper venue climbs, then fewer fans fading, then the Varsity Letter keystone (restart at High School).
- **Crossover keystones** sit between neighboring branches (Two-Sport Star, Country Club Curler, Seventh-Inning Sweep). They need **both** sports' branches open. This rewards specializing in several sports and is a natural place for future synergy ideas.

**Rules (tunable)**

| Rule | Current value | Where to change |
| --- | --- | --- |
| A node can be bought when | its branch is open, any `requires` branches are open, it links to a node you own, and you have the points | `GameState.node_state` |
| Branches open at start | Hub and your first sport (Baseball) | `GameState._init` |
| How branches open | Retiring from any sport lets you **choose one** locked sport branch to open | `BRANCH_PICKS_PER_RETIREMENT = 1` |
| Choice or several | **Forced choice: one branch per retirement.** You can't open two at once, and you can retire without opening one only after every branch is open | same constant; set to 2+ to allow more |
| Specializing in a sport you don't own | Unlocks that sport for free (with the celebrity bump) | `GameState.open_branch` |
| Node costs | 3–30 Legacy points; keystones are the expensive ones | `COST_MULT` in the generator (currently 2.5) |
| Respec | Not in v1 (decide later: free respec on retirement, or a paid respec) | — |

**Why a forced choice:** it makes each retirement a real decision ("Which sport do I become known for next?"). It also turns the tree into the place where you choose your sports, and it paces content: a new branch arrives about every retirement.

## Feedback and feel ("juice")

Design rule: every interaction or button click has visual feedback, and nothing feels abrupt or silent.

| Interaction | Feedback |
| --- | --- |
| Any button | Hover lift and sound; press pop and click |
| Denied click (locked, unaffordable, disabled) | Shake and a "deny" sound |
| Purchase | Button pop plus floating "+1 Lv  -$X" text; the item name pulses |
| Venue climb | Screen flash, green burst, sound; Pro and above also shake the world |
| Retirement | Gold flash, big "+N Legacy" text, burst, the Legacy Tree button pulses |
| Legacy Tree node | Node pop, particle burst, "-N Legacy" text; denied nodes wobble |
| Batting cage | Sounds for pitch, swing, hit and perfect hit; text pops; perfect hits shake the panel and burst; misses shake and play a sound |
| Matches | The match line flashes green or red, fans pulse, and a quiet sound plays |
| Toasts | Slide in, sound by type, fade out |
| Modals | Fade and scale in, sound; fade out on close |
| Money | The counter pulses on big jumps (scouts, pickups, offline) |

Sound hooks are wired everywhere. Drop files into `assets/sfx/` (keys listed in the asset list).

## Presentation and controls

The game is 2D with a movable character, in the style of Legends of Idleon.

- The player walks around the backyard (WASD or arrow keys) and presses E at each sport's station.
- **Batting cage** (built): a timing minigame. The pitch travels to the plate, and you swing in the zone. Perfect swings are home runs. A combo raises reps (up to +100%) and pitch speed. Pitch types: fastball, heater, changeup.
- **Putting green / curling sheet** (built as simple press-E practice). Planned minigames: curling sweep meter, putting power meter, dressage rhythm pattern.
- **Collecting** (built): hits land as loose balls in the yard. Walk over them for reps and cash. The Ball Retriever Dog upgrade fetches them automatically.
- **Talent scouts** (built, our golden cookie): one wanders in every 2–4 minutes and stays 20 seconds. Walk into them for a sponsor deal (2 minutes of income), a viral highlight (×5 fans for 45 s) or a coaching tip (×4 reps for 45 s).
- **Practice slots** let the one athlete train several sports in parallel while idle. Start with 1 and buy up to 4.
- **News ticker** along the bottom carries the comedy.
- Comedy comes from the niche escalation, such as buying a backyard curling rink.

## Tech stack and data model

Built in **Godot 4.8** with GDScript, using Claude Code. Sports, venues, equipment, upgrades, the Legacy Tree, achievements and the ticker are all JSON in `data/`.

**Stack**

- Engine: Godot 4.8 (2D), GDScript, Compatibility renderer (web export friendly)
- Steam: GodotSteam plugin for achievements and cloud saves (not yet added)
- Testing: web export to itch.io before paying the $100 Steam Direct fee
- Saves: `user://save.json`, autosave every 30 s and on quit; offline progress up to 8 h (upgradeable), and absences over 30 days earn nothing (clock-tamper guard)
- Numbers: 64-bit floats with K/M/B/T… formatting, then scientific notation
- Headless balance sim: `tests/balance_sim.gd` (a greedy bot plays N hours and prints milestones)
- Dev notes: F1 in debug builds saves a screenshot plus JSON context to `.devnotes/` for Claude to process

**Data model**

- **Sport:** id, name, tier, family, pool, diehard share, spend per fan, unlock cost, fan gain, equipment and venue cost scale
- **Venue:** level, name, reach, fans per win, difficulty, skill needed, cost
- **Equipment / Upgrade:** id, cost (base × growth^level, or an explicit list), effect, value, max
- **Legacy Tree node:** id, branch, sport scope, position, cost, effect, value, extra effects, links, required branches
- **SportProgress (save):** reps, venue, best venue, casual, diehard, diehard spend, equipment, career and lifetime fans, Legacy bookkeeping, times retired
- **Global state (save):** money, Legacy points, owned nodes, open branches, upgrades, practice slots, achievements, buffs, stats, save timestamp

## MVP scope

The first playable build proves the loop with three sports: Baseball (mainstream), Golf (popular) and Curling (ultra-niche).

- [x] Backyard zone with a movable character and one hands-on mechanic (batting cage)
- [x] Three sports (Baseball, Golf, Curling) defined as data
- [x] Skill, fans (casual and diehard), money and popularity working end to end
- [x] Venue climb from backyard to world stage for each sport
- [x] Money-gated unlock of new sports (plus free unlock through specialization)
- [x] Per-sport retirement with Legacy points and a branching Legacy Tree
- [x] Idle progress and offline earnings
- [x] Save and load
- [x] Feedback on every interaction, with sound hooks
- [x] Achievements (22) feeding income
- [ ] Real art and sound (see the asset list)
- [ ] Web export to itch.io for playtesting
- [ ] GodotSteam: achievements and cloud saves
- [ ] Settings menu (volume, fullscreen), controller support

## Open questions

- Final game name ("Multisport Idle" is close to existing titles; build uses "Sportfolio")
- ~~Art style~~ → pixel art
- ~~How much casual fans fade on retirement~~ → 75% (tunable, reduced by tree nodes)
- ~~How much diehard spending is cut on retirement~~ → to 25%, recovering 1% per win
- Whether cross-training (skill in one sport boosting another) is in v1. Crossover tree nodes are the first step.
- Legacy Tree respec: never, free on retirement, or paid?
- Exact pool sizes, spend rates and venue reach caps (first pass in docs/balance.md)
- Earth population cap (8B) and whether reaching it is a milestone before space unlocks
- Mobile port later, or PC only
- Desktop or taskbar "companion mode" (the strongest-selling idle sub-trend in research)
