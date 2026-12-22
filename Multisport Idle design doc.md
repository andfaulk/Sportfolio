# Multisport Idle design doc

Dec 22, 2026 · @Andrew Faulk · working title in the build: **Sportfolio**

> Living document. Research behind these choices is in [docs/research.md](docs/research.md). Current balance numbers are in [docs/balance.md](docs/balance.md). Art and sound to-do list is in [assets/ASSET_LIST.md](assets/ASSET_LIST.md).

## Overview

Multisport Idle (working name) is a 2D incremental game about a robot athlete that starts out knowing nothing, not even how to walk. The robot's goal: become known and liked by everyone in the world, then the universe. You get there by mastering sports, starting with mainstream ones like baseball and ending with niche ones like curling and dressage, then alien sports.

**Target:** PC, sold on Steam. Premium, $4.99–$7.99, no microtransactions. Paid expansion later (alien sports), Melvor-style.

**Design pillars**

1. Collect resources and spend them on items and upgrades.
2. Convert resources into other resources to unlock more upgrades.
3. Progress through sports and venues to reach bigger resource pools.
4. Earn achievements and upgrades that make collecting faster. Achievements add income directly ("Hype").
5. Upgrade a sport's firmware to reset it with permanent boosts (prestige), spent on a branching **Firmware Tree**.
6. **Every interaction has feedback.** Every click, purchase, hit, unlock and denied action gets visible motion and a sound hook. Nothing feels abrupt or silent.

**Differentiators**

- Focus on one robot athlete you build and upgrade, not a team or franchise (competitor Sport Star is a team manager). Later: more robots and robot assistants.
- Sports get more niche as you progress, which drives the comedy and the store-page hook.
- A world-famous robot can end up in a backyard croquet game.
- Market gap (research): sports idlers on Steam are tiny single-sport games. No multi-sport single-athlete incremental exists, and none where you build the athlete.

## Theme: the robot athlete (Dec 22, 2026 retheme)

You play as a robot that is learning sports. It lives in a lab and learns through minigames: first walking, then seeing, then hitting (dev note, Dec 22, 2026: no inventor character; the robot is the player). The hook is the welcome line: "You know nothing about sports. Yet." The robot's thought bubble in the lab always says what it doesn't understand yet. Why: robot upgrades give room for many new upgrade types, and the theme supports more robots and robot assistants later. The game may be renamed.

| Old term | New term (player-facing) | Internal id (unchanged, for saves) |
| --- | --- | --- |
| The athlete | Your robot (the player character) | `player` |
| XP | Data bits (spendable; skill = bits learned in a sport) | `reps`, `data`, `data_lifetime` |
| Retire from a sport | Upgrade a sport's firmware (v1.0 → v2.0 …) | `retire`, `times_retired`, `retirements` |
| Specialize in a sport | Choose the new firmware's focus | `branches`, `open_branch` |
| Firmware Tree / Firmware points | Firmware Tree / Firmware points (FP) | `legacy_tree.json`, `legacy_points` |
| Gear | Robot parts | `equipment` |
| Practice slot | Processor core | `practice_slot`, `slot_assign` |
| Personal Trainer | Neural Net Upgrade | `trainer` |

Unchanged on purpose: the dog is still a real dog.

**Planned robot upgrade types (not built yet):**

- **Body slots:** chassis, battery, sensors, processor and arms, each with tiers, swappable per sport.
- **More robots:** a second robot practices or plays a different sport at the same time (a natural replacement for processor cores).
- **Robot assistants:** small helper bots: a ball-fetcher drone, a pitching bot, a hype bot that boosts fans.
- **Workbench:** a lab workbench could become where you build and customize robots.

## Progression: one thing at a time (Dec 22, 2026)

Direction from the owner: start slow and trickle-feed new options. Nothing is shown until it matters, and the next step is always obvious. A **Next goal** box at the top of the lab says what to do and what it unlocks. Each milestone opens one new thing, with a flash, a sound and a toast. Defined in `data/milestones.json`.

| # | Goal | Unlocks |
| --- | --- | --- |
| 0 | (start) | The Gait Trainer and a data-bits counter. Nothing else on screen but Stats. |
| 1 | Earn 10 bits | The Shop (Software tab, bits only) |
| 2 | Walk the whole course once | The Vision Lab |
| 3 | Vision level 5 | The Batting Cage (baseball) |
| 4 | Baseball skill 8 | Pickup games: the Sports panel |
| 5 | Win a game | Money, fans, robot parts, money upgrades, news ticker, the lab dog |
| 6 | Earn $300 | Venues (climbing), scout mail, popularity readout |
| 7 | Reach High School | New sports |
| 8 | Reach College in any sport | Firmware upgrades and the Firmware Tree |

Activities unlock one after another on purpose (trickle feed). To offer all three from the start, move `vision` and `batting` into an earlier milestone's `unlocks` in `data/milestones.json`.

Inside each screen, items also appear one at a time. Software: Learning Rate and Gyro Stabilizer → Leg Actuators → Balance Model; Wide-Angle Lens → Motion Prediction (with vision); Swing Model and Processor Core (with batting); Neural Net with games. Money upgrades have `needs` (e.g. the Charging Dock after the league). A sport's parts list shows its unlocked parts plus the next locked one. The Practice tab appears only when there's a choice (cores and two or more things to train). Text is kept short; details live in tooltips.

**Two materials, one per stage:** data bits (learning) buy Software; money (fame) buys hardware, the world and new sports. Fans and Firmware points come later.

## Core loop and currencies

Practice earns data bits, bits raise skill, skill wins fans, and fans pay money that buys more ways to practice.

1. **Practice** a sport to earn **data bits**. At first only by hand (each swing counts once; timing sets the bits). Later, idle on a processor core.
2. Bits learned in a sport raise its **Skill** (each level needs 15% more). Spending bits on Software never lowers skill.
3. Skill wins matches, which earn **Fans** and a small prize purse. At first you start each pickup game yourself; the Neighborhood League makes them play every 5 s on their own.
4. Fans spend money every second, which earns **Money**.
5. Money buys equipment, global upgrades, venue climbs and new sports.
6. Fame across all sports raises global **Popularity**, the win condition.
7. **Upgrade a sport's firmware** to earn **Firmware points**, spend them on the Firmware Tree, and choose the next firmware's focus.

| Currency | Scope | Earned by | Spent on |
| --- | --- | --- | --- |
| Data bits | Global wallet (+ per-sport skill) | Batting cage, press-E drills, processor cores | Software upgrades; skill sets win chance, fans per win, venue requirements |
| Fans (casual, diehard) | Per sport | Wins (losses give 15%) | Generate money and popularity |
| Money | Global | Fan spending, win purses | Equipment, upgrades, venues, new sports |
| Popularity | Global | Unique fans across sports | Goal meter, fame multiplier, celebrity bump |
| Firmware points | Global | Firmware upgrades | Firmware Tree nodes |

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
- Later sports climb faster through fame carryover and Firmware Tree boosts.
- Hands-on play happens mainly in the backyard. Higher venues are mostly idle simulation with a scoreboard.

## Firmware upgrades (prestige)

Firmware upgrades are per sport: flash new firmware for one sport to wipe the robot's progress in it and replay it faster with permanent boosts. Each upgrade bumps that sport's firmware version (v1.0 → v2.0). You can upgrade once a sport reaches **College**.

**On a firmware upgrade**

- That sport's skill, equipment and venue level reset (back to the backyard, or High School with the Varsity Boot Image node).
- Diehard fans stay, but they "sulk": their spending drops to 25% and recovers 1% per win.
- 75% of casual fans fade (Fan Retention Patch nodes reduce this).
- You earn **Firmware points**:
  - **From fans:** your lifetime total for a sport is floor(cbrt(lifetime fans in that sport ÷ 50)). Each upgrade pays only the part you haven't been paid yet. This is the Cookie Clicker rule: you need 8× the fans for 2× the points, so quick retire loops can't farm points.
  - **Venue bonus:** +3 for each venue higher than any earlier firmware upgrade in that sport (one-time milestone bounty).
- You **choose the new firmware's focus**: one sport whose Firmware Tree branch opens.

**Later option (not in v1):** a second prestige layer, "Next Generation," where your child takes over with an inherited legacy multiplier and every sport resets.

## Firmware Tree (branching upgrades)

A Path of Exile / Shelldivers-style passive tree you pan and zoom. Defined in `data/legacy_tree.json`, generated by `tools/gen_legacy_tree.py` (edit names, effects, costs and layout there).

**Shape**

- **Factory Settings hub** in the center (owned from the start), ringed by 6 global nodes: Quick Learner, Fame Engine, Crowd Magnet, Comfy Couch (offline time), Celebrity, Garage Sale Finds (cheaper sports).
- **One branch per sport** radiating outward. Each branch has a root node, then three paths:
  - **Training:** reps, then win chance, then a keystone (×2 reps, +5% win).
  - **Business:** income, then fans, then a keystone (×2 income, +50% fans).
  - **Boot (middle):** cheaper venue climbs, then fewer fans fading, then the Boot Image keystone (restart at High School).
- **Crossover keystones** sit between neighboring branches (Two-Sport Star, Country Club Curler, Seventh-Inning Sweep). They need **both** sports' branches open. This rewards specializing in several sports and is a natural place for future synergy ideas.

**Rules (tunable)**

| Rule | Current value | Where to change |
| --- | --- | --- |
| A node can be bought when | its branch is open, any `requires` branches are open, it links to a node you own, and you have the points | `GameState.node_state` |
| Branches open at start | Hub and your first sport (Baseball) | `GameState._init` |
| How branches open | A firmware upgrade in any sport lets you **choose one** locked sport branch to open | `BRANCH_PICKS_PER_RETIREMENT = 1` |
| Choice or several | **Forced choice: one branch per firmware upgrade.** You can't open two at once, and you can upgrade without opening one only after every branch is open | same constant; set to 2+ to allow more |
| Specializing in a sport you don't own | Unlocks that sport for free (with the celebrity bump) | `GameState.open_branch` |
| Node costs | 3–30 Firmware points; keystones are the expensive ones | `COST_MULT` in the generator (currently 2.5) |
| Respec | Not in v1 (decide later: free respec on firmware upgrade, or a paid respec) | — |

**Why a forced choice:** it makes each firmware upgrade a real decision ("Which sport do I become known for next?"). It also turns the tree into the place where you choose your sports, and it paces content: a new branch arrives about every retirement.

## Feedback and feel ("juice")

Design rule: every interaction or button click has visual feedback, and nothing feels abrupt or silent.

| Interaction | Feedback |
| --- | --- |
| Any button | Hover lift and sound; press pop and click |
| Denied click (locked, unaffordable, disabled) | Shake and a "deny" sound |
| Purchase | Button pop plus floating "+1 Lv  -$X" text; the item name pulses |
| Venue climb | Screen flash, green burst, sound; Pro and above also shake the world |
| Firmware upgrade | Gold flash, big "FIRMWARE UPDATED +N FP" text, burst, the Firmware Tree button pulses |
| Firmware Tree node | Node pop, particle burst, "-N FP" text; denied nodes wobble |
| Batting cage | Sounds for pitch, swing, hit and perfect hit; text pops; perfect hits shake the panel and burst; misses shake and play a sound |
| Matches | The match line flashes green or red, fans pulse, and a quiet sound plays |
| Toasts | Slide in, sound by type, fade out |
| Modals | Fade and scale in, sound; fade out on close |
| Money | The counter pulses on big jumps (scouts, pickups, offline) |

Sound hooks are wired everywhere. Drop files into `assets/sfx/` (keys listed in the asset list).

## Presentation and controls

The game is 2D. The home screen is the lab; every hands-on activity is a minigame.

- **The lab** (built): the robot stands on its charging pad with a thought bubble ("What is... a leg?"). Activity cards along the bottom open the minigames. A card appears with a NEW badge when it unlocks. Once you own processor cores, each card gets a core on/off switch. Click the robot for a beep and a hop.
- **Gait Trainer** (built, `walk_trainer.gd` + `walk_sim.gd`): side view, QWOP-lite. The robot is an inverted pendulum: it tips on its own, its motors jitter, and your lean (A/D) arrives late. Space takes a step, which kicks the body forward, so every step needs a counter-lean. Course: floor → balance beam → stairs, with checkpoints. Tip past the limit and you faceplant, then restart at the last checkpoint. Bits per step (0.4–0.8), +4 per checkpoint, +12 for the finish. Upgrades: Gyro Stabilizer (less pull and jitter, more damping), Leg Actuators (longer, quicker steps), Balance Model (self-righting, faster motors, tip further). `tests/walk_check.gd` proves the upgrades matter: a simulated player falls ~11 times and needs ~3 minutes at level 0, finishes in ~53 s at level 1 and ~12 s with no falls at level 5.
- **Vision Lab** (built, `vision_trainer.gd`): lock-on tracking through the robot's camera feed. A ball darts and jukes; the reticle follows the mouse with lag. Keep the target inside it for 0.9 s to lock (1.5 bits, more with a combo). Each lock makes the next target a little faster. Wide-Angle Lens: bigger reticle. Motion Prediction: slower targets plus a dotted path showing where they're heading. Vision levels also make the reticle quicker and widen the batting timing window (+1% per level, up to +30%). Alternatives we considered: a shell game, and pitch ID (call the pitch from the seam spin).
- **Sports panel** (dev note): hidden by default so the lab fills the screen, and absent until pickup games unlock. The Sports button in the top bar (or Tab) slides it in from the right; × , Tab or Esc hides it.
- **Hands-on first** (dev note): nothing progresses on its own at the start. Automation (league, processor cores, the dog) is bought in the Shop.
- **Batting cage** (built): seen from behind your robot at the plate, with the field and the pitching machine in view. A timing ring closes on the plate; press Space to tell the robot to swing as the pitch arrives. Every swing counts as one swing; timing sets the bits (perfect 4, great 2.5, good 1.5, foul 0.6, whiff 0.2). Swing Model widens the timing windows 12% per level. Hit balls fly away into the field. A combo raises bits (up to +100%) and pitch speed. Pitch types: fastball, heater, changeup, curveball.
- **No ball retrieval:** the pitching machine never runs out (the old ball bucket, pickups and Ball Retriever Dog were removed).
- **Shop** (built): every purchase lives on its own screen: upgrades, robot parts per sport, and new sports. A sport's card only appears in the lab once you buy it.
- **Putting green / curling sheet** (built as a click-to-drill card in the lab). Planned minigames: curling sweep meter, putting power meter, dressage rhythm pattern.
- **Talent scout letters** (built, our golden cookie; dev note: no strangers walking in): a letter arrives every 2–4 minutes and the Mail button flashes with a 90-second countdown. Open it and accept the offer for a sponsor deal (2 minutes of income), a viral highlight (×5 fans for 45 s) or a coaching tip (×4 XP for 45 s).
- **The dog** (built): a stray wanders into the lab with your first win. Click him to pet him. Hearts, a happy line, and the Who's a Good Boy achievement at 25 pets.
- **Practice tab** (built): one list of everything you can train (Mobility, Vision, sports); click a sport to turn auto-practice on or off. Each one uses a processor core, and its XP bar fills while it trains.
- **Level caps** (built): the Shop shows every capped item as "Lv 17 / 25". Robot parts unlock at a skill level in its sport and can't go above (skill − unlock skill + 1) levels, so one sport's money can't buy another sport's power. Hard caps rise from achievements (Dynasty: +5 win-chance parts; Household Name and Patch Tuesday: +2 Charging Dock each; Global Icon: +5 match-speed parts) Items with no cap show just "Lv 17".
- **Shop buy amounts:** x1, x5, x10, x100 or Max, on every tab.
- **Processor cores** let the robot practice several sports in parallel while idle. Start with none and buy up to 4.
- **News ticker** along the bottom carries the comedy.
- Comedy comes from the niche escalation, such as buying a backyard curling rink.

## Tech stack and data model

Built in **Godot 4.8** with GDScript, using Claude Code. Sports, venues, equipment, upgrades, the Firmware Tree, achievements and the ticker are all JSON in `data/`.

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
- **Firmware Tree node:** id, branch, sport scope, position, cost, effect, value, extra effects, links, required branches
- **SportProgress (save):** reps, venue, best venue, casual, diehard, diehard spend, equipment, career and lifetime fans, Firmware-point bookkeeping, times retired
- **Global state (save):** money, Firmware points, owned nodes, open branches, upgrades, processor cores, achievements, buffs, stats, save timestamp

## MVP scope

The first playable build proves the loop with three sports: Baseball (mainstream), Golf (popular) and Curling (ultra-niche).

- [x] Lab hub with three minigames (Gait Trainer, Vision Lab, Batting Cage)
- [x] Three sports (Baseball, Golf, Curling) defined as data
- [x] Skill, fans (casual and diehard), money and popularity working end to end
- [x] Venue climb from backyard to world stage for each sport
- [x] Money-gated unlock of new sports (plus free unlock through specialization)
- [x] Per-sport firmware upgrades with Firmware points and a branching Firmware Tree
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
- ~~How much casual fans fade on a firmware upgrade~~ → 75% (tunable, reduced by tree nodes)
- ~~How much diehard spending is cut on a firmware upgrade~~ → to 25%, recovering 1% per win
- Whether cross-training (skill in one sport boosting another) is in v1. Crossover tree nodes are the first step.
- Firmware Tree respec: never, free on a firmware upgrade, or paid?
- Exact pool sizes, spend rates and venue reach caps (first pass in docs/balance.md)
- Earth population cap (8B) and whether reaching it is a milestone before space unlocks
- Mobile port later, or PC only
- Desktop or taskbar "companion mode" (the strongest-selling idle sub-trend in research)
