class_name GameDefs
extends RefCounted
## Loads every data-driven definition from res://data.
## New sports, venues, equipment and perks are added by editing JSON, not code.

var sports: Array = []            # ordered list of sport dicts
var sport_by_id: Dictionary = {}
var venues: Array = []            # index 0 = level 1 (Backyard)
var equipment: Dictionary = {}    # sport id -> Array of item dicts
var upgrades: Array = []
var upgrade_by_id: Dictionary = {}
var tree_nodes: Array = []
var tree_node_by_id: Dictionary = {}
var tree_links: Dictionary = {}     # node id -> Array of linked ids (undirected)
var achievements: Array = []
var milestones: Array = []        # the unlock path, in order (data/milestones.json)
var ticker: Array = []


func _init() -> void:
	sports = _load("res://data/sports.json")
	for s in sports:
		sport_by_id[s.id] = s
	venues = _load("res://data/venues.json")
	equipment = _load("res://data/equipment.json")
	equipment.erase("_comment")
	upgrades = _load("res://data/upgrades.json")
	for u in upgrades:
		upgrade_by_id[u.id] = u
	_load_tree()
	achievements = _load("res://data/achievements.json")
	milestones = _load("res://data/milestones.json")
	ticker = _load("res://data/ticker.json")


func _load_tree() -> void:
	var doc: Dictionary = _load("res://data/legacy_tree.json")
	tree_nodes = doc.get("nodes", [])
	for n in tree_nodes:
		tree_node_by_id[n.id] = n
		if not tree_links.has(n.id):
			tree_links[n.id] = []
	for n in tree_nodes:
		for other in n.links:
			if not tree_node_by_id.has(other):
				push_error("Legacy tree link to unknown node: %s -> %s" % [n.id, other])
				continue
			if not tree_links[n.id].has(other):
				tree_links[n.id].append(other)
			if not tree_links[other].has(n.id):
				tree_links[other].append(n.id)


static func _load(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file: %s" % path)
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed == null:
		push_error("Bad JSON in %s" % path)
		return []
	return parsed


func venue(level: int) -> Dictionary:
	return venues[clampi(level, 1, venues.size()) - 1]


func max_venue() -> int:
	return venues.size()


## Cost of the next level of a leveled item (equipment, upgrade or perk).
## Items either list explicit "costs" or use base_cost * growth^level.
static func item_cost(item: Dictionary, level: int, scale: float = 1.0) -> float:
	if item.has("costs"):
		var costs: Array = item.costs
		if level >= costs.size():
			return INF
		return float(costs[level]) * scale
	return float(item.base_cost) * scale * pow(float(item.growth), level)


static func item_max(item: Dictionary) -> int:
	if item.has("costs"):
		return item.costs.size()
	return int(item.get("max", 1000000))
