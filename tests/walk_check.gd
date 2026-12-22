extends SceneTree
## Tunes the Gait Trainer: a simulated "decent human" (reacts 0.22 s late,
## leans in proportion to the wobble, steps when roughly upright) walks the course
## with no upgrades and with every movement upgrade maxed. Upgrades should make
## it noticeably easier: far fewer falls and a much faster finish.
## Run: Godot --headless --path . --script res://tests/walk_check.gd

const RUNS := 12
const DT := 1.0 / 60.0
const REACTION := 0.22
const MAX_TIME := 300.0


func _initialize() -> void:
	var fails := 0
	var results := {}
	for lvl in [0, 1, 3, 5]:
		var falls := 0.0
		var time := 0.0
		var finished := 0
		for r in RUNS:
			var res := _run(lvl, 1000 + r)
			falls += res.falls
			time += res.time
			finished += 1 if res.done else 0
		results[lvl] = {"falls": falls / RUNS, "time": time / RUNS, "finished": finished}
		print("upgrades Lv %d: finished %d/%d, avg falls %.1f, avg time %.0fs" % [lvl, finished, RUNS, falls / RUNS, time / RUNS])
	fails += _check("no upgrades: clumsy (5+ falls a run)", results[0].falls >= 5.0)
	fails += _check("one level each: finishable", results[1].finished == RUNS)
	fails += _check("maxed upgrades: under 0.5 falls a run", results[5].falls <= 0.5)
	fails += _check("maxed upgrades: 3x faster than level 1", results[5].time * 3.0 <= results[1].time)
	fails += _check("each level is easier", results[3].time < results[1].time and results[5].time < results[3].time)
	print("FAILED %d" % fails if fails > 0 else "ALL PASSED")
	quit(fails)


func _run(lvl: int, seed: int) -> Dictionary:
	var w := WalkSim.new()
	w.rng.seed = seed
	w.gyro = lvl
	w.stride_lvl = lvl
	w.balance = lvl
	var t := 0.0
	var falls := 0
	var history := []   # (tilt, vel) samples, so the bot sees the past
	while t < MAX_TIME:
		history.append([w.tilt, w.vel])
		var lag := int(REACTION / DT)
		var seen: Array = history[maxi(0, history.size() - 1 - lag)]
		var input := clampf(-(1.5 * float(seen[0]) + 0.8 * float(seen[1])), -1.0, 1.0)
		if w.update(DT, input) == "fell":
			falls += 1
		if absf(seen[0]) < 0.15 and absf(seen[1]) < 0.5:
			var r := w.step()
			if r.get("event", "") == "finish":
				return {"falls": falls, "time": t, "done": true}
		t += DT
	return {"falls": falls, "time": t, "done": false}


func _check(name: String, ok: bool) -> int:
	print(("PASS  " if ok else "FAIL  ") + name)
	return 0 if ok else 1
