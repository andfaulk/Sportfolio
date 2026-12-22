class_name SportPanel
extends PanelContainer
## Right-hand panel: everything about the selected sport. Built once per
## sport selection, refreshed ~10 times a second.

signal request_retire(sport_id: String)

var sport_id := "baseball"
var buy_count := 1

var _tabs: HBoxContainer
var _tab_buttons: Dictionary = {}
var _body: VBoxContainer
var _refs: Dictionary = {}
var _rows: Array = []      # {kind, item, name, btn}


func _ready() -> void:
	custom_minimum_size = Vector2(440, 0)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)
	_tabs = HBoxContainer.new()
	outer.add_child(_tabs)
	for s in Game.defs.sports:
		var b := UiKit.button(s.name, select.bind(s.id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		_tabs.add_child(b)
		_tab_buttons[s.id] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_body)
	Game.state.sport_unlocked.connect(func(_sid): _build())
	Game.state.retired.connect(func(_a, _b, _c): _build())
	Game.state.match_played.connect(_on_match)
	select(sport_id)


func select(sid: String) -> void:
	var changed := sid != sport_id
	sport_id = sid
	for k in _tab_buttons:
		_tab_buttons[k].button_pressed = k == sid
	_build()
	if changed:
		Juice.appear(_body, 0.97)


func _build() -> void:
	for c in _body.get_children():
		c.queue_free()
	_refs.clear()
	_rows.clear()
	var st := Game.state
	var s: Dictionary = Game.defs.sport_by_id[sport_id]
	var sp: Dictionary = st.sports[sport_id]

	var header := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture = Art.tex("icon_%s" % sport_id)
	if icon.texture != null:
		header.add_child(icon)
	var title := VBoxContainer.new()
	title.add_child(UiKit.label(s.name, 24))
	title.add_child(UiKit.label("Tier %d  ·  pool %s fans  ·  $%s per fan" % [s.tier, Num.fmt(s.pool), Num.fmt(s.spend)], 12, UiKit.TEXT_DIM))
	header.add_child(title)
	_body.add_child(header)
	_body.add_child(UiKit.label(s.blurb, 13, UiKit.TEXT_DIM))

	if not sp.unlocked:
		_build_locked(s)
		return

	# --- Skill / practice
	var skill := UiKit.section("Skill")
	_refs.skill = UiKit.label()
	skill.add_child(_refs.skill)
	_refs.skill_bar = UiKit.bar(Color("#3498db"))
	skill.add_child(_refs.skill_bar)
	_refs.practice = UiKit.button("", _toggle_practice)
	skill.add_child(_refs.practice)
	_body.add_child(skill)

	# --- Venue
	var venue := UiKit.section("Venue")
	_refs.venue = UiKit.label()
	venue.add_child(_refs.venue)
	_refs.climb = UiKit.button("", _on_climb)
	venue.add_child(_refs.climb)
	_body.add_child(venue)

	# --- Matches
	var matches := UiKit.section("Matches")
	_refs.match = UiKit.label()
	matches.add_child(_refs.match)
	_refs.match_bar = UiKit.bar(UiKit.ACCENT, 8)
	matches.add_child(_refs.match_bar)
	_body.add_child(matches)

	# --- Fans
	var fans := UiKit.section("Fans")
	_refs.casual = UiKit.label()
	fans.add_child(_refs.casual)
	_refs.casual_bar = UiKit.bar(Color("#9b59b6"), 8)
	fans.add_child(_refs.casual_bar)
	_refs.diehard = UiKit.label()
	fans.add_child(_refs.diehard)
	_refs.diehard_bar = UiKit.bar(Color("#e67e22"), 8)
	fans.add_child(_refs.diehard_bar)
	_refs.income = UiKit.label("", 16, UiKit.GOOD)
	fans.add_child(_refs.income)
	_body.add_child(fans)

	# --- Equipment
	var equip := UiKit.section("Equipment")
	var amt := HBoxContainer.new()
	amt.add_child(UiKit.label("Buy:", 13, UiKit.TEXT_DIM))
	for n in [1, 10, -1]:
		var b := UiKit.button("Max" if n < 0 else "x%d" % n, _set_buy_count.bind(n))
		b.toggle_mode = true
		b.button_pressed = buy_count == n
		amt.add_child(b)
	equip.add_child(amt)
	for item in Game.defs.equipment.get(sport_id, []):
		equip.add_child(_item_row("equip", item))
	_body.add_child(equip)

	# --- Retirement
	var ret := UiKit.section("Retirement")
	ret.add_child(UiKit.label("Retire to reset this sport's skill, venue and equipment. You keep your diehard fans (they sulk for a while) and some casual fans. You earn Legacy points for the Legacy Tree, and you can choose a new sport to specialize in, which opens its branch.", 12, UiKit.TEXT_DIM))
	_refs.retire = UiKit.button("", func(): request_retire.emit(sport_id), "open")
	ret.add_child(_refs.retire)
	_refs.legacy = UiKit.label("", 12, UiKit.TEXT_DIM)
	ret.add_child(_refs.legacy)
	_body.add_child(ret)
	refresh()


func _build_locked(s: Dictionary) -> void:
	var box := UiKit.section("Locked")
	var cost := Game.state.unlock_cost(s.id)
	box.add_child(UiKit.label("Buy the equipment and the yard space to start playing %s." % s.name, 14))
	box.add_child(UiKit.label("Or retire from another sport and choose to specialize in %s: its Legacy Tree branch opens and you get %s free." % [s.name, s.name], 12, UiKit.TEXT_DIM))
	var b := UiKit.button("Unlock %s for %s" % [s.name, Num.money(cost)], func() -> Variant:
		if not Game.state.unlock_sport(s.id):
			return false
		_build.call_deferred()
		return "-%s" % Num.money(cost), "unlock")
	b.custom_minimum_size = Vector2(0, 44)
	_refs.unlock = b
	_refs.unlock_cost = cost
	box.add_child(b)
	_body.add_child(box)
	refresh()


func _item_row(kind: String, item: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_l := UiKit.label("", 14)
	info.add_child(name_l)
	info.add_child(UiKit.label(item.desc, 12, UiKit.TEXT_DIM))
	row.add_child(info)
	var btn := UiKit.button("", func() -> Variant:
		var st := Game.state
		var before := st.money
		var lvl := int(st.sports[sport_id].equipment.get(item.id, 0))
		if not st.buy_equipment(sport_id, item.id, buy_count):
			return false
		Juice.pop(name_l, 0.15)
		refresh()
		var gained := int(st.sports[sport_id].equipment.get(item.id, 0)) - lvl
		return "+%d Lv  -%s" % [gained, Num.money(before - st.money)], "buy")
	btn.custom_minimum_size = Vector2(110, 0)
	row.add_child(btn)
	_rows.append({"kind": kind, "item": item, "name": name_l, "btn": btn})
	return row


func _on_climb() -> Variant:
	if not Game.state.climb(sport_id):
		return false
	_build.call_deferred()
	return "Welcome to the %s!" % Game.defs.venue(Game.state.sports[sport_id].venue).name


func _set_buy_count(n: int) -> void:
	buy_count = n
	_build()


func _toggle_practice() -> void:
	var st := Game.state
	var idx := st.slot_assign.find(sport_id)
	if idx != -1:
		st.slot_assign[idx] = ""
	else:
		st.practice_sport(sport_id)
	refresh()


func refresh() -> void:
	if not is_inside_tree():
		return
	var st := Game.state
	var sp: Dictionary = st.sports[sport_id]
	if _refs.has("unlock"):
		_refs.unlock.disabled = st.money < _refs.unlock_cost
		return
	if not _refs.has("skill"):
		return
	var s: Dictionary = Game.defs.sport_by_id[sport_id]
	var lvl := st.skill(sport_id)
	var rate := st.reps_rate(sport_id)
	_refs.skill.text = "Level %d   ·   %s %s   ·   +%s/s" % [lvl, Num.fmt(sp.reps), s.rep_noun, Num.fmt(rate)]
	_refs.skill_bar.value = st.skill_progress(sport_id)
	var practicing := st.slot_assign.has(sport_id)
	if practicing:
		_refs.practice.text = "Practicing (uses 1 of %d slots) - click to stop" % st.slots_owned()
	elif st.slot_assign.has(""):
		_refs.practice.text = "Start practicing (%d free slot%s)" % [st.slot_assign.count(""), "" if st.slot_assign.count("") == 1 else "s"]
	else:
		_refs.practice.text = "Practice here instead of %s" % Game.defs.sport_by_id[st.slot_assign[0]].name

	var v: Dictionary = Game.defs.venue(sp.venue)
	_refs.venue.text = "%s  ·  you can reach %s of %s fans" % [v.name, Num.pct(v.reach), s.name]
	if sp.venue >= Game.defs.max_venue():
		_refs.climb.text = "Top venue reached"
		_refs.climb.disabled = true
	else:
		var nv: Dictionary = Game.defs.venue(sp.venue + 1)
		var req := st.venue_skill_req(sport_id)
		_refs.climb.text = "Climb to %s  ·  Skill %d%s  ·  %s" % [nv.name, req, " ✓" if lvl >= req else " ✗", Num.money(st.venue_cost(sport_id))]
		_refs.climb.disabled = not st.can_climb(sport_id)

	_refs.match.text = "Win chance %s  ·  match every %.1fs  ·  %s fans per win\nRecent: %s" % [
		Num.pct(st.win_chance(sport_id)), st.match_time(sport_id), Num.fmt(st.fans_per_win(sport_id)), sp.results if sp.results != "" else "-"]
	_refs.match_bar.value = sp.match_timer / st.match_time(sport_id)

	var ccap := st.casual_cap(sport_id)
	var dcap := st.diehard_cap(sport_id)
	_refs.casual.text = "Casual  %s / %s" % [Num.fmt(sp.casual), Num.fmt(ccap)]
	_refs.casual_bar.value = minf(1.0, sp.casual / ccap)
	var sulk := "" if sp.diehard_spend >= 1.0 else "  (sulking: spend %s)" % Num.pct(sp.diehard_spend)
	_refs.diehard.text = "Diehard  %s / %s%s" % [Num.fmt(sp.diehard), Num.fmt(dcap), sulk]
	_refs.diehard_bar.value = minf(1.0, sp.diehard / dcap)
	_refs.income.text = "Income  %s/s" % Num.money(st.income(sport_id))

	if st.can_retire(sport_id):
		_refs.retire.text = "Retire from %s  ·  +%d Legacy points" % [s.name, st.legacy_preview(sport_id)]
		_refs.retire.disabled = false
	else:
		_refs.retire.text = "Reach %s to retire" % Game.defs.venue(GameState.RETIRE_MIN_VENUE).name
		_refs.retire.disabled = true
	_refs.legacy.text = "Retired %d times  ·  %d Legacy points earned from %s" % [sp.times_retired, sp.legacy_earned, s.name]

	for r in _rows:
		var item: Dictionary = r.item
		var lvl_i := int(sp.equipment.get(item.id, 0))
		var b := GameState.bulk(item, lvl_i, float(s.cost_scale), buy_count, st.money)
		r.name.text = "%s  (Lv %d)" % [item.name, lvl_i]
		if lvl_i >= GameDefs.item_max(item):
			r.btn.text = "MAX"
			r.btn.disabled = true
		else:
			var n: int = maxi(1, b.n)
			r.btn.text = "%s%s" % ["x%d  " % n if n > 1 else "", Num.money(b.cost)]
			r.btn.disabled = b.n == 0 or b.cost > st.money


func _on_match(sid: String, won: bool, _fans: float) -> void:
	if sid != sport_id or not _refs.has("match"):
		return
	Juice.flash(_refs.match, Color(0.8, 1.6, 0.8) if won else Color(1.6, 0.8, 0.8))
	if won:
		Juice.pop(_refs.casual, 0.04)
