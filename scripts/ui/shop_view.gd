class_name ShopView
extends VBoxContainer
## The Shop: every purchase in one place. Tabs appear as they unlock:
## Software (costs data bits), then Upgrades and each sport's robot parts
## (cost money), then New Sports. Items only appear once their "needs" are met,
## and a sport's parts list shows what's unlocked plus the next one coming.

signal sport_bought(sport_id: String)

const CONTENT_H := 420.0
const BUY_COUNTS := [1, 5, 10, 100, -1]

static var buy_count := 1   # remembered between visits

var tab := "software"
var _tabs: HBoxContainer
var _amounts: HBoxContainer
var _content: VBoxContainer
var _rows: Array = []   # {kind, item, sid, name, desc, btn}


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_tabs = HBoxContainer.new()
	add_child(_tabs)
	_amounts = HBoxContainer.new()
	_amounts.alignment = BoxContainer.ALIGNMENT_END
	add_child(_amounts)
	var scroll := ScrollContainer.new()
	# Short while there are only a few Software items; full height once money unlocks.
	scroll.custom_minimum_size = Vector2(0, CONTENT_H if Game.state.has("money") else 170.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_content)
	_build()


func _tab_list() -> Array:
	var st := Game.state
	var out := [["software", "Software"]]
	if not st.has("money"):
		return out
	out.append(["upgrades", "Upgrades"])
	var any_locked := false
	for s in Game.defs.sports:
		if st.sports[s.id].unlocked:
			out.append([s.id, "%s parts" % s.name])
		else:
			any_locked = true
	if any_locked and st.has("new_sports"):
		out.append(["sports", "New Sports"])
	return out


func select(t: String) -> void:
	tab = t
	_build()
	Juice.appear(_content, 0.97)


func _build() -> void:
	for box in [_tabs, _amounts, _content]:
		for c in box.get_children():
			c.queue_free()
	_rows.clear()
	var tabs := _tab_list()
	var valid := false
	for pair in tabs:
		valid = valid or pair[0] == tab
	if not valid:
		tab = "software"
	for pair in tabs:
		var b := UiKit.button(pair[1], select.bind(pair[0]))
		b.toggle_mode = true
		b.button_pressed = pair[0] == tab
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.add_child(b)
	_amounts.visible = tab != "sports" and Game.state.has("money")   # bulk buying comes later
	_amounts.add_child(UiKit.label("Buy:", 13, UiKit.TEXT_DIM))
	for n in BUY_COUNTS:
		var b := UiKit.button("Max" if n < 0 else "x%d" % n, func():
			buy_count = n
			_build())
		b.toggle_mode = true
		b.button_pressed = buy_count == n
		b.custom_minimum_size.x = 52
		_amounts.add_child(b)
	match tab:
		"software": _build_upgrades(true)
		"upgrades": _build_upgrades(false)
		"sports": _build_sports()
		_: _build_equipment(tab)
	refresh()


func _build_upgrades(software: bool) -> void:
	var st := Game.state
	var hidden := 0
	for u in Game.defs.upgrades:
		if GameState.uses_data(u) != software:
			continue
		if not st.upgrade_visible(u):
			hidden += 1
			continue
		_content.add_child(_row("upgrade", u, "", func() -> Variant:
			var before := st.wallet(u)
			var lvl := int(st.upgrades.get(u.id, 0))
			if not st.buy_upgrade(u.id, buy_count):
				return false
			var gained := int(st.upgrades.get(u.id, 0)) - lvl
			_build.call_deferred()   # buying can reveal the next item
			return "%s-%s" % ["+%d Lv  " % gained if gained > 1 else "", _price(u, before - st.wallet(u))]))
	if hidden > 0:
		_content.add_child(UiKit.label("More to discover...", 13, UiKit.TEXT_DIM))


func _build_equipment(sid: String) -> void:
	var st := Game.state
	var shown_locked := false
	for item in Game.defs.equipment.get(sid, []):
		# Show unlocked parts plus the next locked one, so there's always a goal.
		if st.skill(sid) < int(item.get("unlock_skill", 0)):
			if shown_locked:
				break
			shown_locked = true
		_content.add_child(_row("equip", item, sid, func() -> Variant:
			var before := st.money
			var lvl := int(st.sports[sid].equipment.get(item.id, 0))
			if not st.buy_equipment(sid, item.id, buy_count):
				return false
			var gained := int(st.sports[sid].equipment.get(item.id, 0)) - lvl
			return "+%d Lv  -%s" % [gained, Num.money(before - st.money)]))


func _build_sports() -> void:
	for s in Game.defs.sports:
		if Game.state.sports[s.id].unlocked:
			continue
		var item := {"id": s.id, "name": s.name, "desc": s.blurb}
		_content.add_child(_row("sport", item, s.id, func() -> Variant:
			var cost := Game.state.unlock_cost(s.id)
			if not Game.state.unlock_sport(s.id):
				return false
			sport_bought.emit(s.id)
			_build.call_deferred()
			return "-%s" % Num.money(cost)))


func _row(kind: String, item: Dictionary, sid: String, on_buy: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon_key := "icon_%s" % (sid if kind == "sport" else item.id)
	var tex := Art.tex(icon_key)
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.custom_minimum_size = Vector2(36, 36)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		row.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_l := UiKit.label(item.name, 15)
	info.add_child(name_l)
	var d := UiKit.label(item.desc, 12, UiKit.TEXT_DIM)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 380
	info.add_child(d)
	row.add_child(info)
	var btn := UiKit.button("", func() -> Variant:
		var r: Variant = on_buy.call()
		if not (r is bool and r == false):
			Juice.pop(name_l, 0.15)
			refresh()
		return r, "unlock" if kind == "sport" else "buy")
	btn.custom_minimum_size = Vector2(150, 40)
	row.add_child(btn)
	_rows.append({"kind": kind, "item": item, "sid": sid, "name": name_l, "desc": d, "btn": btn})
	return row


## "Lv 17 / 25", or just "Lv 17" for items with no cap.
static func _lv(lvl: int, cap: int) -> String:
	return "Lv %d" % lvl if cap >= 1000000 else "Lv %d / %d" % [lvl, cap]


func refresh() -> void:
	var st := Game.state
	for r in _rows:
		var item: Dictionary = r.item
		match r.kind:
			"upgrade":
				var lvl := int(st.upgrades.get(item.id, 0))
				var cap := st.item_cap(item)
				var desc: String = item.desc
				if item.effect == "offline_cap":
					desc += "  Now: %s." % Num.duration(st.offline_cap_seconds())
				if cap == 1 and GameDefs.item_max(item) == 1:
					r.name.text = item.name
				else:
					r.name.text = "%s  (%s)" % [item.name, _lv(lvl, cap)]
				if lvl >= cap:
					r.btn.text = "OWNED" if cap == 1 else "MAX"
					var hint := st.cap_hint(item)
					if hint != "":
						r.btn.tooltip_text = "Raise the cap: %s." % hint
					r.btn.disabled = true
				else:
					_set_price(r, item, lvl, 1.0, cap)
				r.desc.text = desc
			"equip":
				var s: Dictionary = Game.defs.sport_by_id[r.sid]
				var lvl_i := int(st.sports[r.sid].equipment.get(item.id, 0))
				var hard := st.item_hard_max(item)
				var cap := st.item_cap(item, r.sid)
				var unlock := int(item.get("unlock_skill", 0))
				var desc: String = item.desc
				if st.skill(r.sid) < unlock:
					r.name.text = "%s  (locked)" % item.name
					r.btn.text = "Skill %d" % unlock
					r.btn.disabled = true
				else:
					r.name.text = "%s  (%s)" % [item.name, _lv(lvl_i, cap)]
					if lvl_i >= cap:
						r.btn.text = "MAX"
						r.btn.disabled = true
						if cap < hard:
							r.btn.text = "Skill %d" % (lvl_i + unlock)
							r.btn.tooltip_text = "More levels at %s skill %d." % [s.name, lvl_i + unlock]
						else:
							var hint := st.cap_hint(item)
							if hint != "":
								r.btn.tooltip_text = "Raise the cap: %s." % hint
					else:
						_set_price(r, item, lvl_i, float(s.cost_scale), cap)
				r.desc.text = desc
			"sport":
				var cost := st.unlock_cost(r.sid)
				r.btn.text = "Buy  %s" % Num.money(cost)
				r.btn.disabled = st.money < cost


## "12 bits" for Software, "$12" for everything else.
static func _price(item: Dictionary, cost: float) -> String:
	return "%s bits" % Num.fmt(cost) if GameState.uses_data(item) else Num.money(cost)


func _set_price(r: Dictionary, item: Dictionary, lvl: int, scale: float, cap: int) -> void:
	var wallet := Game.state.wallet(item)
	var b := GameState.bulk(item, lvl, scale, buy_count, wallet, cap)
	var n: int = maxi(1, b.n)
	r.btn.text = "%s%s" % ["x%d  " % n if n > 1 else "", _price(item, b.cost)]
	r.btn.disabled = b.n == 0 or b.cost > wallet
