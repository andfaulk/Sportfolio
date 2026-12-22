extends SceneTree
## Quick rule checks for the early game and the unlock path. Run:
## Godot --headless --path . --script res://tests/rules_check.gd

func _initialize() -> void:
	var st := GameState.new(GameDefs.new())
	var fails := 0

	# --- A new game: only the Gait Trainer -------------------------------
	st.tick(30.0)
	fails += _check("nothing unlocked at start", st.features.is_empty() and st.milestone == 0)
	fails += _check("no auto bits at start", st.data == 0.0)
	fails += _check("only walking is trainable", st.tracks() == ["walking"])
	fails += _check("games locked at start", not st.start_match("baseball"))
	fails += _check("money upgrades locked at start", not st.buy_upgrade("league"))

	# --- Walking earns bits; 10 bits opens the Shop -------------------------
	var bits := st.manual_practice("walking", 4.0)
	fails += _check("walking bits counted", bits == 4.0 and st.data == 4.0 and st.track_reps("walking") == 4.0)
	st.manual_practice("walking", 4.0)
	st.manual_practice("walking", 4.0)
	st.check_achievements()
	fails += _check("10 bits unlocks the Shop", st.has("shop") and st.milestone == 1)

	# --- Software costs bits; spending keeps skill --------------------------
	var reps_before := st.track_reps("walking")
	fails += _check("Leg Actuators hidden before Gyro", not st.upgrade_visible(st.defs.upgrade_by_id.actuators))
	fails += _check("buy Gyro Stabilizer with bits", st.buy_upgrade("gyro"))
	fails += _check("spending bits keeps skill", st.data == 12.0 - 6.0 and st.track_reps("walking") == reps_before)
	fails += _check("Gyro level feeds the walk", st.upgrade_level("gyro") == 1.0)
	fails += _check("Leg Actuators visible after Gyro", st.upgrade_visible(st.defs.upgrade_by_id.actuators))
	st.data = 8.0
	fails += _check("buy Learning Rate", st.buy_upgrade("learning_rate"))
	fails += _check("Learning Rate adds 25%", is_equal_approx(st.manual_practice("walking", 1.0), 1.25))

	# --- Walk to the finish -> Vision; Vision 5 -> Batting ------------------
	st.stats.walk_finishes = 1
	st.check_achievements()
	fails += _check("first walk opens Vision", st.has("vision") and st.tracks().has("vision"))
	fails += _check("core hidden before batting", not st.upgrade_visible(st.defs.upgrade_by_id.practice_slot))
	st.manual_practice("vision", GameState.reps_for_level(5))
	st.check_achievements()
	fails += _check("Vision 5 opens the Batting Cage", st.has("batting") and st.tracks().has("baseball"))
	fails += _check("Vision widens the timing window", st.timing_mult() > 1.04)
	var b0: float = st.sports.baseball.reps
	st.manual_practice("baseball", 1.0)
	fails += _check("swings count for baseball", st.sports.baseball.swings == 1 and st.sports.baseball.reps > b0)

	# --- Cores --------------------------------------------------------------
	st.data = 200.0
	fails += _check("buy a Processor Core", st.buy_upgrade("practice_slot"))
	fails += _check("core auto-assigned", st.slot_assign == ["walking"])
	fails += _check("core switches off", st.toggle_core("walking") == "off" and st.slot_assign == [""])
	fails += _check("core switches to vision", st.toggle_core("vision") == "on" and st.slot_assign == ["vision"])
	fails += _check("busy when every core works", st.toggle_core("baseball") == "busy")
	var v0 := st.track_reps("vision")
	st.tick(10.0)
	fails += _check("core trains on its own", st.track_reps("vision") > v0 + 9.0)

	# --- Skill 8 opens games; the first win opens money --------------------
	st.sports.baseball.reps = GameState.reps_for_level(8)
	st.check_achievements()
	fails += _check("skill 8 unlocks games", st.has("games"))
	fails += _check("manual game starts", st.start_match("baseball"))
	st.tick(6.0)
	fails += _check("manual game played once", st.stats.matches == 1.0)
	st.tick(30.0)
	fails += _check("no second game without a click", st.stats.matches == 1.0)
	st.stats.wins = maxf(st.stats.wins, 1.0)
	st.check_achievements()
	fails += _check("first win unlocks money and the dog", st.has("money") and st.has("dog"))

	# --- Scout letters say what they offer ---------------------------------
	var offer := st.roll_scout()
	fails += _check("scout offer has text", String(offer.get("offer", "")) != "")
	var m0 := st.money
	st.claim_scout({"kind": "money", "amount": 500.0, "offer": "Sponsor deal"})
	fails += _check("money offer pays", st.money == m0 + 500.0)

	# --- Saves --------------------------------------------------------------
	var d := st.to_dict()
	var st2 := GameState.new(GameDefs.new())
	st2.from_dict(JSON.parse_string(JSON.stringify(d)))
	fails += _check("save round trip", st2.sports.baseball.swings == st.sports.baseball.swings and is_equal_approx(st2.track_reps("vision"), st.track_reps("vision")))
	fails += _check("save keeps unlocks and bits", st2.has("money") and st2.milestone == st.milestone and is_equal_approx(st2.data, st.data))
	var old := d.duplicate(true)
	old.version = 3
	old.erase("features")
	old.erase("milestone")
	var st3 := GameState.new(GameDefs.new())
	st3.from_dict(JSON.parse_string(JSON.stringify(old)))
	fails += _check("old saves get everything unlocked", st3.has("firmware") and st3.next_milestone().is_empty())
	var v4 := d.duplicate(true)
	v4.version = 4
	v4.features = {"shop": true, "games": true, "money": true}
	v4.erase("systems")
	var st4 := GameState.new(GameDefs.new())
	st4.from_dict(JSON.parse_string(JSON.stringify(v4)))
	fails += _check("v4 saves keep batting, gain vision and the dog", st4.has("batting") and st4.has("vision") and st4.has("dog"))
	fails += _check("v4 saves resume at the right milestone", st4.next_milestone().get("id", "") == "money_300")

	print("FAILED %d" % fails if fails > 0 else "ALL PASSED")
	quit(fails)


func _check(name: String, ok: bool) -> int:
	print(("PASS  " if ok else "FAIL  ") + name)
	return 0 if ok else 1
