extends SceneTree
## Headless balance simulation. A simple greedy bot plays for a few hours
## (no hands-on play) and prints when it hits each milestone.
## Run: Godot --headless --path . --script res://tests/balance_sim.gd
## Optional: -- hours=4 retire=1

var state: GameState
var t := 0.0
var log_lines: Array = []


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var hours := float(args.get("hours", "4"))
	var allow_retire: bool = args.get("retire", "1") == "1"

	state = GameState.new(GameDefs.new())
	state.rng.seed = 12345
	state.notify.connect(func(text, _kind): _log(text))

	var checkpoints := [5, 10, 20, 30, 45, 60, 90, 120, 180, 240, 360, 480]
	var next_cp := 0
	var dt := 0.5
	while t < hours * 3600.0:
		state.tick(dt)
		t += dt
		if int(t * 2) % 2 == 0:
			_bot(allow_retire)
		if next_cp < checkpoints.size() and t >= checkpoints[next_cp] * 60.0:
			_snapshot()
			next_cp += 1
	print("\n".join(log_lines))
	quit()


func _log(text: String) -> void:
	log_lines.append("[%s] %s" % [Num.duration(t), text])


func _snapshot() -> void:
	var parts := []
	for sid in state.sports:
		var sp: Dictionary = state.sports[sid]
		if sp.unlocked:
			parts.append("%s sk%d v%d fans %s" % [sid, state.skill(sid), sp.venue, Num.fmt(sp.casual + sp.diehard)])
	_log("SNAPSHOT money %s, income %s/s, unique fans %s | %s" % [
		Num.money(state.money), Num.money(state.total_income()), Num.fmt(state.unique_fans()), ", ".join(parts)])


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
			if state.sports[s.id].unlocked:
				unlocked.append(s.id)
		unlocked.sort_custom(func(a, b): return state.venue_skill_req(a) - state.skill(a) > state.venue_skill_req(b) - state.skill(b))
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
				if lvl >= GameDefs.item_max(item):
					continue
				var c := GameDefs.item_cost(item, lvl, float(s.cost_scale))
				if c < best_cost:
					best_cost = c
					best = {"kind": "equip", "sid": s.id, "id": item.id}
		for u in state.defs.upgrades:
			var lvl := int(state.upgrades.get(u.id, 0))
			if lvl >= GameDefs.item_max(u):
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
			if best.id == "practice_slot":
				_log("Bought practice slot %d" % state.slots_owned())
		if state.money == before:
			break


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
