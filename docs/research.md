# Incremental game research (Dec 22, 2026)

Research behind the Sportfolio design. Sales numbers are third-party estimates (Raijin, SteamSpy, AppMagic), not official.

## Reference games at a glance

| Game | Model / price | Steam reviews | Peak CCU | Why it works |
| --- | --- | --- | --- | --- |
| Cookie Clicker | $4.99 premium, free updates | ~90k, 96% | 67.9k | Humor, number-go-up, golden cookies, achievements feed production |
| Melvor Idle | $9.99 + 3 paid expansions | ~16k, 90% | 11.9k | RuneScape skilling, 1–99 curve, mastery, generous offline |
| Legends of IdleOn | F2P + gem shop | ~29.5k, 77% | 21.5k | Many characters idle in parallel, one new system per world |
| TBH: Task Bar Hero | F2P + DLC | ~45k, Mixed | 500k+ | Lives in the taskbar; hype from Steam Market (also its downfall) |
| Idle Obelisk Miner (Shminer wiki) | F2P mobile | n/a | n/a | Boss gates unlock worlds; automation as a reward |
| Moon Sweepers | Premium, co-op | ~5k, Mostly Pos. | ~83k | Toothbrush start, visible map fill, upgrade matrix, finite goal |
| Nodebuster / Gnorp / Tower Wizard | $3–$7 | 10–20k, 95–99% | small | Short (2–8 h), juicy, creator-driven sales |
| Rusty's Retirement / Bongo Cat | $6 / free | large | 20k / 211k | Desktop-strip companion idlers |

## Mechanics worth copying

**Cost scaling (Cookie Clicker).** Price = base × 1.15^owned. Tiers about 10× apart in cost. Tiered upgrades ×2 at ownership milestones (1/5/25/50/100).

**Leveling curve (Melvor).** XP grows about 10% per level, so "level 92 is half of 99". Every item also has its own mastery level with a pool that unlocks checkpoint bonuses at 10/25/50/95%. Depth without a reset.

**Prestige (Cookie Clicker).** Prestige = floor(cbrt(total baked / 1e12)). Each run must be ~8× bigger to double prestige. Each level is +1% CpS plus a spendable chip for a permanent tree (offline progress, starter kits, permanent upgrade slots). Show clearly what resets and what stays.

**Achievements as power (Cookie Clicker "Milk").** Each achievement +4% Milk, and kitten upgrades multiply by Milk. Collecting becomes production.

**Random attention reward (Golden Cookie).** Spawns every 5–15 min, stays 13 s: Frenzy ×7 for 77 s, Lucky lump sum, rare ×777 clicks. Upgrades raise frequency. Stacking buffs is the endgame skill.

**Daily real-time currency (Sugar Lumps).** Matures every 24 h regardless of prestige; levels buildings and unlocks minigames.

**Parallel idling (IdleOn).** Walking a character to a zone assigns it there; the roster *is* the parallel-idle system. AFK starts around 20% of active rate and rises to 60–85% via upgrades. Active-only bonuses keep hands-on play relevant.

**System pacing (IdleOn, Obelisk Miner).** A new system every few hours early, gated by short quests or boss gates. Each "world" adds 2–3 skills and a handful of systems.

**Collections with tiers (IdleOn cards and statues).** Unseen items 5× more likely to drop; star tiers at copy counts; gold/onyx/zenith tiers on the same collectible.

**Upgrade matrix (Moon Sweepers).** 28 nodes in 5 branches, multi-prerequisite nodes, visible tree.

**Offline.** Melvor's generous offline is praised, Cookie Clicker's 0% default is not. TBH caps at 8 h and ignores absences over 30 days (clock-tamper guard).

## What players complain about

- Slow early prestige (Obelisk Miner) and late-game grind (Cookie Clicker, Melvor).
- Needing outside calculators to understand formulas (IdleOn, Cookie Clicker). Show stat breakdowns in-game.
- Systems overload (IdleOn), active-only combat in an idle game (Melvor).
- Pay-to-win time skips (IdleOn 2025) and cash-out markets (TBH).

## Market

- 422 idle/incremental games released on Steam in 2026; 54 in one September week. The hook has to be instantly legible.
- Sports idlers on Steam are tiny single-sport releases (Idle Golf, Goal Idle, Idle Hoops) with no visible traction. **No multi-sport, single-athlete incremental exists.** The mainstream → curling → alien escalation is the hook.
- Winners: $3–$8 premium, 95%+ reviews, 2–12 h to "credits", driven by YouTube/TikTok creators. Desktop-companion idlers are the strongest-selling sub-trend.

## Decisions taken into the prototype

1. Premium price target $4.99–$7.99, no microtransactions; paid expansion later (alien sports) like Melvor.
2. First retirement should land at 20–40 minutes of play.
3. Achievements give a permanent income bonus (our "Milk": Hype).
4. Talent Scout random event = our golden cookie; uses the movable character (walk to them).
5. Practice slots = IdleOn's roster; you train several sports in parallel.
6. Offline progress 100% rate, capped (8 h base, upgradeable), with a "while you were away" summary and a 30-day guard.
7. Buy ×1 / ×10 / Max, big-number formatting, stats breakdowns in tooltips.
8. Sports-commentary news ticker for humor.

## Later ideas (not in the first build)

- Per-drill mastery (Melvor) inside each sport.
- Daily "Endorsement contract" streak (IdleOn Post Office) and a 24 h real-time currency (Sugar Lumps).
- Trading-card collection of rivals and legends with star tiers.
- Championship boss gates that unlock the next sport tier.
- Desktop/taskbar companion mode as a Steam selling point.
- Mascot pets as rare drops with small permanent buffs.
