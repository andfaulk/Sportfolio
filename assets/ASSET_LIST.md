# Asset bookmark list

Every image and sound the game looks for. **Drop a file with the exact name into the folder and it replaces the placeholder automatically.** No code changes needed. Open the project in Godot once after adding files so it imports them.

- Images: `assets/sprites/<key>.png` (PNG with transparency; `.webp` also works)
- Sounds: `assets/sfx/<key>.ogg` (`.wav` and `.mp3` also work)

**Style target:** pixel art. World sprites are drawn at 1× and shown at 2× (camera zoom), with nearest-neighbor filtering. Keep a consistent palette and a 1px dark outline on characters and props. Sizes below are the 1× art size; other sizes are stretched to fit.

Status legend: ⬜ needed · 🟨 placeholder in code · ✅ done

## 1. World: backyard (MVP, highest priority)

| Status | Key | Size (px) | What it is |
| --- | --- | --- | --- |
| 🟨 | `bg_backyard` | 560×416 | Whole yard background: sky strip at top, back fence, striped lawn. Leave station areas plain grass. |
| 🟨 | `house` | 130×84 | Family house, top-left of yard. Comedy detail welcome (trophies in window). |
| 🟨 | `player_idle` | 32×32 | The athlete standing, facing right (flipped in code for left). |
| 🟨 | `player_walk_0` | 32×32 | Walk frame 1, facing right. |
| 🟨 | `player_walk_1` | 32×32 | Walk frame 2, facing right. |
| 🟨 | `scout` | 32×32 | Talent scout: trench coat, clipboard, sunglasses. Random event NPC. |
| 🟨 | `dog` | 24×20 | Ball Retriever Dog upgrade, facing right. |
| 🟨 | `ball_baseball` | 8×8 | Loose baseball in the yard (also used in the cage minigame). |
| 🟨 | `ball_golf` | 8×8 | Loose golf ball. |

## 2. Stations (one per sport, plus a locked "for sale" version)

| Status | Key | Size (px) | What it is |
| --- | --- | --- | --- |
| 🟨 | `station_batting_cage` | 120×78 | Batting cage with net, home plate and pitching machine. |
| 🟨 | `station_batting_cage_locked` | 120×78 | (Baseball starts unlocked; optional.) |
| 🟨 | `station_putting_green` | 150×92 | Backyard putting green, flag, hole. Slightly sad and homemade. |
| 🟨 | `station_putting_green_locked` | 150×92 | Roped-off patch of lawn with a "FOR SALE" sign. |
| 🟨 | `station_curling_sheet` | 320×56 | Backyard curling sheet: ice strip with the house (rings) at the right end, a stone and broom. |
| 🟨 | `station_curling_sheet_locked` | 320×56 | Tarp over a flat patch, "FOR SALE" sign. |

## 3. Batting cage minigame (screen space, not zoomed)

| Status | Key | Size (px) | What it is |
| --- | --- | --- | --- |
| 🟨 | `minigame_batting_bg` | 520×120 | Side view lane: dirt path, grass, net behind. |
| 🟨 | `pitching_machine` | 32×48 | Side view pitching machine on the left. |
| 🟨 | `batter_ready` | 48×64 | Batter side view, bat up, ready. |
| 🟨 | `batter_swing` | 48×64 | Batter mid-swing. |

## 4. UI icons

| Status | Key | Size (px) | What it is |
| --- | --- | --- | --- |
| ⬜ | `icon_baseball` | 40×40 | Sport icon in the panel header. |
| ⬜ | `icon_golf` | 40×40 | Sport icon. |
| ⬜ | `icon_curling` | 40×40 | Sport icon. |
| 🟨 | `tree_background` | any (tiled stretch) | Legacy Tree backdrop: dark, starry or stadium-lights feel. |
| ⬜ | `tree_reps_mult` | 32×32 | Tree node icon: training / reps. |
| ⬜ | `tree_money_mult` | 32×32 | Tree node icon: money. |
| ⬜ | `tree_fans_mult` | 32×32 | Tree node icon: fans. |
| ⬜ | `tree_win_bonus` | 32×32 | Tree node icon: win chance. |
| ⬜ | `tree_venue_cost` | 32×32 | Tree node icon: venue discount. |
| ⬜ | `tree_fade_reduce` | 32×32 | Tree node icon: keep fans on retire. |
| ⬜ | `tree_head_start` | 32×32 | Tree node icon: restart higher. |
| ⬜ | `tree_offline_cap` | 32×32 | Tree node icon: offline time. |
| ⬜ | `tree_celebrity` | 32×32 | Tree node icon: celebrity bump. |
| ⬜ | `tree_unlock_cost` | 32×32 | Tree node icon: cheaper sports. |
| ⬜ | `tree_none` | 32×32 | Rookie (start) node icon. |
| ⬜ | — | — | Upgrade icons (agent, social media, trainer, retriever, recliner, practice slot), 32×32. Not wired yet; will be added with the upgrade screen redesign. |
| ⬜ | — | — | Achievement badges, 32×32 each (22 now). Not wired yet. |

## 5. Steam store and branding (needed before the store page goes live)

Required by Steam (sizes from Steamworks docs; check them again before upload):

| Status | Asset | Size (px) |
| --- | --- | --- |
| ⬜ | Game logo / title treatment | vector or large PNG |
| ⬜ | App icon (`icon.svg` / `.ico`) | 256×256 (+ 32, 16) |
| ⬜ | Header capsule | 920×430 |
| ⬜ | Small capsule | 462×174 |
| ⬜ | Main capsule | 1232×706 |
| ⬜ | Vertical capsule | 748×896 |
| ⬜ | Page background | 1438×810 |
| ⬜ | Library capsule | 600×900 |
| ⬜ | Library hero | 3840×1240 |
| ⬜ | Library logo | 1280×720 (transparent) |
| ⬜ | Screenshots (5+) | 1920×1080 |
| ⬜ | Trailer | 1080p, 30–90 s |

**Store hook idea (from research):** a thumbnail of a jacked baseball player doing backyard curling, or a superstar in a sad bath-mat putting green. Absurd escalation sells on YouTube and TikTok.

## 6. Future content (later sports and venues; list grows as sports are added)

Per new sport: `station_<id>`, `station_<id>_locked`, `ball_<id>` (if it has a collectible), `icon_<id>`, one minigame background + 2 athlete poses.
Per venue (shared by sport family: field, green, ice, court, track, arena, orbital): background for High School, College, Pro, World Stage scoreboard screens.

## 7. Sound effects

Every interaction has a sound hook (design rule: nothing silent). All are optional. A missing file just plays nothing.

| Status | Key | When it plays |
| --- | --- | --- |
| ⬜ | `click` | Any button press |
| ⬜ | `hover` | Mouse over a button or tree node (very quiet) |
| ⬜ | `deny` | Clicking something locked or unaffordable |
| ⬜ | `open` / `close` | Modal or cage opens / closes |
| ⬜ | `buy` | Equipment bought |
| ⬜ | `unlock` | New sport unlocked |
| ⬜ | `climb` | Venue climb |
| ⬜ | `retire` | Retirement (big, emotional, crowd applause) |
| ⬜ | `tree_node` | Legacy Tree node bought |
| ⬜ | `achievement` | Achievement unlocked |
| ⬜ | `match_win` / `match_loss` | Each background match (keep very short and quiet) |
| ⬜ | `scout` | Talked to a talent scout |
| ⬜ | `pickup` | Collected a loose ball |
| ⬜ | `practice_golf` / `practice_curling` | Manual practice at a station |
| ⬜ | `pitch` | Pitching machine throws |
| ⬜ | `swing` | Bat swing |
| ⬜ | `hit_good` / `hit_perfect` | Base hit / home run crack |
| ⬜ | `whiff` / `strike` | Swing and miss / ball passes the zone |
| ⬜ | `toast_info` / `toast_good` / `toast_gold` | Notification pop-ups |

Music (not wired yet): menu/backyard loop, upbeat "stadium organ" loop, retirement sting.
