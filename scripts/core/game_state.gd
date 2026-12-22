class_name GameState
extends RefCounted
## All game rules and save data. No nodes, no rendering, so it can be
## simulated headlessly (see tests/balance_sim.gd) and reused by the UI.

signal notify(text: String, kind: String)
signal match_played(sport_id: String, won: bool, fans: float)
signal sport_unlocked(sport_id: String)
signal achievement_unlocked(ach: Dictionary)
signal retired(sport_id: String, points: int, branch: String)
signal tree_changed
signal climbed(sport_id: String, venue: int)
signal milestone_reached(m: Dictionary)

const SAVE_VERSION := 5
const WORLD_POPULATION := 8.0e9

# --- Balance knobs (see docs/balance.md) -----------------------------------
const STARTING_MONEY := 0.0
const SPEND_RATE := 0.005           # share of a fan's spend value paid per second
const DIEHARD_SPEND := 3.0          # diehards spend this many times a casual fan
const DIEHARD_RATIO := 0.08         # diehards won per casual fan won
const LOSS_FAN_RATIO := 0.15        # a loss still earns this share of a win's fans
const SKILL_BASE := 60.0            # reps for level L = SKILL_BASE * (SKILL_GROWTH^L - 1)
const SKILL_GROWTH := 1.15
const BASE_MATCH_TIME := 5.0        # seconds per match
const BASE_REPS_PER_SEC := 1.0      # per practice slot
const SKILL_FAN_BONUS := 0.01       # +1% fans per win per skill level
const WIN_PER_SKILL := 0.03         # win chance per skill level above venue difficulty
const MANUAL_XP := 1.0              # data bits for one hands-on practice action at quality 1
const WIN_PURSE := 1.0              # prize money per win = fans per win * spend * this
const RETIRE_MIN_VENUE := 3         # must reach College to retire
const HOF_DIVISOR := 50.0           # lifetime Legacy from fans = floor(cbrt(lifetime fans / divisor))
const LEGACY_PER_VENUE := 3         # one-time +3 per venue higher than you've ever retired from
const BRANCH_PICKS_PER_RETIREMENT := 1  # how many new Legacy Tree branches one retirement opens
const CASUAL_FADE := 0.75           # share of casual fans lost on retirement
const DIEHARD_SPEND_AFTER_RETIRE := 0.25
const DIEHARD_RECOVERY_PER_WIN := 0.01
const HYPE_PER_ACHIEVEMENT := 0.03  # +3% income per achievement (our "Milk")
const FAME_MULT_PER_DECADE := 0.1   # fans x(1 + 0.1 * log10(unique fans))
const CELEBRITY_BUMP := 0.02        # new sport starts with 2% of your unique fans
const BASE_OFFLINE_HOURS := 8.0
const OFFLINE_GUARD_DAYS := 30.0    # absences longer than this earn nothing (clock tamper guard)
const VISION_TIMING_PER_LEVEL := 0.01   # each Vision level widens the batting timing window 1%...
const VISION_TIMING_MAX := 0.3          # ...up to +30%

## Robot abilities trained in the lab minigames. Each has a skill level like a
## sport (bits learned), but no fans, venues or parts. "feature" gates it.
const ABILITIES := [
	{"id": "walking", "name": "Mobility", "feature": ""},
	{"id": "vision", "name": "Vision", "feature": "vision"},
]

var defs: GameDefs
var rng := RandomNumberGenerator.new()

var money := STARTING_MONEY
var lifetime_money := 0.0
var legacy_points := 0
# Data bits: what the robot learns. Every bit earned in a sport also counts
# toward that sport's skill (sports[sid].reps, never spent); the global
# "data" pool is spendable on Software upgrades.
var data := 0.0
var data_lifetime := 0.0
var features: Dictionary = {}       # unlocked UI/game features (see data/milestones.json)
var milestone := 0                  # index of the next milestone to reach
var slot_assign: Array = []          # one entry per practice slot owned (none at the start)
var systems: Dictionary = {}        # ability id -> bits learned (its skill), see ABILITIES
var sports: Dictionary = {}
var upgrades: Dictionary = {}
var tree: Dictionary = {"rookie": true}   # owned Legacy Tree node ids
var branches: Dictionary = {"hub": true}  # open Legacy Tree branches
var achievements: Dictionary = {}
var buffs: Dictionary = {}          # kind -> {"mult": float, "time": float}
var stats: Dictionary = {}
var _ach_timer := 0.0


func _init(game_defs: GameDefs) -> void:
	defs = game_defs
	rng.randomize()
	stats = _new_stats()
	for s in defs.sports:
		sports[s.id] = _new_sport_progress()
	for a in ABILITIES:
		systems[a.id] = 0.0
	var first: Dictionary = defs.sports[0]
	sports[first.id].unlocked = true
	branches[first.id] = true   # your first sport's branch starts open


static func _new_stats() -> Dictionary:
	return {"wins": 0.0, "matches": 0.0, "hits": 0, "perfect_hits": 0,
		"scouts": 0, "retirements": 0, "play_time": 0.0, "pets": 0,
		"walk_finishes": 0, "falls": 0, "locks": 0}


static func _new_sport_progress() -> Dictionary:
	return {
		"unlocked": false, "reps": 0.0, "venue": 1, "best_venue": 1,
		"casual": 0.0, "diehard": 0.0, "diehard_spend": 1.0,
		"equipment": {}, "legacy_earned": 0, "legacy_from_fans": 0, "best_retire_venue": 0,
		"lifetime_fans": 0.0, "swings": 0, "playing": false,
		"times_retired": 0, "career_fans": 0.0, "match_timer": 0.0, "results": "",
	}


# ===========================================================================
# Skill
# ===========================================================================

## Total reps needed to reach a skill level: SKILL_BASE * (SKILL_GROWTH^L - 1).
## Like Melvor/RuneScape, each level costs a fixed % more than the last.
static func reps_for_level(level: int) -> float:
	return SKILL_BASE * (pow(SKILL_GROWTH, level) - 1.0)


static func level_for_reps(reps: float) -> int:
	return int(floor(log(reps / SKILL_BASE + 1.0) / log(SKILL_GROWTH) + 1e-9))


## Add learned data bits to a sport or ability: raises its skill and the
## spendable pool.
func add_bits(sid: String, amount: float) -> void:
	if sports.has(sid):
		sports[sid].reps += amount
	else:
		systems[sid] = float(systems.get(sid, 0.0)) + amount
	data += amount
	data_lifetime += amount


## Bits learned in a track (a sport or an ability).
func track_reps(id: String) -> float:
	return float(sports[id].reps) if sports.has(id) else float(systems.get(id, 0.0))


func track_name(id: String) -> String:
	if sports.has(id):
		return defs.sport_by_id[id].name
	for a in ABILITIES:
		if a.id == id:
			return a.name
	return id


## Can this track be trained right now? Abilities follow their feature;
## baseball needs the Batting Cage; other sports need buying.
func track_open(id: String) -> bool:
	for a in ABILITIES:
		if a.id == id:
			return a.feature == "" or has(a.feature)
	if not sports.has(id) or not sports[id].unlocked:
		return false
	return id != "baseball" or has("batting")


## Every track you can train, abilities first (for cores and the Practice tab).
func tracks() -> Array:
	var out := []
	for a in ABILITIES:
		if track_open(a.id):
			out.append(a.id)
	for s in defs.sports:
		if track_open(s.id):
			out.append(s.id)
	return out


func has(feature: String) -> bool:
	return features.has(feature)


func skill(sid: String) -> int:
	return level_for_reps(track_reps(sid))


func skill_progress(sid: String) -> float:
	var lvl := skill(sid)
	var lo := reps_for_level(lvl)
	var hi := reps_for_level(lvl + 1)
	return clampf((track_reps(sid) - lo) / (hi - lo), 0.0, 1.0)


# ===========================================================================
# Modifier sums
# ===========================================================================

func _equip_sum(sid: String, effect: String) -> float:
	if not sports.has(sid):
		return 0.0   # abilities have no parts
	var total := 0.0
	var owned: Dictionary = sports[sid].equipment
	for item in defs.equipment.get(sid, []):
		if item.effect == effect:
			total += float(item.value) * int(owned.get(item.id, 0))
	return total


func _equip_levels(sid: String, effect: String) -> int:
	if not sports.has(sid):
		return 0
	var total := 0
	var owned: Dictionary = sports[sid].equipment
	for item in defs.equipment.get(sid, []):
		if item.effect == effect:
			total += int(owned.get(item.id, 0))
	return total


static func _perk_sum(items: Array, levels: Dictionary, effect: String) -> float:
	var total := 0.0
	for item in items:
		if item.effect == effect:
			total += float(item.get("value", 0)) * int(levels.get(item.id, 0))
	return total


func _upgrade_sum(effect: String) -> float:
	return _perk_sum(defs.upgrades, upgrades, effect)


## Sum of an effect over owned Legacy Tree nodes scoped to one sport.
func _hof_sum(sid: String, effect: String) -> float:
	return _tree_sum(effect, sid)


## Sum of an effect over owned Legacy Tree nodes that apply to every sport.
func _legend_sum(effect: String) -> float:
	return _tree_sum(effect, "")


func _tree_sum(effect: String, scope: String) -> float:
	var total := 0.0
	for id in tree:
		var n: Dictionary = defs.tree_node_by_id.get(id, {})
		if n.is_empty() or String(n.sport) != scope:
			continue
		if n.effect == effect:
			total += float(n.value)
		var extra: Dictionary = n.get("extra", {})
		if extra.has(effect):
			total += float(extra[effect])
	return total


func buff(kind: String) -> float:
	if buffs.has(kind):
		return float(buffs[kind].mult)
	return 1.0


func hype() -> float:
	return achievements.size() * HYPE_PER_ACHIEVEMENT


func fame_mult() -> float:
	return 1.0 + FAME_MULT_PER_DECADE * log(1.0 + unique_fans()) / log(10.0)


func reps_mult(sid: String) -> float:
	return (1.0 + _equip_sum(sid, "reps_mult")) * (1.0 + _hof_sum(sid, "reps_mult")) \
		* (1.0 + _upgrade_sum("reps_mult")) * (1.0 + _legend_sum("reps_mult")) * buff("reps")


func reps_rate(sid: String) -> float:
	if not slot_assign.has(sid):
		return 0.0
	return (BASE_REPS_PER_SEC + _equip_sum(sid, "reps_flat")) * reps_mult(sid)


func fans_mult(sid: String) -> float:
	return (1.0 + _equip_sum(sid, "fans_mult")) * (1.0 + _upgrade_sum("fans_mult")) \
		* (1.0 + _legend_sum("fans_mult")) * fame_mult() * buff("fans")


func money_mult(sid: String) -> float:
	return (1.0 + _equip_sum(sid, "money_mult")) * (1.0 + _hof_sum(sid, "money_mult")) \
		* (1.0 + _upgrade_sum("money_mult")) * (1.0 + _legend_sum("money_mult")) \
		* (1.0 + hype()) * buff("money")


func win_chance(sid: String) -> float:
	var v: Dictionary = defs.venue(sports[sid].venue)
	var c := 0.5 + (skill(sid) - float(v.difficulty)) * WIN_PER_SKILL
	c += _equip_sum(sid, "win_bonus") + _hof_sum(sid, "win_bonus")
	return clampf(c, 0.05, 0.95)


func match_time(sid: String) -> float:
	return BASE_MATCH_TIME * pow(0.93, _equip_levels(sid, "speed"))


# ===========================================================================
# Fans, money, popularity
# ===========================================================================

func casual_cap(sid: String) -> float:
	var s: Dictionary = defs.sport_by_id[sid]
	return float(s.pool) * (1.0 - float(s.diehard_share)) * float(defs.venue(sports[sid].venue).reach)


func diehard_cap(sid: String) -> float:
	var s: Dictionary = defs.sport_by_id[sid]
	return float(s.pool) * float(s.diehard_share) * float(defs.venue(sports[sid].venue).reach)


func fans_per_win(sid: String) -> float:
	var s: Dictionary = defs.sport_by_id[sid]
	return float(defs.venue(sports[sid].venue).fans_per_win) * float(s.fan_gain) \
		* fans_mult(sid) * (1.0 + SKILL_FAN_BONUS * skill(sid))


## Prize money for one win: the crowd chips in.
func win_purse(sid: String) -> float:
	return fans_per_win(sid) * float(defs.sport_by_id[sid].spend) * WIN_PURSE * money_mult(sid)


func income(sid: String) -> float:
	var sp: Dictionary = sports[sid]
	if not sp.unlocked:
		return 0.0
	var s: Dictionary = defs.sport_by_id[sid]
	var paying: float = sp.casual + sp.diehard * DIEHARD_SPEND * sp.diehard_spend
	return paying * float(s.spend) * SPEND_RATE * money_mult(sid)


func total_income() -> float:
	var total := 0.0
	for sid in sports:
		total += income(sid)
	return total


## Unique casual fans, treating each sport's audience as independent:
## Population * (1 - prod(1 - casual_s / Population)). Diehards add on top.
func unique_casual() -> float:
	var prod := 1.0
	for sid in sports:
		prod *= 1.0 - minf(1.0, sports[sid].casual / WORLD_POPULATION)
	return WORLD_POPULATION * (1.0 - prod)


func unique_fans() -> float:
	var total := unique_casual()
	for sid in sports:
		total += sports[sid].diehard
	return minf(total, WORLD_POPULATION)


func popularity() -> float:
	return unique_fans() / WORLD_POPULATION


func _apply_results(sid: String, wins: float, losses: float) -> float:
	var sp: Dictionary = sports[sid]
	var gained := fans_per_win(sid) * (wins + losses * LOSS_FAN_RATIO)
	var purse := wins * win_purse(sid)
	money += purse
	lifetime_money += purse
	var ccap := casual_cap(sid)
	var dcap := diehard_cap(sid)
	var casual_gain := gained * maxf(0.0, 1.0 - sp.casual / ccap)
	var diehard_gain := gained * DIEHARD_RATIO * maxf(0.0, 1.0 - sp.diehard / dcap)
	sp.casual = minf(sp.casual + casual_gain, maxf(sp.casual, ccap))
	sp.diehard = minf(sp.diehard + diehard_gain, maxf(sp.diehard, dcap))
	sp.diehard_spend = minf(1.0, sp.diehard_spend + wins * DIEHARD_RECOVERY_PER_WIN)
	sp.career_fans += casual_gain + diehard_gain
	stats.wins += wins
	stats.matches += wins + losses
	return casual_gain + diehard_gain


# ===========================================================================
# Tick
# ===========================================================================

## Advance the game by dt seconds. Offline mode uses expected values instead
## of rolling each match, so a long absence can be simulated in big steps.
func tick(dt: float, offline: bool = false) -> void:
	if not offline:
		stats.play_time += dt
	for kind in buffs.keys():
		buffs[kind].time -= dt
		if buffs[kind].time <= 0.0:
			buffs.erase(kind)

	for sid in slot_assign:
		if sid != "" and track_open(sid):
			add_bits(sid, reps_rate(sid) * dt)

	for sid in sports:
		var sp: Dictionary = sports[sid]
		if not sp.unlocked:
			continue
		var mt := match_time(sid)
		if not has_league() and not sp.playing:
			continue
		if offline:
			if not has_league():
				continue
			var n := dt / mt
			var w := n * win_chance(sid)
			_apply_results(sid, w, n - w)
		else:
			sp.match_timer += dt
			while sp.match_timer >= mt:
				sp.match_timer -= mt
				var won := rng.randf() < win_chance(sid)
				var fans := _apply_results(sid, 1.0 if won else 0.0, 0.0 if won else 1.0)
				sp.results = (sp.results + ("W" if won else "L")).right(10)
				match_played.emit(sid, won, fans)
				if not has_league():
					sp.playing = false
					sp.match_timer = 0.0
					break

	var inc := total_income() * dt
	money += inc
	lifetime_money += inc

	_ach_timer -= dt
	if offline or _ach_timer <= 0.0:
		_ach_timer = 0.5
		check_achievements()


## Simulate time away. Returns a summary for the "while you were away" popup.
func simulate_offline(seconds: float) -> Dictionary:
	var summary := {"seconds": 0.0, "money": 0.0, "fans": 0.0, "bits": 0.0, "capped": false}
	if seconds < 10.0 or seconds > OFFLINE_GUARD_DAYS * 86400.0:
		return summary
	var capped := minf(seconds, offline_cap_seconds())
	var money_before := money
	var fans_before := unique_fans()
	var bits_before := data_lifetime
	var steps := clampi(int(capped / 5.0), 1, 2000)
	var dt := capped / steps
	for i in steps:
		tick(dt, true)
	summary.seconds = capped
	summary.money = money - money_before
	summary.fans = unique_fans() - fans_before
	summary.bits = data_lifetime - bits_before
	summary.capped = seconds > capped
	return summary


func offline_cap_seconds() -> float:
	return (BASE_OFFLINE_HOURS + _upgrade_sum("offline_cap") + _legend_sum("offline_cap")) * 3600.0


# ===========================================================================
# Actions
# ===========================================================================

func slots_owned() -> int:
	return int(upgrades.get("practice_slot", 0))


## Matches play themselves once you join a league (a Shop upgrade).
## Before that you start every game by hand.
func has_league() -> bool:
	return int(upgrades.get("league", 0)) > 0


## Start one hands-on match. Returns false if one is already running.
func start_match(sid: String) -> bool:
	var sp: Dictionary = sports[sid]
	if not sp.unlocked or sp.playing or has_league() or not has("games"):
		return false
	sp.playing = true
	sp.match_timer = 0.0
	return true


func assign_slot(index: int, sid: String) -> void:
	if index < 0 or index >= slot_assign.size():
		return
	if sid != "":
		var existing := slot_assign.find(sid)
		if existing != -1:
			slot_assign[existing] = ""
	slot_assign[index] = sid


## Switch a processor core on or off for a track. Returns "on", "off", or
## "busy" when every core is already working on something else.
func toggle_core(id: String) -> String:
	var idx := slot_assign.find(id)
	if idx != -1:
		slot_assign[idx] = ""
		return "off"
	if not slot_assign.has(""):
		return "busy"
	practice_sport(id)
	return "on"


## Put a sport into practice: use a free slot, else replace slot 0.
func practice_sport(sid: String) -> bool:
	if slot_assign.has(sid):
		return true
	if slot_assign.is_empty():
		return false
	var free := slot_assign.find("")
	assign_slot(free if free != -1 else 0, sid)
	return true


func unlock_cost(sid: String) -> float:
	return float(defs.sport_by_id[sid].unlock_cost) * (1.0 - _legend_sum("unlock_cost"))


func unlock_sport(sid: String) -> bool:
	var sp: Dictionary = sports[sid]
	var cost := unlock_cost(sid)
	if sp.unlocked or money < cost or not has("new_sports"):
		return false
	money -= cost
	_grant_sport(sid)
	return true


## Unlock a sport without paying (purchase, or opening its Legacy Tree branch).
func _grant_sport(sid: String) -> void:
	var sp: Dictionary = sports[sid]
	if sp.unlocked:
		return
	sp.unlocked = true
	# Celebrity bump: curious casual fans follow you to the new sport.
	var bump := unique_fans() * CELEBRITY_BUMP * (1.0 + _legend_sum("celebrity"))
	sp.casual = minf(casual_cap(sid), sp.casual + bump)
	if slot_assign.has(""):
		slot_assign[slot_assign.find("")] = sid
	sport_unlocked.emit(sid)
	notify.emit("%s unlocked! %s curious fans followed you." % [defs.sport_by_id[sid].name, Num.fmt(bump)], "good")
	check_achievements()


func venue_cost(sid: String) -> float:
	var lvl: int = sports[sid].venue
	if lvl >= defs.max_venue():
		return INF
	var next: Dictionary = defs.venue(lvl + 1)
	return float(next.cost) * float(defs.sport_by_id[sid].venue_cost_scale) \
		* maxf(0.1, 1.0 - _hof_sum(sid, "venue_cost"))


func venue_skill_req(sid: String) -> int:
	var lvl: int = sports[sid].venue
	if lvl >= defs.max_venue():
		return 0
	return int(defs.venue(lvl + 1).skill_req)


func can_climb(sid: String) -> bool:
	var sp: Dictionary = sports[sid]
	return sp.unlocked and has("venues") and sp.venue < defs.max_venue() \
		and skill(sid) >= venue_skill_req(sid) and money >= venue_cost(sid)


func climb(sid: String) -> bool:
	if not can_climb(sid):
		return false
	var sp: Dictionary = sports[sid]
	money -= venue_cost(sid)
	sp.venue += 1
	sp.best_venue = maxi(sp.best_venue, sp.venue)
	climbed.emit(sid, sp.venue)
	notify.emit("%s: welcome to the %s!" % [defs.sport_by_id[sid].name, defs.venue(sp.venue).name], "good")
	check_achievements()
	return true


## How many levels of an item can be bought and their total cost.
## count: 1, 5, 10, 100, or -1 for as many as affordable. max_lvl: the
## item's current cap (see item_cap); -1 uses the data file's max.
static func bulk(item: Dictionary, level: int, scale: float, count: int, budget: float, max_lvl: int = -1) -> Dictionary:
	var n := 0
	var total := 0.0
	if max_lvl < 0:
		max_lvl = GameDefs.item_max(item)
	var want := count if count > 0 else 100000
	while n < want and level + n < max_lvl:
		var c := GameDefs.item_cost(item, level + n, scale)
		if count < 0 and total + c > budget:
			break
		total += c
		n += 1
	if n == 0 and level < max_lvl:
		total = GameDefs.item_cost(item, level, scale)
	return {"n": n, "cost": total}


func _find(list: Array, id: String) -> Dictionary:
	for item in list:
		if item.id == id:
			return item
	return {}


# --- Level caps ------------------------------------------------------------
# Every item has a hard cap: its data file "max" (none = unlimited) plus
# raises from achievements ("raises" in achievements.json) and from Shop
# upgrades with effect "max_up". Gear is also capped by skill in its sport:
# it unlocks at "unlock_skill" and can't go more than (skill - unlock_skill + 1)
# levels, so money from one sport can't buy another sport's power outright.

## Extra levels unlocked for an item (matched by item id or by its effect).
func max_bonus(item: Dictionary) -> int:
	var total := 0
	for a in defs.achievements:
		var r: Dictionary = a.get("raises", {})
		if achievements.has(a.id) and (r.get("target", "") == item.id or r.get("target", "") == item.effect):
			total += int(r.by)
	for u in defs.upgrades:
		if u.effect == "max_up" and u.get("target", "") == item.id:
			total += int(u.value) * int(upgrades.get(u.id, 0))
	return total


func item_hard_max(item: Dictionary) -> int:
	var base := GameDefs.item_max(item)
	if base >= 1000000:
		return base
	return base + max_bonus(item)


## Gear levels your skill in the sport allows (0 = not unlocked yet).
func gear_skill_cap(sid: String, item: Dictionary) -> int:
	return maxi(0, skill(sid) - int(item.get("unlock_skill", 0)) + 1)


## The level an item can be bought up to right now.
func item_cap(item: Dictionary, sid: String = "") -> int:
	var cap := item_hard_max(item)
	if sid != "":
		cap = mini(cap, gear_skill_cap(sid, item))
	return cap


## How to raise an item's hard cap, for the Shop ("" if nothing can).
func cap_hint(item: Dictionary) -> String:
	var ways := []
	for u in defs.upgrades:
		if u.effect == "max_up" and u.get("target", "") == item.id and int(upgrades.get(u.id, 0)) < GameDefs.item_max(u):
			ways.append("buy %s" % u.name)
	for a in defs.achievements:
		var r: Dictionary = a.get("raises", {})
		if not achievements.has(a.id) and (r.get("target", "") == item.id or r.get("target", "") == item.effect):
			ways.append("earn the %s achievement (+%d)" % [a.name, int(r.by)])
	return " or ".join(ways)


func buy_equipment(sid: String, item_id: String, count: int = 1) -> bool:
	var item := _find(defs.equipment.get(sid, []), item_id)
	var owned: Dictionary = sports[sid].equipment
	var lvl := int(owned.get(item_id, 0))
	var b := bulk(item, lvl, float(defs.sport_by_id[sid].cost_scale), count, money, item_cap(item, sid))
	if b.n == 0 or b.cost > money:
		return false
	money -= b.cost
	owned[item_id] = lvl + b.n
	return true


## Software upgrades cost data bits; everything else costs money.
static func uses_data(item: Dictionary) -> bool:
	return item.get("currency", "") == "data"


func wallet(item: Dictionary) -> float:
	return data if uses_data(item) else money


## An upgrade shows in the Shop (and can be bought) once its "needs" are met:
## {"feature": id} or {"upgrade": id, "level": n}. Software needs the Shop.
func upgrade_visible(item: Dictionary) -> bool:
	var needs: Dictionary = item.get("needs", {})
	if needs.has("feature") and not has(needs.feature):
		return false
	if needs.has("upgrade") and int(upgrades.get(needs.upgrade, 0)) < int(needs.get("level", 1)):
		return false
	return has("shop")


func buy_upgrade(id: String, count: int = 1) -> bool:
	var item: Dictionary = defs.upgrade_by_id[id]
	if not upgrade_visible(item):
		return false
	var lvl := int(upgrades.get(id, 0))
	var b := bulk(item, lvl, 1.0, count, wallet(item), item_cap(item))
	if b.n == 0 or b.cost > wallet(item):
		return false
	if uses_data(item):
		data -= b.cost
	else:
		money -= b.cost
	upgrades[id] = lvl + b.n
	while slot_assign.size() < slots_owned():
		slot_assign.append("")
	_fill_slots()
	return true


## Put idle processor cores to work on tracks that aren't practicing yet.
func _fill_slots() -> void:
	for id in tracks():
		if not slot_assign.has(""):
			return
		if not slot_assign.has(id):
			slot_assign[slot_assign.find("")] = id


## Timing window multiplier for the batting cage: Swing Model, plus a little
## from Vision (a robot that tracks the ball better swings better).
func timing_mult() -> float:
	return 1.0 + _upgrade_sum("timing") + minf(VISION_TIMING_MAX, VISION_TIMING_PER_LEVEL * skill("vision"))


## Total level of an upgrade effect (for the minigames: gyro, stride ...).
func upgrade_level(effect: String) -> float:
	return _upgrade_sum(effect)


# ===========================================================================
# Legacy Tree
# ===========================================================================

## "owned", "available" (can buy now), "reachable" (connected, need points),
## "locked" (branch closed or not connected yet).
func node_state(id: String) -> String:
	if tree.has(id):
		return "owned"
	var n: Dictionary = defs.tree_node_by_id[id]
	if not node_branch_open(n):
		return "locked"
	var connected := false
	for other in defs.tree_links.get(id, []):
		if tree.has(other):
			connected = true
			break
	if not connected:
		return "locked"
	return "available" if legacy_points >= int(n.cost) else "reachable"


func node_branch_open(n: Dictionary) -> bool:
	if n.branch != "cross" and not branches.has(n.branch):
		return false
	for b in n.requires:
		if not branches.has(b):
			return false
	return true


func buy_node(id: String) -> bool:
	if node_state(id) != "available":
		return false
	var n: Dictionary = defs.tree_node_by_id[id]
	legacy_points -= int(n.cost)
	tree[id] = true
	notify.emit("Firmware Tree: %s" % n.name, "gold")
	tree_changed.emit()
	return true


## Sports whose branch is still closed (candidates when you retire).
func locked_branches() -> Array:
	var out := []
	for s in defs.sports:
		if not branches.has(s.id):
			out.append(s.id)
	return out


## Open a sport's branch; if you don't own the sport yet, you get it free.
func open_branch(sid: String) -> void:
	if branches.has(sid) or not sports.has(sid):
		return
	branches[sid] = true
	notify.emit("New firmware focus: %s. Its Firmware Tree branch is open." % defs.sport_by_id[sid].name, "gold")
	_grant_sport(sid)
	tree_changed.emit()


## One hands-on minigame action (a swing, a step, a lock-on). Quality scales
## the bits it gives (e.g. 0.2 whiff .. 4 perfect).
func manual_practice(sid: String, quality: float) -> float:
	var gained := MANUAL_XP * quality * reps_mult(sid) * (1.0 + _upgrade_sum("manual_mult"))
	add_bits(sid, gained)
	if sports.has(sid):
		sports[sid].swings = int(sports[sid].get("swings", 0)) + 1
	return gained


## Talent scout letter (our golden cookie): arrives in the mailbox now and
## then and expires if ignored. The offer is rolled when the letter arrives,
## so the letter can say exactly what you get: {kind, offer}.
func roll_scout() -> Dictionary:
	var roll := rng.randf()
	if roll < 0.4:
		var lump := maxf(100.0, total_income() * 120.0)
		return {"kind": "money", "amount": lump, "offer": "Sponsor deal: +%s right now" % Num.money(lump)}
	elif roll < 0.75:
		return {"kind": "fans", "offer": "Viral highlight: x5 fans from wins for 45 seconds"}
	return {"kind": "reps", "offer": "Firmware hotfix: x4 data bits for 45 seconds"}


## Accept a scout's offer (from roll_scout). Returns the toast text.
func claim_scout(offer: Dictionary) -> String:
	stats.scouts += 1
	match String(offer.get("kind", "")):
		"money":
			money += float(offer.amount)
			lifetime_money += float(offer.amount)
		"fans":
			buffs["fans"] = {"mult": 5.0, "time": 45.0}
		_:
			buffs["reps"] = {"mult": 4.0, "time": 45.0}
	var text := String(offer.get("offer", "Offer accepted"))
	notify.emit(text, "gold")
	check_achievements()
	return text


# ===========================================================================
# Firmware upgrades (prestige). Internally still called "retire" so saves,
# stats and achievements keep working; the player only sees "firmware".
# ===========================================================================

func can_retire(sid: String) -> bool:
	return sports[sid].unlocked and has("firmware") and sports[sid].venue >= RETIRE_MIN_VENUE


## Legacy points for retiring now. Cookie Clicker style: your total from
## fans is cbrt(lifetime fans in this sport / divisor), and each retirement
## pays only what you haven't been paid yet, so quick retire loops don't farm.
## Retiring from a venue higher than ever before adds a one-time bonus.
func legacy_from_fans_total(sid: String) -> int:
	var sp: Dictionary = sports[sid]
	return int(floor(pow((sp.lifetime_fans + sp.career_fans) / HOF_DIVISOR, 1.0 / 3.0)))


func legacy_preview(sid: String) -> int:
	var sp: Dictionary = sports[sid]
	var from_fans := maxi(0, legacy_from_fans_total(sid) - int(sp.legacy_from_fans))
	var from_venue := maxi(0, sp.venue - maxi(int(sp.best_retire_venue), RETIRE_MIN_VENUE - 1)) * LEGACY_PER_VENUE
	return from_fans + from_venue


## Retire from a sport. branch: a sport id from locked_branches() to
## specialize in next (opens its Legacy Tree branch), or "" for none.
func retire(sid: String, branch: String = "") -> bool:
	if not can_retire(sid):
		return false
	var sp: Dictionary = sports[sid]
	var points := legacy_preview(sid)
	sp.legacy_earned += points
	sp.legacy_from_fans = legacy_from_fans_total(sid)
	sp.best_retire_venue = maxi(int(sp.best_retire_venue), sp.venue)
	sp.lifetime_fans += sp.career_fans
	legacy_points += points
	var fade := CASUAL_FADE * (1.0 - _hof_sum(sid, "fade_reduce"))
	sp.casual *= 1.0 - fade
	sp.diehard_spend = DIEHARD_SPEND_AFTER_RETIRE
	sp.reps = 0.0
	sp.equipment = {}
	sp.venue = 1 + int(_hof_sum(sid, "head_start"))
	sp.career_fans = 0.0
	sp.match_timer = 0.0
	sp.playing = false
	sp.results = ""
	sp.times_retired += 1
	stats.retirements += 1
	notify.emit("%s firmware upgraded to v%d.0. +%d Firmware points." % [defs.sport_by_id[sid].name, sp.times_retired + 1, points], "gold")
	if branch != "" and locked_branches().has(branch):
		open_branch(branch)
	retired.emit(sid, points, branch)
	check_achievements()
	return true


# ===========================================================================
# Achievements
# ===========================================================================

func achievement_value(a: Dictionary) -> float:
	match String(a.type):
		"wins": return stats.wins
		"lifetime_money": return lifetime_money
		"unique_fans": return unique_fans()
		"hits": return stats.hits
		"perfect_hits": return stats.perfect_hits
		"scouts": return stats.scouts
		"pets": return stats.get("pets", 0)
		"retirements": return stats.retirements
		"venue": return sports[a.sport].best_venue
		"venue_any":
			var best := 0
			for sid in sports:
				best = maxi(best, int(sports[sid].best_venue))
			return best
		"data_lifetime": return data_lifetime
		"skill": return skill(a.sport)
		_:
			if stats.has(String(a.type)):
				return float(stats[String(a.type)])
		"sports_unlocked":
			var n := 0
			for sid in sports:
				if sports[sid].unlocked:
					n += 1
			return n
	return 0.0


## The next milestone on the unlock path, or {} when everything is open.
func next_milestone() -> Dictionary:
	return defs.milestones[milestone] if milestone < defs.milestones.size() else {}


func check_milestones() -> void:
	while milestone < defs.milestones.size():
		var m: Dictionary = defs.milestones[milestone]
		if achievement_value(m) < float(m.target):
			return
		milestone += 1
		for f in m.unlocks:
			features[f] = true
		milestone_reached.emit(m)
		notify.emit(m.toast, "gold")


func check_achievements() -> void:
	check_milestones()
	for a in defs.achievements:
		if achievements.has(a.id):
			continue
		if achievement_value(a) >= float(a.target):
			achievements[a.id] = true
			achievement_unlocked.emit(a)
			if has("money"):
				notify.emit("Achievement: %s (+%d%% income)" % [a.name, int(HYPE_PER_ACHIEVEMENT * 100)], "gold")
			else:
				notify.emit("Achievement: %s" % a.name, "gold")
			var r: Dictionary = a.get("raises", {})
			if not r.is_empty():
				notify.emit("Level cap raised: %s +%d" % [r.get("label", r.target), int(r.by)], "gold")


# ===========================================================================
# Save / load
# ===========================================================================

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION, "saved_at": Time.get_unix_time_from_system(),
		"money": money, "lifetime_money": lifetime_money, "legacy_points": legacy_points,
		"data": data, "data_lifetime": data_lifetime, "features": features, "milestone": milestone,
		"slot_assign": slot_assign, "sports": sports, "upgrades": upgrades,
		"systems": systems,
		"tree": tree, "branches": branches,
		"achievements": achievements, "buffs": buffs, "stats": stats,
	}


## Merge a save over the defaults so new sports or stats added to the data
## later still get sensible starting values.
func from_dict(d: Dictionary) -> void:
	money = float(d.get("money", money))
	lifetime_money = float(d.get("lifetime_money", 0.0))
	legacy_points = int(d.get("legacy_points", 0))
	upgrades = _int_values(d.get("upgrades", {}))
	if int(d.get("version", 0)) < 3:
		# v2 saves had a free practice slot and automatic matches from the start.
		upgrades["practice_slot"] = int(upgrades.get("practice_slot", 0)) + 1
		upgrades["league"] = 1
	data = float(d.get("data", 0.0))
	data_lifetime = float(d.get("data_lifetime", 0.0))
	milestone = int(d.get("milestone", 0))
	features = {}
	for f in d.get("features", {}):
		features[f] = true
	if int(d.get("version", 0)) < 4:
		# Saves from before the unlock path already had everything open.
		milestone = defs.milestones.size()
		for m in defs.milestones:
			for f in m.unlocks:
				features[f] = true
	var saved_sys: Dictionary = d.get("systems", {})
	for k in saved_sys:
		systems[k] = float(saved_sys[k])
	for id in d.get("tree", {}):
		if defs.tree_node_by_id.has(id):
			tree[id] = true
	for b in d.get("branches", {}):
		branches[b] = true
	achievements = d.get("achievements", {})
	buffs = d.get("buffs", {})
	var saved_stats: Dictionary = d.get("stats", {})
	for k in saved_stats:
		stats[k] = saved_stats[k]
	var saved_sports: Dictionary = d.get("sports", {})
	for sid in saved_sports:
		if not sports.has(sid):
			continue
		var sp: Dictionary = sports[sid]
		for k in saved_sports[sid]:
			sp[k] = saved_sports[sid][k]
		sp.venue = int(sp.venue)
		sp.best_venue = int(sp.best_venue)
		sp.legacy_earned = int(sp.legacy_earned)
		sp.times_retired = int(sp.times_retired)
		sp.swings = int(sp.get("swings", 0))
		sp.playing = false
		sp.equipment = _int_values(sp.equipment)
	slot_assign = []
	for sid in d.get("slot_assign", []):
		slot_assign.append(String(sid) if sports.has(String(sid)) else "")
	while slot_assign.size() < slots_owned():
		slot_assign.append("")
	slot_assign.resize(slots_owned())
	if int(d.get("version", 0)) < 5:
		# Before the lab: the cage was open from the start, and the dog came with the yard.
		features["batting"] = true
		if features.has("shop"):
			features["vision"] = true
		if features.has("money"):
			features["dog"] = true
	# The next milestone is the first one whose unlocks you don't all have.
	milestone = 0
	while milestone < defs.milestones.size():
		var all_in := true
		for f in defs.milestones[milestone].unlocks:
			all_in = all_in and features.has(f)
		if not all_in:
			break
		milestone += 1
	if int(d.get("version", 0)) < 4:
		for sid in sports:
			data_lifetime += float(sports[sid].reps)


static func _int_values(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		out[k] = int(src[k])
	return out
