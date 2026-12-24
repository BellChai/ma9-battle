extends RefCounted
## Pure command-relationship registry used by the battle logic.
## It knows nothing about arrows, drawing, mouse input or battle turns.
##
## _links maps a source unit id to {"kind": String, "target_id": String}.
## One source has at most one outgoing relationship.  A kind's "scope"
## decides which targets it accepts: "ally" or "enemy".  More kinds can be
## registered later without touching the registry or its storage.

const GUARD := "guard"
const ATTACK := "attack"

var _kinds: Dictionary = {}
var _links: Dictionary = {}


func _init() -> void:
	register_kind(GUARD, {"scope": "ally"})
	register_kind(ATTACK, {"scope": "enemy"})


func register_kind(kind: String, spec: Dictionary) -> void:
	_kinds[kind] = spec.duplicate(true)


func kinds() -> Array:
	return _kinds.keys()


func clear_all() -> void:
	_links.clear()


func _alive(unit: Dictionary) -> bool:
	return not unit.is_empty() and bool(unit.get("alive", true))


func kind_for_pair(source: Dictionary, target: Dictionary) -> String:
	# Pick the first registered kind whose scope accepts this pair.  Team is
	# currently the only filter; the UI never hard-codes guard/attack either.
	if source.is_empty() or target.is_empty() or not _alive(source) or not _alive(target):
		return ""
	if str(source.get("id", "")) == str(target.get("id", "")):
		return ""
	var same_team := str(source.get("team", "")) == str(target.get("team", ""))
	for kind in _kinds:
		var scope: String = str(_kinds[kind].get("scope", ""))
		if (scope == "ally" and same_team) or (scope == "enemy" and not same_team):
			return str(kind)
	return ""


func set_link(source: Dictionary, target: Dictionary) -> bool:
	var kind := kind_for_pair(source, target)
	if kind == "":
		return false
	_links[str(source.id)] = {"kind": kind, "target_id": str(target.id)}
	return true


func clear(source_id: String) -> void:
	_links.erase(source_id)


func remove_unit(unit_id: String) -> void:
	# A dead unit loses its own command and every command that pointed at it.
	_links.erase(unit_id)
	var doomed: Array[String] = []
	for source_id in _links:
		if str(_links[source_id].target_id) == unit_id:
			doomed.append(str(source_id))
	for source_id in doomed:
		_links.erase(source_id)


func get_link(source_id: String) -> Dictionary:
	if not _links.has(source_id):
		return {}
	return _links[source_id].duplicate(true)


func has_link(source_id: String) -> bool:
	return _links.has(source_id)


func links() -> Array[Dictionary]:
	# Stable order makes arrow fan-outs and tests deterministic.
	var ids: Array = _links.keys()
	ids.sort()
	var out: Array[Dictionary] = []
	for source_id in ids:
		var link: Dictionary = _links[source_id]
		out.append({"source_id": str(source_id), "kind": str(link.kind), "target_id": str(link.target_id)})
	return out


func guard_groups() -> Array[Dictionary]:
	# One protection group per guard target, built purely from live commands.
	var groups: Dictionary = {}
	for link in links():
		if str(link.kind) != GUARD:
			continue
		var target_id := str(link.target_id)
		if not groups.has(target_id):
			groups[target_id] = []
		groups[target_id].append(str(link.source_id))
	var target_ids: Array = groups.keys()
	target_ids.sort()
	var out: Array[Dictionary] = []
	for target_id in target_ids:
		out.append({"protected_id": str(target_id), "protector_ids": groups[target_id]})
	return out


func prune_to_units(units: Array) -> void:
	# Drop relationships whose endpoint vanished or is no longer alive.
	var by_id: Dictionary = {}
	for unit in units:
		by_id[str(unit.id)] = unit
	var source_ids: Array = _links.keys()
	for source_id in source_ids:
		var link: Dictionary = _links[source_id]
		var source: Dictionary = by_id.get(str(source_id), {})
		var target: Dictionary = by_id.get(str(link.target_id), {})
		if kind_for_pair(source, target) != str(link.kind):
			_links.erase(source_id)
