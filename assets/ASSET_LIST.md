# Asset bookmark list

Every image and sound the game looks for. **Drop a file with the exact name into the folder and it replaces the placeholder automatically.** No code changes needed. Open the project in Godot once after adding files so it imports them.

- Images: `assets/sprites/<key>.png` (PNG with transparency; `.webp` also works)
- Sounds: `assets/sfx/<key>.ogg` (`.wav` and `.mp3` also work)

**Style target:** pixel art. World sprites are drawn at 1× and shown at 2× (camera zoom), with nearest-neighbor filtering. Keep a consistent palette and a 1px dark outline on characters and props. Sizes below are the 1× art size; other sizes are stretched to fit.

Status legend: ⬜ needed · 🟨 placeholder in code · ✅ done

## 1. The lab (home screen, highest priority)

The lab is drawn at screen size (no camera zoom). Activity cards sit along the bottom; keep that strip plain floor.

| Status | Key | Size (px) | What it is |
| --- | --- | --- | --- |
| 🟨 | `bg_lab` | 1280×650 | Whole lab background: back wall with panels and monitors, a window onto a faraway sports field (the dream), cables, floor. Charging pad at center (640, 365). |
| 🟨 | `robot_idle` | 32×32 | Your robot standing, front view, shown at 4× on its charging pad. Boxy body, visor eye, antenna, red jersey stripe. |
| 🟨 | `dog` | 24×20 | The stray lab dog (arrives with your first win), facing right. Shown at 3×. |
| 🟨 | `heart` | 8×8 | Heart that floats up when you pet the dog. |

## 2. Gait Trainer and Vision Lab minigames (screen space)

| Status | Key | Size (px) | What it is |
| --- | --- | --- | --- |
| 🟨 | `robot_side` | 32×40 | Robot side view facing right, feet at the bottom center (16, 40). Rotated in code around the feet to show the tilt, so draw it upright. Top-heavy, wobbly-looking. |
| ⬜ | `minigame_walk_bg` | 600×300 | (Not wired yet) Lab wall and floor for the walking course; the beam, pit and stairs are drawn in code. |
| ⬜ | `minigame_vision_bg` | 600×320 | (Not wired yet) Camera feed backdrop: dark green grid, a few lab shapes. Scanlines are drawn in code. |

## 3. Batting cage minigame (screen space, not zoomed)

| Status | Key | Size (px) | What it is |
| --- | --- | --- | --- |
The cage is seen from behind the batter, cartoon style: an outfield wall, a little diamond, the pitching machine on the mound, home plate at the bottom.

| Status | Key | Size (px) | What it is |
| --- | --- | --- | --- |
| 🟨 | `minigame_batting_bg` | 600×330 | Simulated field from behind home plate: sky, outfield wall, grass, diamond, mound, plate at bottom center (300, 314). |
| 🟨 | `pitching_machine` | 40×40 | Pitching machine on the mound, facing the camera. Ball comes out at its center. |
| 🟨 | `robot_back_ready` | 100×120 | Your robot batting right-handed, seen from behind, left of the plate, bat over the back shoulder. Feet at the bottom center. |
| 🟨 | `robot_back_swing` | 100×120 | Same robot at contact, bat level across the plate pointing toward the pitcher. |

## 4. UI icons

| Status | Key | Size (px) | What it is |
| --- | --- | --- | --- |
| ⬜ | `icon_baseball` | 40×40 | Sport icon in the panel header. |
| ⬜ | `icon_golf` | 40×40 | Sport icon. |
| ⬜ | `icon_curling` | 40×40 | Sport icon. |
| 🟨 | `tree_background` | any (tiled stretch) | Firmware Tree backdrop: dark, starry or stadium-lights feel. |
| ⬜ | `tree_reps_mult` | 32×32 | Tree node icon: training / reps. |
| ⬜ | `tree_money_mult` | 32×32 | Tree node icon: money. |
| ⬜ | `tree_fans_mult` | 32×32 | Tree node icon: fans. |
| ⬜ | `tree_win_bonus` | 32×32 | Tree node icon: win chance. |
| ⬜ | `tree_venue_cost` | 32×32 | Tree node icon: venue discount. |
| ⬜ | `tree_fade_reduce` | 32×32 | Tree node icon: keep fans on a firmware upgrade. |
| ⬜ | `tree_head_start` | 32×32 | Tree node icon: restart higher. |
| ⬜ | `tree_offline_cap` | 32×32 | Tree node icon: offline time. |
| ⬜ | `tree_celebrity` | 32×32 | Tree node icon: celebrity bump. |
| ⬜ | `tree_unlock_cost` | 32×32 | Tree node icon: cheaper sports. |
| ⬜ | `tree_none` | 32×32 | Rookie (start) node icon. |
| ⬜ | — | — | Upgrade icons (agent, social media, trainer, charging dock, processor core, gyro, actuators, balance model, lens, prediction), 32×32. Not wired yet; will be added with the upgrade screen redesign. |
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

Per new sport: `icon_<id>`, one minigame background + 2 robot poses.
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
| ⬜ | `retire` | Firmware upgrade flashed (big: power-down whir, boot-up chime, crowd applause) |
| ⬜ | `tree_node` | Firmware Tree node bought |
| ⬜ | `achievement` | Achievement unlocked |
| ⬜ | `match_win` / `match_loss` | Each background match (keep very short and quiet) |
| ⬜ | `mail` | A talent scout's letter arrived |
| ⬜ | `scout` | Accepted a scout's offer |
| ⬜ | `dog_happy` | Petted the dog (happy bark or panting) |
| ⬜ | `robot_beep` | Clicked the robot in the lab |
| ⬜ | `step` | Robot takes a step (clanky) |
| ⬜ | `stumble` | Robot is close to tipping over (servo whine) |
| ⬜ | `fall` | Faceplant (metal crash) |
| ⬜ | `checkpoint` | Reached a checkpoint or the finish |
| ⬜ | `lock_on` | Vision lock-on (targeting beep) |
| ⬜ | `whistle` | Started a pickup game |
| ⬜ | `practice_golf` / `practice_curling` | Clicked the putting green / curling sheet card |
| ⬜ | `pitch` | Pitching machine throws |
| ⬜ | `swing` | Bat swing |
| ⬜ | `hit_good` / `hit_perfect` / `foul` | Base hit or line drive / home run crack / foul tip |
| ⬜ | `whiff` / `strike` | Swing and miss / ball passes the zone |
| ⬜ | `toast_info` / `toast_good` / `toast_gold` | Notification pop-ups |

Music (not wired yet): lab loop, upbeat "stadium organ" loop, firmware-upgrade sting.
