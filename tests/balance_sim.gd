extends SceneTree
## Headless balance simulation. A greedy bot plays for a few hours and
## prints when it hits each milestone. Until it owns automation it plays by
## hand like a person would: walks the Gait Trainer until it finishes once,
## tracks targets in the Vision Lab until batting opens, then swings in the
## cage and starts pickup games from the panel.
## Run: Godot --headless --path . --script res://tests/balance_sim.gd
## Optional: -- hours=4 retire=1 active_min=60

var state: GameState
var t := 0.0
var log_lines: Array = []
var active_min := 60.0      # minutes of hands-on play before the bot goes idle
var _swing_cd := 0.0
var _walk_t := 0.0          # seconds into the current walk
var _lock_cd := 0.0
var _match_cd := 0.0

const SWING_EVERY := 1.7    # seconds per pitch, including the wait
const AVG_SWING_XP := 1.9   # average XP quality of a decent player's swing
## Seconds a decent player needs to walk the course, by movement upgrade
## level (from tests/walk_check.gd).
const WALK_TIME := [180.0, 55.0, 35.0, 22.0, 16.0, 12.0]
const LOCK_EVERY := 2.6     # seconds per vision lock at no upgrades


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var hours := float(args.get("hours", "4"))
	var allow_retire: bool = args.get("retire", "1") == "1"
	active_min = float(args.get("active_min", "60"))

	state = GameState.new(GameDefs.new())
	state.rng.seed = 12345
	state.notify.connect(func(text, _kind): _log(text))
	state.milestone_reached.connect(func(m): _log(">>> MILESTONE %s: unlocked %s" % [m.id, m.reward]))

	var checkpoints := [1, 2, 5, 10, 20, 30, 45, 60, 90, 120, 180, 240, 360, 480]
	var next_cp := 0
	var dt := 0.5
	while t < hours * 3600.0:
		state.tick(dt)
		t += dt
		if t < active_min * 60.0:
			_hands_on(dt)
		if int(t * 2) % 2 == 0:
			_bot(allow_retire)
		if next_cp < checkpoints.size() and t >= checkpoints[next_cp] * 60.0:
			_snapshot()
			next_cp += 1
	print("\n".join(log_lines))
	quit()


func _hands_on(dt: float) -> void:
	# Start a pickup game whenever none is running (a short reaction delay).
	if not state.has_league():
		_match_cd -= dt
		for s in state.defs.sports:
			if state.sports[s.id].unlocked and not state.sports[s.id].playing and _match_cd <= 0.0:
				state.start_match(s.id)
				_match_cd = 1.5
	# Walk until the course is finished once, then train vision until the
	# cage opens, then bat (or train vision when baseball has a core).
	if not state.has("vision") or state.stats.walk_finishes < 1:
		_walk(dt)
	elif not state.has("batting") or state.slot_assign.has("baseball"):
		_vision(dt)
	else:
		_bat(dt)


func _walk(dt: float) -> void:
	var lvl := int(minf(minf(state.upgrade_level("gyro"), state.upgrade_level("stride")), state.upgrade_level("balance")))
	var lvl_avg := int((state.upgrade_level("gyro") + state.upgrade_level("stride") + state.upgrade_level("balance")) / 3.0)
	var course: float = WALK_TIME[clampi(maxi(lvl, lvl_avg - 1), 0, 5)]
	var steps := WalkSim.total_len() / (0.5 * (1.0 + 0.2 * state.upgrade_level("stride")))
	# Step bits arrive evenly through the walk; checkpoints and the finish at the end.
	state.manual_practice("walking", 0.6 * steps * dt / course)
	_walk_t += dt
	if _walk_t >= course:
		_walk_t = 0.0
		state.manual_practice("walking", 2.0 * 4.0 + 12.0)   # two checkpoints and the finish (WalkTrainer)
		state.stats.walk_finishes += 1


func _vision(dt: float) -> void:
	_lock_cd -= dt
	if _lock_cd > 0.0:
		return
	_lock_cd = LOCK_EVERY / (1.0 + 0.12 * state.upgrade_level("lens") + 0.08 * state.upgrade_level("prediction"))
	state.manual_practice("vision", 1.5 * 1.5)   # LOCK_BITS with a typical combo (VisionTrainer)
	state.stats.locks += 1


func _bat(dt: float) -> void:
	_swing_cd -= dt
	if _swing_cd > 0.0:
		return
	_swing_cd = SWING_EVERY
	state.manual_practice("baseball", AVG_SWING_XP * minf(1.3, state.timing_mult()))


func _log(text: String) -> void:
	log_lines.append("[%s] %s" % [Num.duration(t), text])


func _snapshot() -> void:
	var parts := []
	for sid in state.sports:
		var sp: Dictionary = state.sports[sid]
		if sp.unlocked:
			parts.append("%s sk%d v%d fans %s" % [sid, state.skill(sid), sp.venue, Num.fmt(sp.casual + sp.diehard)])
	_log("SNAPSHOT bits %s, money %s, income %s/s, unique fans %s | %s" % [
		Num.fmt(state.data), Num.money(state.money), Num.money(state.total_income()), Num.fmt(state.unique_fans()), ", ".join(parts)])


func _bot(allow_retire: bool) -> void:
	# 1. Unlock sports and climb venues whenever possible.
	for s in state.defs.sports:
		if not state.sports[s.id].unlocked and state.money >= state.unlock_cost(s.id):
			state.unlock_sport(s.id)
		if state.can_climb(s.id):
			state.climb(s.id)
	# 2. Every 30s, train the sports that are furthest below their next skill requirement.
	if int(t) % 30 == 0:
		var unlocked := []
		for s in state.defs.sports:
			if state.track_open(s.id):
				unlocked.append(s.id)
		unlocked.sort_custom(func(a, b): return state.venue_skill_req(a) - state.skill(a) > state.venue_skill_req(b) - state.skill(b))
		for a in GameState.ABILITIES:
			if state.track_open(a.id):
				unlocked.append(a.id)
		for i in state.slot_assign.size():
			state.slot_assign[i] = unlocked[i] if i < unlocked.size() else ""
	# 3. Retire when the next venue is far out of reach.
	if allow_retire:
		for s in state.defs.sports:
			var sid: String = s.id
			var last: int = state.sports[sid].get("last_legacy", 0)
			if state.can_retire(sid) and state.legacy_preview(sid) >= maxi(4, last) \
					and state.venue_cost(sid) > (state.money + state.total_income() * 1200.0):
				state.sports[sid].last_legacy = state.legacy_preview(sid)
				var choices := state.locked_branches()
				state.retire(sid, choices[0] if choices.size() > 0 else "")
				_spend_legacy()
	# 4. Save up if an unlock or climb is within 3 minutes of income.
	var goal := INF
	for s in state.defs.sports:
		if not state.sports[s.id].unlocked:
			goal = minf(goal, state.unlock_cost(s.id))
		elif state.skill(s.id) >= state.venue_skill_req(s.id):
			goal = minf(goal, state.venue_cost(s.id))
	var reserve := goal if goal - state.money < state.total_income() * 180.0 else 0.0
	# 5. Buy the cheapest item that leaves the reserve intact.
	while true:
		var best := {}
		var best_cost := INF
		for s in state.defs.sports:
			if not state.sports[s.id].unlocked:
				continue
			for item in state.defs.equipment[s.id]:
				var lvl := int(state.sports[s.id].equipment.get(item.id, 0))
				if lvl >= state.item_cap(item, s.id):
					continue
				var c := GameDefs.item_cost(item, lvl, float(s.cost_scale))
				if c < best_cost:
					best_cost = c
					best = {"kind": "equip", "sid": s.id, "id": item.id}
		for u in state.defs.upgrades:
			var lvl := int(state.upgrades.get(u.id, 0))
			if GameState.uses_data(u) or not state.upgrade_visible(u) or lvl >= state.item_cap(u):
				continue
			var c := GameDefs.item_cost(u, lvl)
			if c < best_cost:
				best_cost = c
				best = {"kind": "upgrade", "id": u.id}
		if best.is_empty() or state.money - best_cost < reserve:
			break
		var before := state.money
		if best.kind == "equip":
			state.buy_equipment(best.sid, best.id)
		else:
			state.buy_upgrade(best.id)
			if best.id in ["practice_slot", "league"]:
				_log("Bought %s (Lv %d)" % [best.id, state.upgrades[best.id]])
		if state.money == before:
			break
	# 6. Software: spend data bits on the cheapest visible item, always.
	while true:
		var best_id := ""
		var best_c := INF
		for u in state.defs.upgrades:
			var lvl := int(state.upgrades.get(u.id, 0))
			if not GameState.uses_data(u) or not state.upgrade_visible(u) or lvl >= state.item_cap(u):
				continue
			var c := GameDefs.item_cost(u, lvl)
			if c < best_c:
				best_c = c
				best_id = u.id
		if best_id == "" or best_c > state.data:
			break
		state.buy_upgrade(best_id)
		if best_id == "practice_slot":
			_log("Bought processor core (Lv %d)" % state.upgrades[best_id])


## Buy the cheapest available Legacy Tree nodes until out of points.
func _spend_legacy() -> void:
	while true:
		var best := ""
		var best_cost := 1 << 30
		for n in state.defs.tree_nodes:
			if state.node_state(n.id) == "available" and int(n.cost) < best_cost:
				best = n.id
				best_cost = int(n.cost)
		if best == "":
			break
		state.buy_node(best)
	_log("Legacy Tree: %d nodes owned, %d points left" % [state.tree.size(), state.legacy_points])
