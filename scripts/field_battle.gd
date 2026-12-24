extends Node2D
## ma9-battle auto-battle demo.
## Turn order is still computed from the ATB rules (agility is preserved),
## but it is precomputed 20 steps ahead and shown as an order table instead of gauges.
## Each turn is: roll intent -> optional extra self-action -> maybe move -> check range -> cast or pass.

signal resolved(victory: bool)

const Cfg = preload("res://scripts/battle_config.gd")
const Visual = preload("res://scripts/katherine_visual.gd")
const SlimeVisual = preload("res://scripts/slime_visual.gd")
const DamageText = preload("res://scripts/damage_number.gd")
const Relations = preload("res://scripts/combat_relations.gd")
const RelationArrows = preload("res://scripts/relation_arrows.gd")
const PauseOrnaments = preload("res://scripts/pause_ornaments.gd")
const GRETA_TEXTURE = preload("res://assets/characters/greta.png")
const JUDITH_TEXTURE = preload("res://assets/characters/judith.png")
const CAT_SHEET = preload("res://assets/effects/cat_sheet.png")
const DRAGON_SHEET = preload("res://assets/effects/dragon_sheet.png")

var mode := "deploy" # deploy / battle / ended
var won := false
var units: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var actor := ""
var resolution := false
var round_clock := 0.0
var battle_clock := 0.0
var dust_clock := 0.0
var action_count := 0
var greta_dragon_count := 0

# The next 20 actions, computed from the same ATB rules as the old gauge.
var order_queue: Array[String] = []
var _order_anim_active := false
var _order_anim_progress := 1.0
var _order_anim_old: Array[String] = []
var _order_anim_new: Array[String] = []
var _order_anim_targets: Array[int] = []
var _order_anim_survivors := 0

# Protection assignments: protector id -> {point, protected_id, protected_name}
var guard_assignments: Dictionary = {}
var relations: RefCounted
var planning_phase := "" # "" during deployment, "initial" during pre-battle command setup
var tactical_pause := false
var pause_after_turn_requested := false
var pause_fx_amount := 0.0
var _pause_exiting := false
var _pause_fx_tween: Tween
var _relation_drag_source := ""
var _relation_drag_pos := Vector2.ZERO
var _relation_drag_origin := Vector2.ZERO
var _relation_hover_target := ""
var _active_move_pushes: Array[Dictionary] = []
var _active_move_next_push := 0

var katherine_visual: Node
var greta_visual: Node
var judith_visual: Node
var k_body: Node2D
var g_body: Node2D
var j_body: Node2D

var banner_text := ""
var battle_log: Array[Dictionary] = []
var dragging_id := ""
var hovered_id := ""

# Transient visual effect state
var _thrusts: Array[Dictionary] = []
var _support_fx: Dictionary = {}
var _visual_offsets: Dictionary = {}
var _cat_active := false
var _cat_phase := ""
var _cat_clock := 0.0
var _cat_from := Vector2.ZERO
var _cat_landing := Vector2.ZERO
var _cat_flee_dir := Vector2(-1.0, -0.6)
var _dragon_active := false
var _dragon_phase := ""
var _dragon_clock := 0.0
var _dragon_origin := Vector2.ZERO
var _dragon_dir := Vector2.RIGHT
var _light_fx: Array[Dictionary] = []
var _heal_fx: Array[Dictionary] = []
var _pause_vignette: ImageTexture

# UI
var ui_layer: CanvasLayer
var start_button: Button
var speed_button: Button
var pause_button: Button
var restart_button: Button
var result_backdrop: ColorRect
var result_panel: Panel
var result_title: Label
var result_info: Label
var retry_button: Button
var normal_speed := 1.0
var paused := false


func _ready() -> void:
	Engine.time_scale = 1.0
	rng.randomize()
	_pause_vignette = _make_pause_vignette()
	_setup_units()
	relations = Relations.new()
	_load_default_relations()
	_recompute_guard_assignments()
	order_queue = _simulate_order(int(Cfg.ORDER_PREVIEW))
	_setup_visuals()
	_build_ui()
	banner_text = "布阵阶段 · 拖动凯瑟琳、格蕾塔和朱迪斯，然后点击「继续」"
	queue_redraw()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func set_battle_seed(value: int) -> void:
	rng.seed = value


func _setup_units() -> void:
	units = [
		_make_unit("katherine", "凯瑟琳", "party", Cfg.KATHERINE_START, Cfg.KATHERINE_MAX_HP, Cfg.KATHERINE_MAX_SHIELD),
		_make_unit("greta", "格蕾塔", "party", Cfg.GRETA_START, Cfg.GRETA_MAX_HP, 0.0),
		_make_unit("judith", "朱迪斯", "party", Cfg.JUDITH_START, Cfg.JUDITH_MAX_HP, 0.0),
		_make_unit("slime_a", "史莱姆A", "enemy", Cfg.SLIME_A_START, Cfg.SLIME_MAX_HP, 0.0),
		_make_unit("slime_b", "史莱姆B", "enemy", Cfg.SLIME_B_START, Cfg.SLIME_MAX_HP, 0.0),
		_make_unit("slime_c", "史莱姆C", "enemy", Cfg.SLIME_C_START, Cfg.SLIME_MAX_HP, 0.0),
		_make_unit("slime_d", "史莱姆D", "enemy", Cfg.SLIME_D_START, Cfg.SLIME_MAX_HP, 0.0),
	]


func _make_unit(id: String, display_name: String, team: String, start_pos: Vector2, max_hp_value: float, max_shield_value: float) -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"team": team,
		"pos": start_pos,
		"hp": max_hp_value,
		"max_hp": max_hp_value,
		"shield": 0.0,
		"max_shield": max_shield_value,
		"agi": float(Cfg.AGILITY[id]),
		"gauge": 0.0,
		"alive": true,
		"buff_turns": 0,
		"hit_flash": 0.0,
		"anim_state": "idle",
		"anim_clock": 0.0,
		"mass": float(Cfg.UNIT_MASS[id]),
		"body_radius": float(Cfg.BODY_RADIUS),
	}


func _get_unit(id: String) -> Dictionary:
	for u in units:
		if u.id == id:
			return u
	return {}


func _setup_visuals() -> void:
	k_body = Node2D.new()
	k_body.position = _get_unit("katherine").pos
	add_child(k_body)
	g_body = Node2D.new()
	g_body.position = _get_unit("greta").pos
	add_child(g_body)
	j_body = Node2D.new()
	j_body.position = _get_unit("judith").pos
	add_child(j_body)
	katherine_visual = Visual.new()
	katherine_visual.setup(k_body, self)
	katherine_visual.direction = Vector2.RIGHT
	add_child(katherine_visual)
	greta_visual = Visual.new()
	greta_visual.sheet = GRETA_TEXTURE
	greta_visual.setup(g_body, self)
	greta_visual.direction = Vector2.RIGHT
	add_child(greta_visual)
	judith_visual = Visual.new()
	judith_visual.sheet = JUDITH_TEXTURE
	judith_visual.setup(j_body, self)
	judith_visual.direction = Vector2.RIGHT
	add_child(judith_visual)


func _set_unit_pos(unit: Dictionary, new_pos: Vector2) -> void:
	unit.pos = new_pos
	if unit.id == "katherine":
		k_body.position = new_pos
	elif unit.id == "greta":
		g_body.position = new_pos
	elif unit.id == "judith":
		j_body.position = new_pos


func _offset_for(id: String) -> Vector2:
	return _visual_offsets.get(id, Vector2.ZERO)


# ---------------------------------------------------------------------------
# Timeline and turn flow
# ---------------------------------------------------------------------------

func _simulate_order(count: int) -> Array[String]:
	# Pure ATB look-ahead on a copy of the gauges. The real gauges only advance
	# when the next actor is taken from the front of the preview.
	var sim: Dictionary = {}
	for u in units:
		if u.alive:
			sim[u.id] = float(u.gauge)
	var result: Array[String] = []
	for _i in range(count):
		var next_id := ""
		var soonest := INF
		for u in units:
			if not u.alive:
				continue
			var until := (100.0 - float(sim[u.id])) / float(u.agi)
			if until < soonest - 0.000001:
				soonest = until
				next_id = u.id
		if next_id == "":
			break
		result.append(next_id)
		for u in units:
			if u.alive:
				sim[u.id] = minf(100.0, float(sim[u.id]) + float(u.agi) * maxf(soonest, 0.0))
		sim[next_id] = 0.0
	return result


func _advance_gauges_for_turn(unit_id: String) -> void:
	# Advance the real (hidden) gauges up to this actor's turn, then reset the actor.
	var unit := _get_unit(unit_id)
	if unit.is_empty() or not unit.alive:
		return
	var soonest := INF
	for u in units:
		if u.alive:
			soonest = minf(soonest, (100.0 - float(u.gauge)) / float(u.agi))
	if soonest == INF:
		return
	soonest = maxf(soonest, 0.0)
	for u in units:
		if u.alive:
			u.gauge = minf(100.0, float(u.gauge) + float(u.agi) * soonest)
	unit.gauge = 0.0
	round_clock += soonest


func _battle_loop() -> void:
	# No charge waiting: the actor is always the front of the precomputed queue.
	while mode == "battle":
		if order_queue.is_empty():
			order_queue = _simulate_order(int(Cfg.ORDER_PREVIEW))
		if order_queue.is_empty():
			break
		var next_id: String = order_queue[0]
		var unit := _get_unit(next_id)
		if unit.is_empty() or not unit.alive:
			order_queue = _simulate_order(int(Cfg.ORDER_PREVIEW))
			continue
		_advance_gauges_for_turn(next_id)
		actor = next_id
		resolution = true
		await _run_turn(next_id)
		actor = ""
		resolution = false
		# Also runs on the killing blow, so dead units' remaining entries can be cleared.
		await _update_order_after_turn()
		if mode != "battle":
			break
		if pause_after_turn_requested:
			_enter_tactical_pause()
			while tactical_pause and mode == "battle":
				await get_tree().process_frame
			if mode != "battle":
				break
	if mode == "ended":
		# Let the death cleanup / refill animation finish before covering it with the result panel.
		await _wait(float(Cfg.RESULT_DELAY))
		_reveal_result()


func _update_order_after_turn() -> void:
	var old_queue: Array[String] = []
	for entry in order_queue:
		old_queue.append(entry)
	var new_queue := _simulate_order(int(Cfg.ORDER_PREVIEW))
	var targets: Array[int] = []
	targets.resize(old_queue.size())
	for i in range(old_queue.size()):
		targets[i] = -1
	var survivors: Array[String] = []
	for i in range(1, old_queue.size()):
		var u := _get_unit(old_queue[i])
		if not u.is_empty() and u.alive:
			targets[i] = survivors.size()
			survivors.append(old_queue[i])
	# Normally the simulated prefix equals the surviving old entries. Fall back
	# to a fade-out/fade-in (no sliding) if a future rule ever breaks that invariant.
	var prefix_ok := survivors.size() <= new_queue.size()
	if prefix_ok:
		for i in range(survivors.size()):
			if new_queue[i] != survivors[i]:
				prefix_ok = false
				break
	if not prefix_ok:
		for i in range(old_queue.size()):
			targets[i] = -1
		survivors.clear()
	_order_anim_old = old_queue
	_order_anim_new = new_queue
	_order_anim_targets = targets
	_order_anim_survivors = survivors.size()
	_order_anim_progress = 0.0
	_order_anim_active = true
	order_queue = new_queue
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_order_anim_progress", 1.0, float(Cfg.ORDER_ANIM_TIME))
	await tw.finished
	_order_anim_active = false
	# Do not clear _order_anim_new in place: order_queue currently references the
	# same Array object. Rebind instead of clearing shared arrays.
	_order_anim_old = []
	_order_anim_new = []
	_order_anim_targets = []
	_order_anim_survivors = 0
	_order_anim_progress = 1.0


func _roll_plan(unit: Dictionary) -> Dictionary:
	if unit.id == "katherine":
		var r := rng.randf()
		var extra := "none"
		if r < float(Cfg.KATHERINE_EXTRA_WEIGHTS.shield):
			extra = "shield"
		elif r < float(Cfg.KATHERINE_EXTRA_WEIGHTS.shield) + float(Cfg.KATHERINE_EXTRA_WEIGHTS.buff):
			extra = "buff"
		return {"skill": "stab", "extra": extra}
	if unit.id == "judith":
		var rj := rng.randf()
		if rj < float(Cfg.JUDITH_WEIGHTS.holy_sword):
			return {"skill": "holy_sword", "extra": "none"}
		if rj < float(Cfg.JUDITH_WEIGHTS.holy_sword) + float(Cfg.JUDITH_WEIGHTS.light):
			return {"skill": "light", "extra": "none"}
		return {"skill": "heal", "extra": "none"}
	if unit.id == "greta":
		var r2 := rng.randf()
		var skill_key := "poke"
		if r2 >= float(Cfg.GRETA_WEIGHTS.poke) + float(Cfg.GRETA_WEIGHTS.cat):
			skill_key = "dragon"
		elif r2 >= float(Cfg.GRETA_WEIGHTS.poke):
			skill_key = "cat"
		return {"skill": skill_key, "extra": "none"}
	return {"skill": "bounce", "extra": "none"}


func _intent_text(unit_id: String, skill_key: String, extra_key: String) -> String:
	var skill_name: String = str(Cfg.SKILLS[skill_key].name)
	if unit_id == "katherine":
		if extra_key == "shield":
			return "先手【护盾】 + 【%s】" % skill_name
		if extra_key == "buff":
			return "先手【强化】 + 【%s】" % skill_name
	return "【%s】" % skill_name


func _apply_extra(unit: Dictionary, extra_key: String) -> void:
	if extra_key == "shield":
		unit.shield = unit.max_shield
		_support_fx = {"kind": "shield", "unit": unit.id, "clock": 0.0, "duration": 0.55}
		DamageText.pop_ex(self, unit.pos, "护盾 +%d" % int(unit.max_shield), Cfg.COLOR_BLUE, 24, Vector2(0, 12))
		_log("凯瑟琳先手【护盾】：护盾刷新至 %d。" % int(unit.max_shield), Cfg.COLOR_BLUE)
	elif extra_key == "buff":
		unit.buff_turns = int(Cfg.KATHERINE_BUFF_TURNS)
		_support_fx = {"kind": "buff", "unit": unit.id, "clock": 0.0, "duration": 0.55}
		DamageText.pop_ex(self, unit.pos, "强化 ×%d" % int(Cfg.KATHERINE_BUFF_TURNS), Cfg.COLOR_GOLD, 24, Vector2(0, 12))
		_log("凯瑟琳先手【强化】：攻击 +50%%，移动 %d → %d，持续 3 回合。" % [int(Cfg.MOVE_BASE), int(Cfg.MOVE_BUFFED)], Cfg.COLOR_GOLD)


func _max_move_for(unit: Dictionary) -> float:
	if unit.id == "katherine" and int(unit.buff_turns) > 0:
		return Cfg.MOVE_BUFFED
	return Cfg.MOVE_BASE


func _can_hit(source: Dictionary, target: Dictionary, skill: Dictionary) -> bool:
	return source.pos.distance_to(target.pos) <= float(skill.range) + 0.0001


func _pick_nearest_enemy(unit: Dictionary) -> Dictionary:
	var candidates: Array[Dictionary] = []
	var best := INF
	for other in units:
		if not other.alive or other.team == unit.team:
			continue
		var d: float = unit.pos.distance_to(other.pos)
		if d < best - 0.001:
			best = d
			candidates.clear()
			candidates.append(other)
		elif absf(d - best) <= 0.001:
			candidates.append(other)
	if candidates.is_empty():
		return {}
	# Ties are allowed to pick any one of the equally-nearest targets.
	return candidates[rng.randi_range(0, candidates.size() - 1)]


func _load_default_relations() -> void:
	relations.clear_all()
	for entry in Cfg.DEFAULT_RELATIONS:
		var source := _get_unit(str(entry.get("source", "")))
		var target := _get_unit(str(entry.get("target", "")))
		if not source.is_empty() and not target.is_empty():
			relations.set_link(source, target)


func _assigned_attack_target(unit: Dictionary) -> Dictionary:
	if relations == null:
		return {}
	var link: Dictionary = relations.get_link(str(unit.id))
	if link.is_empty() or str(link.kind) != str(Relations.ATTACK):
		return {}
	var target := _get_unit(str(link.target_id))
	if target.is_empty() or not target.alive:
		return {}
	return target


func _required_aoe_target_id(unit: Dictionary) -> String:
	var target := _assigned_attack_target(unit)
	return str(target.id) if not target.is_empty() else ""


func _target_for_turn(unit: Dictionary) -> Dictionary:
	# An explicit attack command takes priority over "nearest enemy".
	var assigned := _assigned_attack_target(unit)
	if not assigned.is_empty():
		return assigned
	return _pick_nearest_enemy(unit)


func _single_target_after_move(unit: Dictionary, previous_target: Dictionary) -> Dictionary:
	# An attack command is a fixed target and is never replaced by nearest.
	var assigned := _assigned_attack_target(unit)
	if not assigned.is_empty():
		return assigned
	return _retarget_after_move(unit, previous_target)

func _make_aoe_grid() -> Array[Vector2]:
	var points: Array[Vector2] = []
	var cols := int(Cfg.AOE_GRID_COLS)
	var rows := int(Cfg.AOE_GRID_ROWS)
	for row in range(rows):
		var ty: float = 0.0 if rows <= 1 else float(row) / float(rows - 1)
		for col in range(cols):
			var tx: float = 0.0 if cols <= 1 else float(col) / float(cols - 1)
			points.append(Vector2(
				Cfg.ARENA.position.x + tx * Cfg.ARENA.size.x,
				Cfg.ARENA.position.y + ty * Cfg.ARENA.size.y
			))
	return points


func _aoe_candidate_positions(unit: Dictionary, skill_key: String) -> Array[Vector2]:
	var candidates: Array[Vector2] = []
	# Every AoE skill uses its own range. Dragon's huge range includes the whole arena.
	var limit := float(Cfg.SKILLS[skill_key].range)
	# Candidate landing/aim points: grid points inside the skill range, plus
	# positions of living enemies inside the range.
	for point in _make_aoe_grid():
		if point.distance_to(unit.pos) <= limit + 0.001:
			candidates.append(point)
	for other in units:
		if not other.alive or other.team == unit.team:
			continue
		if other.pos.distance_to(unit.pos) <= limit + 0.001:
			candidates.append(other.pos)
	return candidates


func _aoe_victims_for_point(unit: Dictionary, skill_key: String, point: Vector2) -> Array[Dictionary]:
	if skill_key == "cat":
		return _circle_victims(point, float(Cfg.SKILLS.cat.radius))
	if skill_key == "light":
		# Holy light only damages enemies; the guardian's allies are never hit.
		return _light_victims(point, float(Cfg.SKILLS.light.radius), unit)
	if skill_key == "dragon":
		var direction: Vector2 = point - unit.pos
		if direction.length() < 0.001:
			return []
		return _dragon_victims(str(unit.id), unit.pos, direction.normalized(), float(Cfg.SKILLS.dragon.width))
	return []


func _score_aoe_victims(unit: Dictionary, victims: Array[Dictionary], per_target_damage: float) -> Dictionary:
	var enemies_hit := 0
	var allies_hit := 0
	for victim in victims:
		if victim.team == unit.team:
			allies_hit += 1
		else:
			enemies_hit += 1
	var damage := int(floor(per_target_damage + 0.00001))
	return {
		"enemy_hits": enemies_hit,
		"ally_hits": allies_hit,
		"enemy_damage": enemies_hit * damage,
		"ally_damage": allies_hit * damage,
		"score": (enemies_hit - allies_hit) * damage,
	}


func _best_aoe_aim(unit: Dictionary, skill_key: String, required_target_id: String = "") -> Dictionary:
	# Pick the landing point / ray direction with the highest net damage:
	# damage to enemies minus damage to same-team units (including Greta
	# herself for the cat). Only candidates that hit at least one enemy are
	# eligible; if none exist the turn becomes an intentional pass.
	var per_target := float(Cfg.SKILLS[skill_key].damage)
	var best_score := -1000000
	var best_points: Array[Vector2] = []
	for point in _aoe_candidate_positions(unit, skill_key):
		var victims: Array[Dictionary] = _aoe_victims_for_point(unit, skill_key, point)
		if required_target_id != "":
			# An explicit attack command must hit its assigned target; among the
			# candidates that do, we still maximise net AoE damage.
			var hits_required := false
			for victim in victims:
				if str(victim.id) == required_target_id:
					hits_required = true
					break
			if not hits_required:
				continue
		var info: Dictionary = _score_aoe_victims(unit, victims, per_target)
		if int(info.enemy_hits) <= 0:
			continue
		if int(info.score) > best_score:
			best_score = int(info.score)
			best_points.clear()
			best_points.append(point)
		elif int(info.score) == best_score:
			best_points.append(point)
	if best_points.is_empty():
		return {}
	var chosen_point: Vector2 = best_points[rng.randi_range(0, best_points.size() - 1)]
	var chosen_info: Dictionary = _score_aoe_victims(unit, _aoe_victims_for_point(unit, skill_key, chosen_point), per_target)
	chosen_info["point"] = chosen_point
	return chosen_info

# ---------------------------------------------------------------------------
# Reusable protection / guard-position assignment
# ---------------------------------------------------------------------------

func _inside_arena(p: Vector2) -> bool:
	return p.x >= Cfg.ARENA.position.x - 0.01 and p.x <= Cfg.ARENA.end.x + 0.01 and p.y >= Cfg.ARENA.position.y - 0.01 and p.y <= Cfg.ARENA.end.y + 0.01


func _guard_ring_points(center: Vector2, radius: float, count: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	if count <= 0:
		return points
	for i in range(count):
		var angle := TAU * float(i) / float(count)
		var point := center + Vector2(cos(angle), sin(angle)) * radius
		if _inside_arena(point):
			points.append(point)
	return points


func _guard_point_weights(protected_unit: Dictionary, points: Array[Vector2], radius: float, sigma: float) -> Array[float]:
	var weights: Array[float] = []
	weights.resize(points.size())
	weights.fill(0.0)
	var safe_sigma := maxf(sigma, 0.001)
	for other in units:
		if not other.alive or other.team == protected_unit.team:
			continue
		var toward: Vector2 = other.pos - protected_unit.pos
		if toward.length() < 0.001:
			continue
		# Where the enemy-to-protected straight path crosses the guard ring.
		var crossing: Vector2 = protected_unit.pos + toward.normalized() * radius
		for i in range(points.size()):
			var d: float = points[i].distance_to(crossing)
			weights[i] += exp(-(d * d) / (2.0 * safe_sigma * safe_sigma))
	return weights


func _recompute_guard_assignments() -> void:
	# Guard groups are derived from current relationships, not hard-coded ids.
	# A -> B -> C chains simply produce one group per protected target.
	guard_assignments.clear()
	if relations == null:
		return
	for group in relations.guard_groups():
		var protected_id := str(group.protected_id)
		var protected_unit := _get_unit(protected_id)
		if protected_unit.is_empty() or not protected_unit.alive:
			continue
		var protectors: Array[Dictionary] = []
		for raw_id in group.protector_ids:
			var protector := _get_unit(str(raw_id))
			if protector.is_empty() or not protector.alive:
				continue
			protectors.append(protector)
		if protectors.is_empty():
			continue
		var radius := float(Cfg.GUARD_RADIUS)
		var all_points := _guard_ring_points(protected_unit.pos, radius, int(Cfg.GUARD_POINT_COUNT))
		if all_points.is_empty():
			continue
		var weights := _guard_point_weights(protected_unit, all_points, radius, float(Cfg.GUARD_WEIGHT_SIGMA))
		var ranked: Array[int] = []
		for i in range(all_points.size()):
			ranked.append(i)
		ranked.sort_custom(func(a: int, b: int) -> bool: return weights[a] > weights[b])
		var take := mini(protectors.size(), ranked.size())
		var top_points: Array[Vector2] = []
		for i in range(take):
			top_points.append(all_points[ranked[i]])
		if top_points.is_empty():
			continue
		var assignment := _assign_guard_points(protectors, top_points)
		for protector in protectors:
			if assignment.has(protector.id):
				guard_assignments[protector.id] = {
					"point": assignment[protector.id],
					"protected_id": protected_id,
					"protected_name": str(protected_unit.name),
				}


func _assign_guard_points(protectors: Array[Dictionary], points: Array[Vector2]) -> Dictionary:
	var result: Dictionary = {}
	if protectors.is_empty() or points.is_empty():
		return result
	var cost: Array = []
	if protectors.size() <= points.size():
		# One point per protector; rectangles are filled with the closest alternatives.
		for protector in protectors:
			var row: Array[float] = []
			for point in points:
				row.append(protector.pos.distance_to(point))
			cost.append(row)
		var matching := _hungarian_min_cost(cost)
		for i in range(matching.size()):
			if matching[i] >= 0:
				result[protectors[i].id] = points[matching[i]]
	else:
		# More protectors than valid points: transpose so every point gets the best protector.
		for point in points:
			var row2: Array[float] = []
			for protector in protectors:
				row2.append(protector.pos.distance_to(point))
			cost.append(row2)
		var matching2 := _hungarian_min_cost(cost)
		for i in range(matching2.size()):
			if matching2[i] >= 0:
				result[protectors[matching2[i]].id] = points[i]
	return result


func _hungarian_min_cost(cost: Array) -> Array[int]:
	# Rectangular Hungarian algorithm (rows <= columns). Returns the matched
	# column for each row, minimising the total cost in O(rows^2 * columns).
	# A dozen guards is only a few thousand operations per recompute.
	var matching: Array[int] = []
	var n := cost.size()
	if n == 0:
		return matching
	var m: int = cost[0].size()
	if m < n:
		return matching
	var u: Array[float] = []
	u.resize(n + 1)
	u.fill(0.0)
	var v: Array[float] = []
	v.resize(m + 1)
	v.fill(0.0)
	var p: Array[int] = []
	p.resize(m + 1)
	p.fill(0)
	var way: Array[int] = []
	way.resize(m + 1)
	way.fill(0)
	for i in range(1, n + 1):
		p[0] = i
		var j0 := 0
		var minv: Array[float] = []
		minv.resize(m + 1)
		minv.fill(INF)
		var used: Array[bool] = []
		used.resize(m + 1)
		used.fill(false)
		while true:
			used[j0] = true
			var i0: int = p[j0]
			var delta := INF
			var j1 := -1
			for j in range(1, m + 1):
				if used[j]:
					continue
				var cur: float = float(cost[i0 - 1][j - 1]) - u[i0] - v[j]
				if cur < minv[j]:
					minv[j] = cur
					way[j] = j0
				if minv[j] < delta:
					delta = minv[j]
					j1 = j
			if j1 < 0:
				break
			for j in range(0, m + 1):
				if used[j]:
					u[p[j]] += delta
					v[j] -= delta
				else:
					minv[j] -= delta
			j0 = j1
			if p[j0] == 0:
				break
		while true:
			var j_prev: int = way[j0]
			p[j0] = p[j_prev]
			j0 = j_prev
			if j0 == 0:
				break
	matching.resize(n)
	matching.fill(-1)
	for j in range(1, m + 1):
		if p[j] > 0:
			matching[p[j] - 1] = j - 1
	return matching


# ---------------------------------------------------------------------------
# Weighted unit collision movement
# ---------------------------------------------------------------------------

func _simulate_collision_move(unit: Dictionary, direction: Vector2, distance: float) -> Dictionary:
	# Trace one move with arena-wall reflection (mirror bounce) and opposing-team
	# circle collisions. Same-team units are ignored. A heavier mover pushes a
	# lighter opponent one body width to the side of its path and keeps going;
	# a lighter/equal mover reflects off the heavier body like a wall.
	# Returns the drawable path plus push events ordered by travelled distance.
	var path: Array[Vector2] = [unit.pos]
	var pushes: Array[Dictionary] = []
	if distance <= 0.0001 or direction.length() <= 0.0001:
		return {"path": path, "pushes": pushes}
	var p: Vector2 = unit.pos
	var d: Vector2 = direction.normalized()
	var remaining: float = distance
	var covered := 0.0
	var pushed_ids: Dictionary = {}
	var min_x: float = Cfg.ARENA.position.x
	var max_x: float = Cfg.ARENA.end.x
	var min_y: float = Cfg.ARENA.position.y
	var max_y: float = Cfg.ARENA.end.y
	var step := 0
	while remaining > 0.0001 and step < int(Cfg.MAX_COLLISION_EVENTS):
		step += 1
		var tw_x := INF
		var tw_y := INF
		if d.x > 0.000001:
			tw_x = (max_x - p.x) / d.x
		elif d.x < -0.000001:
			tw_x = (min_x - p.x) / d.x
		if d.y > 0.000001:
			tw_y = (max_y - p.y) / d.y
		elif d.y < -0.000001:
			tw_y = (min_y - p.y) / d.y
		var t_wall: float = minf(tw_x, tw_y)
		var t_push := INF
		var t_bounce := INF
		var push_opp: Dictionary = {}
		var bounce_opp: Dictionary = {}
		for other in units:
			if other.id == unit.id or not other.alive or other.team == unit.team:
				continue
			var rsum: float = float(unit.body_radius) + float(other.body_radius)
			var f: Vector2 = p - other.pos
			var c: float = f.length_squared() - rsum * rsum
			if float(unit.mass) > float(other.mass):
				if pushed_ids.has(other.id):
					continue
				if c <= 0.0001:
					if t_push > 0.0:
						t_push = 0.0
						push_opp = other
				else:
					var b: float = f.dot(d)
					if b < 0.0:
						var disc: float = b * b - c
						if disc >= 0.0:
							var hit: float = -b - sqrt(disc)
							if hit >= -0.0001 and hit < t_push:
								t_push = maxf(hit, 0.0)
								push_opp = other
			else:
				if c > 0.0001:
					var b2: float = f.dot(d)
					if b2 < 0.0:
						var disc2: float = b2 * b2 - c
						if disc2 >= 0.0:
							var hit2: float = -b2 - sqrt(disc2)
							if hit2 >= -0.0001 and hit2 < t_bounce:
								t_bounce = maxf(hit2, 0.0)
								bounce_opp = other
		var ev_type := ""
		var ev_t := INF
		if t_bounce <= remaining + 0.000001:
			ev_type = "bounce"
			ev_t = t_bounce
		if t_push <= remaining + 0.000001 and t_push < ev_t - 0.000001:
			ev_type = "push"
			ev_t = t_push
		if t_wall <= remaining + 0.000001 and t_wall < ev_t - 0.000001:
			ev_type = "wall"
			ev_t = t_wall
		if ev_type == "":
			p += d * remaining
			covered += remaining
			remaining = 0.0
			_append_path_point(path, p)
			break
		if ev_type == "wall" and ev_t <= 0.000001:
			# Already at the boundary and pointing out: flip the outward component.
			if tw_x <= t_wall + 0.00001 and absf(d.x) > 0.000001:
				d.x = -d.x
			if tw_y <= t_wall + 0.00001 and absf(d.y) > 0.000001:
				d.y = -d.y
			p = _clamp_to_arena(p)
			continue
		ev_t = maxf(ev_t, 0.0)
		if ev_type == "push":
			p += d * ev_t
			covered += ev_t
			remaining -= ev_t
			_append_path_point(path, p)
			pushed_ids[push_opp.id] = true
			var rel: Vector2 = push_opp.pos - p
			var cross: float = d.x * rel.y - d.y * rel.x
			var side := 1.0
			if cross > 0.0001:
				side = 1.0
			elif cross < -0.0001:
				side = -1.0
			else:
				side = 1.0 if rng.randf() < 0.5 else -1.0
			var perp := Vector2(-d.y, d.x)
			var new_pos: Vector2 = _clamp_to_arena(push_opp.pos + perp * side * float(Cfg.PUSH_DISTANCE))
			pushes.append({
				"unit": push_opp,
				"unit_id": push_opp.id,
				"by_name": str(unit.name),
				"at_distance": covered,
				"new_pos": new_pos,
				"delta": new_pos - push_opp.pos,
			})
			continue
		if ev_type == "bounce":
			p += d * ev_t
			covered += ev_t
			remaining -= ev_t
			_append_path_point(path, p)
			var normal: Vector2 = p - bounce_opp.pos
			if normal.length() > 0.001:
				normal = normal.normalized()
				# Reflect the velocity across the collision tangent (normal from obstacle to mover).
				d = d - 2.0 * d.dot(normal) * normal
			else:
				d = -d
			continue
		# Positive-time wall mirror reflection.
		p += d * ev_t
		covered += ev_t
		remaining -= ev_t
		if tw_x <= ev_t + 0.00001 and absf(d.x) > 0.000001:
			d.x = -d.x
			p.x = max_x if p.x > (min_x + max_x) * 0.5 else min_x
		if tw_y <= ev_t + 0.00001 and absf(d.y) > 0.000001:
			d.y = -d.y
			p.y = max_y if p.y > (min_y + max_y) * 0.5 else min_y
		p = _clamp_to_arena(p)
		_append_path_point(path, p)
	if remaining > 0.0001:
		p += d * remaining
		_append_path_point(path, p)
	return {"path": path, "pushes": pushes}

func _guard_direction(unit: Dictionary, guard_point: Vector2) -> Vector2:
	var base_angle: float = (guard_point - unit.pos).angle()
	var angle: float = base_angle + deg_to_rad(rng.randf_range(-Cfg.MOVE_ANGLE_DEG, Cfg.MOVE_ANGLE_DEG))
	return Vector2.from_angle(angle)


func _retarget_after_move(unit: Dictionary, previous_target: Dictionary) -> Dictionary:
	# Always ask for the nearest living enemy again from the current position.
	# The target picked before moving only decides whether/how we move.
	var new_target := _pick_nearest_enemy(unit)
	if not new_target.is_empty() and not previous_target.is_empty() and new_target.id != previous_target.id:
		_log("%s 移动后，最近目标变为 %s。" % [unit.name, new_target.name], Cfg.COLOR_BLUE)
	return new_target


func _run_turn(unit_id: String) -> void:
	var unit := _get_unit(unit_id)
	if unit.is_empty() or not unit.alive:
		return
	action_count += 1
	var plan := _roll_plan(unit)
	var skill_key: String = plan.skill
	var extra_key: String = plan.extra
	var skill: Dictionary = Cfg.SKILLS[skill_key]
	var intent := _intent_text(unit_id, skill_key, extra_key)
	banner_text = "%s的回合 · %s" % [unit.name, intent]
	_log("%s的回合：%s" % [unit.name, intent], Cfg.COLOR_GOLD)

	# The extra shield/buff is immediate, before movement is evaluated.
	if extra_key != "none":
		_apply_extra(unit, extra_key)
		await _wait(0.34)
	if mode != "battle":
		return

	var target := _target_for_turn(unit)
	if target.is_empty():
		return
	if not _assigned_attack_target(unit).is_empty():
		_log("%s 正在攻击 %s。" % [unit.name, target.name], Cfg.COLOR_BLUE)
	var can_hit_now := _can_hit(unit, target, skill)
	var max_move: float = _max_move_for(unit)
	var should_move := false
	var move_distance := 0.0
	var move_direction := Vector2.ZERO
	var guard_info: Dictionary = guard_assignments.get(unit_id, {})
	var using_guard_move := false
	if not guard_info.is_empty():
		# Guardian strategy: the assigned guard point on the protection ring is the
		# movement target, but the direction keeps the same ±30° random deviation
		# as the normal movement rule. Never chase farther than the guard point.
		var guard_point: Vector2 = guard_info.point
		var to_guard: Vector2 = guard_point - unit.pos
		if to_guard.length() > 0.5:
			should_move = true
			move_distance = minf(max_move, to_guard.length())
			move_direction = _guard_direction(unit, guard_point)
			using_guard_move = true
	else:
		# Default movement strategy (Greta, slimes, and any unassigned unit).
		should_move = not can_hit_now
		if should_move:
			move_distance = max_move
		elif rng.randf() < float(Cfg.MOVE_CHANCE_IN_RANGE):
			should_move = true
			move_distance = rng.randf_range(0.0, max_move)
		if should_move and move_distance > 0.0:
			var base_angle: float = (target.pos - unit.pos).angle()
			var angle := base_angle + deg_to_rad(rng.randf_range(-Cfg.MOVE_ANGLE_DEG, Cfg.MOVE_ANGLE_DEG))
			move_direction = Vector2.from_angle(angle)

	if should_move and move_distance > 0.0:
		if using_guard_move:
			_log("%s 前往%s身边的护卫点。" % [unit.name, str(guard_info.protected_name)], Cfg.COLOR_BLUE)
		else:
			_log("%s 沿随机偏角移动 %.0f。" % [unit.name, move_distance], Cfg.COLOR_BLUE)
		_set_banner("%s的回合 · %s · 移动中…" % [unit.name, intent])
		var movement: Dictionary = _simulate_collision_move(unit, move_direction, move_distance)
		await _animate_move(unit, movement.path, movement.pushes)
		if mode != "battle":
			return

	var cast_target: Dictionary = {}
	var cast_possible := false
	var is_heal_skill: bool = str(skill.kind) == "heal"
	var is_aoe_attack: bool = str(skill.kind) in ["cat", "dragon", "light"]
	if is_heal_skill:
		cast_target = unit
		cast_possible = true
	elif is_aoe_attack:
		# AoE attacks choose a new aim point from the post-move position by
		# maximizing net damage, rather than simply aiming at the nearest enemy.
		var aim: Dictionary = _best_aoe_aim(unit, skill_key, _required_aoe_target_id(unit))
		if not aim.is_empty():
			cast_target = {"pos": aim.point, "id": "aim", "name": "落点"}
			cast_possible = true
			_log("%s【%s】选择落点：敌伤 %d − 友伤 %d ＝ 净伤 %d。" % [unit.name, skill.name, int(aim.enemy_damage), int(aim.ally_damage), int(aim.score)], Cfg.COLOR_BLUE)
	else:
		# A single-target character with an attack command keeps that fixed target
		# regardless of other enemies' distances.  Without a command it reselects
		# the nearest enemy from the new position, as before.
		cast_target = _single_target_after_move(unit, target)
		cast_possible = not cast_target.is_empty() and _can_hit(unit, cast_target, skill)
	if cast_possible:
		await _cast_skill(unit, cast_target, skill_key)
	else:
		var miss_text := "没有可命中的落点" if is_aoe_attack else "距离不足"
		_log("%s的【%s】%s，本回合空过。" % [unit.name, skill.name, miss_text], Cfg.COLOR_MUTED)
		DamageText.pop_ex(self, unit.pos, ("无落点" if is_aoe_attack else "距离不足"), Cfg.COLOR_MUTED, 20, Vector2(0, 8))
		_set_banner("%s的回合 · %s，空过" % [unit.name, miss_text])
		await _wait(0.42)

	# A buff turn is counted including the turn on which it was cast.
	if unit.id == "katherine" and unit.alive and int(unit.buff_turns) > 0:
		unit.buff_turns = int(unit.buff_turns) - 1
		if int(unit.buff_turns) == 0:
			_log("凯瑟琳的【强化】效果结束。", Cfg.COLOR_MUTED)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


# ---------------------------------------------------------------------------
# Movement
# ---------------------------------------------------------------------------

func _move_with_reflection(start: Vector2, direction: Vector2, distance: float) -> Array[Vector2]:
	var path: Array[Vector2] = [start]
	if distance <= 0.0001 or direction.length() <= 0.0001:
		return path
	var p := start
	var d := direction.normalized()
	var remaining := distance
	var min_x: float = Cfg.ARENA.position.x
	var max_x: float = Cfg.ARENA.end.x
	var min_y: float = Cfg.ARENA.position.y
	var max_y: float = Cfg.ARENA.end.y
	for _i in range(int(Cfg.PATH_MAX_BOUNCES)):
		if remaining <= 0.0001:
			break
		var tx := INF
		var ty := INF
		if d.x > 0.000001:
			tx = (max_x - p.x) / d.x
		elif d.x < -0.000001:
			tx = (min_x - p.x) / d.x
		if d.y > 0.000001:
			ty = (max_y - p.y) / d.y
		elif d.y < -0.000001:
			ty = (min_y - p.y) / d.y
		tx = maxf(tx, 0.0)
		ty = maxf(ty, 0.0)
		var t_hit := minf(tx, ty)
		if t_hit >= remaining - 0.000001:
			p = _clamp_to_arena(p + d * remaining)
			remaining = 0.0
			_append_path_point(path, p)
			break
		p += d * t_hit
		remaining -= t_hit
		if tx <= t_hit + 0.00001 and tx > 0.0:
			d.x = -d.x
			p.x = max_x if p.x > (min_x + max_x) * 0.5 else min_x
		if ty <= t_hit + 0.00001 and ty > 0.0:
			d.y = -d.y
			p.y = max_y if p.y > (min_y + max_y) * 0.5 else min_y
		p = _clamp_to_arena(p)
		_append_path_point(path, p)
	return path


func _clamp_to_arena(p: Vector2) -> Vector2:
	return Vector2(
		clampf(p.x, Cfg.ARENA.position.x, Cfg.ARENA.end.x),
		clampf(p.y, Cfg.ARENA.position.y, Cfg.ARENA.end.y)
	)


func _append_path_point(path: Array[Vector2], p: Vector2) -> void:
	if path.is_empty() or path[path.size() - 1].distance_to(p) > 0.01:
		path.append(p)


func _animate_move(unit: Dictionary, path: Array[Vector2], pushes: Array[Dictionary] = []) -> void:
	if path.size() < 2:
		return
	var lens: Array[float] = []
	var total := 0.0
	for i in range(1, path.size()):
		var seg_len: float = path[i - 1].distance_to(path[i])
		lens.append(seg_len)
		total += seg_len
	if total <= 0.01:
		return
	var duration := clampf(total / float(Cfg.MOVE_SPEED), 0.10, 0.58)
	_active_move_pushes = pushes
	_active_move_next_push = 0
	if unit.team == "enemy":
		_set_unit_anim_state(unit, "bounce")
	_apply_due_push_events(0.0)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: _set_move_progress(unit, path, lens, total, t), 0.0, 1.0, duration)
	await tw.finished
	_set_unit_pos(unit, path[path.size() - 1])
	_apply_due_push_events(total + 1.0)
	_active_move_pushes = []
	_active_move_next_push = 0
	if unit.team == "enemy":
		_set_unit_anim_state(unit, "idle")
	# Every completed movement refreshes guard weights and the optimal assignment.
	_recompute_guard_assignments()


func _apply_due_push_events(covered: float) -> void:
	while _active_move_next_push < _active_move_pushes.size():
		var event: Dictionary = _active_move_pushes[_active_move_next_push]
		if float(event.at_distance) > covered + 0.75:
			break
		_apply_push_event(event)
		_active_move_next_push += 1


func _apply_push_event(event: Dictionary) -> void:
	var target: Dictionary = event.unit
	if target.is_empty() or not target.alive:
		return
	var old_pos: Vector2 = target.pos
	var new_pos: Vector2 = event.new_pos
	_set_unit_pos(target, new_pos)
	# Logical position updates immediately; draw a short slide towards it.
	var target_id: String = str(target.id)
	var slide: Vector2 = old_pos - new_pos
	_visual_offsets[target_id] = slide
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: _visual_offsets[target_id] = slide * (1.0 - t), 0.0, 1.0, 0.14)
	tw.tween_callback(func() -> void: _visual_offsets[target_id] = Vector2.ZERO)
	_log("%s 撞开了 %s。" % [str(event.by_name), target.name], Cfg.COLOR_BLUE)


func _set_move_progress(unit: Dictionary, path: Array[Vector2], lens: Array[float], total: float, t: float) -> void:
	var wanted := clampf(t, 0.0, 1.0) * total
	var passed := 0.0
	for i in range(lens.size()):
		var seg_len: float = lens[i]
		if wanted <= passed + seg_len + 0.00001 or i == lens.size() - 1:
			var f := clampf((wanted - passed) / maxf(seg_len, 0.0001), 0.0, 1.0)
			var p: Vector2 = path[i].lerp(path[i + 1], f)
			_set_unit_pos(unit, p)
			var seg_vec: Vector2 = path[i + 1] - path[i]
			if seg_vec.length() > 0.001:
				var dir := seg_vec.normalized()
				if unit.id == "greta":
					greta_visual.direction = dir
				elif unit.id == "katherine":
					katherine_visual.direction = dir
				elif unit.id == "judith":
					judith_visual.direction = dir
			_apply_due_push_events(wanted)
			return
		passed += seg_len


# ---------------------------------------------------------------------------
# Skills and damage
# ---------------------------------------------------------------------------

func _cast_skill(unit: Dictionary, target: Dictionary, skill_key: String) -> void:
	var skill: Dictionary = Cfg.SKILLS[skill_key]
	_set_banner("%s的回合 · 施放【%s】" % [unit.name, skill.name])
	_log("%s 施放【%s】。" % [unit.name, skill.name], Cfg.COLOR_CREAM)
	match skill.kind:
		"single":
			await _cast_single(unit, target, skill_key, skill)
		"cat":
			await _cast_cat(unit, target, skill)
		"dragon":
			await _cast_dragon(unit, target, skill)
		"light":
			await _cast_light(unit, target, skill)
		"heal":
			await _cast_heal(unit, skill)
		_:
			await _cast_single(unit, target, skill_key, skill)


func _cast_single(unit: Dictionary, target: Dictionary, skill_key: String, skill: Dictionary) -> void:
	if skill_key == "bounce":
		await _cast_bounce(unit, target, skill)
		return
	var dir: Vector2 = (target.pos - unit.pos).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	if unit.id == "judith":
		judith_visual.direction = dir
		judith_visual.play_sword(dir, 0.32)
		_add_thrust(unit.pos + dir * 28.0, target.pos, Color("fff3a8"), 7.0, 0.28)
	elif unit.id == "katherine":
		katherine_visual.direction = dir
		katherine_visual.play_sword(dir, 0.32)
		_add_thrust(unit.pos + dir * 28.0, target.pos, Color("ffe6a1"), 6.0, 0.25)
	else:
		greta_visual.direction = dir
		greta_visual.play_sword(dir, 0.30)
		_add_thrust(unit.pos + dir * 26.0, target.pos, Color("cfd68e"), 5.0, 0.25)
	await _wait(0.11)
	_apply_attack_damage(unit, target, float(skill.damage), str(skill.name))
	await _wait(0.27)


func _cast_light(unit: Dictionary, target: Dictionary, skill: Dictionary) -> void:
	var center: Vector2 = target.pos
	var dir: Vector2 = center - unit.pos
	if dir.length() < 0.001:
		dir = Vector2.RIGHT
	else:
		dir = dir.normalized()
	if unit.id == "judith":
		judith_visual.direction = dir
		judith_visual.play_sword(dir, 0.34)
	_add_thrust(unit.pos + dir * 24.0, center, Color("fff2a0"), 6.0, 0.30)
	_light_fx.append({"center": center, "radius": float(skill.radius), "age": 0.0, "duration": 0.52})
	_log("%s 吟唱光魔法，圣光落在敌群中。" % unit.name, Cfg.COLOR_GOLD)
	await _wait(0.20)
	var victims := _light_victims(center, float(skill.radius), unit)
	for victim in victims:
		_apply_attack_damage(unit, victim, float(skill.damage), str(skill.name), false)
	_check_battle_end()
	await _wait(0.32)


func _cast_heal(unit: Dictionary, skill: Dictionary) -> void:
	var amount := float(skill.heal)
	var healed_any := false
	for other in units:
		if not other.alive or other.team != unit.team:
			continue
		var before: float = float(other.hp)
		var after: float = minf(float(other.max_hp), before + amount)
		if after > before:
			other.hp = after
			var gained := int(round(after - before))
			healed_any = true
			DamageText.pop_ex(self, other.pos + _offset_for(other.id), "+%d" % gained, Cfg.COLOR_GREEN, 26, Vector2(0.0, 12.0))
			_log("%s 恢复 %d 点生命。" % [other.name, gained], Cfg.COLOR_GREEN)
		_heal_fx.append({"unit_id": other.id, "age": 0.0, "duration": 0.62})
	if not healed_any:
		_log("全员已是满血，治疗没有产生恢复。", Cfg.COLOR_MUTED)
	_set_banner("%s的回合 · 【%s】" % [unit.name, str(skill.name)])
	await _wait(0.62)

func _cast_bounce(unit: Dictionary, target: Dictionary, skill: Dictionary) -> void:
	_set_unit_anim_state(unit, "bounce")
	var unit_id: String = unit.id
	var start_offset: Vector2 = _offset_for(unit_id)
	var delta_to_target: Vector2 = target.pos - unit.pos
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: _visual_offsets[unit_id] = delta_to_target * t + Vector2(0.0, -sin(t * PI) * 48.0), 0.0, 1.0, 0.22)
	await tw.finished
	_apply_attack_damage(unit, target, float(skill.damage), str(skill.name))
	await _wait(0.07)
	var landed: Vector2 = _offset_for(unit_id)
	var tw_back := create_tween()
	tw_back.tween_method(func(t: float) -> void: _visual_offsets[unit_id] = landed.lerp(start_offset, t) + Vector2(0.0, -sin(t * PI) * 34.0), 0.0, 1.0, 0.22)
	await tw_back.finished
	_visual_offsets[unit_id] = start_offset
	_set_unit_anim_state(unit, "idle")


func _circle_victims(center: Vector2, radius: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for u in units:
		if u.alive and u.pos.distance_to(center) <= radius + 0.01:
			result.append(u)
	return result


func _light_victims(center: Vector2, radius: float, caster: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for u in _circle_victims(center, radius):
		if u.team != caster.team:
			result.append(u)
	return result


func _cat_victims(center: Vector2, radius: float) -> Array[Dictionary]:
	# Backwards-compatible alias used by early tests and existing cat code.
	return _circle_victims(center, radius)


func _cast_cat(unit: Dictionary, target: Dictionary, skill: Dictionary) -> void:
	_cat_active = true
	_cat_phase = "fly"
	_cat_clock = 0.0
	_cat_from = unit.pos + Vector2(0.0, -20.0)
	_cat_landing = target.pos
	var to_target: Vector2 = _cat_landing - unit.pos
	var away: Vector2 = to_target.normalized() if to_target.length() > 0.01 else Vector2.RIGHT
	_cat_flee_dir = away.rotated(deg_to_rad(-140.0))
	_log("格蕾塔 投出黑猫！落地范围会伤到所有人（包括自己）。", Cfg.COLOR_GOLD)
	await _wait(Cfg.CAT_AIR_TIME)
	_cat_phase = "land"
	_cat_clock = 0.0
	await _wait(Cfg.CAT_LAND_TIME)
	_cat_phase = "scratch"
	_cat_clock = 0.0
	_log("黑猫抓挠！", Cfg.COLOR_GOLD)
	await _wait(Cfg.CAT_SCRATCH_TIME)
	var victims := _cat_victims(_cat_landing, float(skill.radius))
	for victim in victims:
		_apply_attack_damage(unit, victim, float(skill.damage), str(skill.name), false)
	_check_battle_end()
	await _wait(0.18)
	_cat_phase = "flee"
	_cat_clock = 0.0
	await _wait(Cfg.CAT_FLEE_TIME)
	_cat_phase = "return"
	_cat_clock = 0.0
	DamageText.pop_ex(self, _get_unit("greta").pos + Vector2(0.0, -66.0), "喵～", Cfg.COLOR_CREAM, 20)
	await _wait(Cfg.CAT_RETURN_TIME)
	_cat_active = false
	_cat_phase = ""


func _ray_hits(origin: Vector2, direction: Vector2, point: Vector2, half_width: float) -> bool:
	var rel := point - origin
	var along := rel.dot(direction)
	if along < -0.001:
		return false
	var perpendicular := absf(rel.x * direction.y - rel.y * direction.x)
	return perpendicular <= half_width + 0.001


func _dragon_victims(caster_id: String, origin: Vector2, direction: Vector2, width: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for u in units:
		if not u.alive or u.id == caster_id:
			continue
		if _ray_hits(origin, direction, u.pos, width * 0.5):
			result.append(u)
	return result


func _cast_dragon(unit: Dictionary, target: Dictionary, skill: Dictionary) -> void:
	_dragon_active = true
	_dragon_phase = "summon"
	_dragon_clock = 0.0
	_dragon_origin = unit.pos
	_dragon_dir = (target.pos - unit.pos).normalized()
	if _dragon_dir == Vector2.ZERO:
		_dragon_dir = Vector2.RIGHT
	greta_visual.direction = _dragon_dir
	_log("格蕾塔 召唤龙……射线会贯穿敌人，也会误伤自己人！", Cfg.COLOR_GOLD)
	await _wait(Cfg.DRAGON_SUMMON_TIME)
	_dragon_phase = "beam"
	_dragon_clock = 0.0
	greta_dragon_count += 1
	_set_banner("格蕾塔的回合 · 【龙射线】贯穿！")
	_log("【龙射线】发射！", Cfg.COLOR_GOLD)
	var victims := _dragon_victims(unit.id, _dragon_origin, _dragon_dir, float(skill.width))
	for victim in victims:
		_apply_attack_damage(unit, victim, float(skill.damage), str(skill.name), false)
	_check_battle_end()
	await _wait(Cfg.DRAGON_BEAM_TIME)
	_dragon_phase = "fade"
	_dragon_clock = 0.0
	await _wait(Cfg.DRAGON_FADE_TIME)
	_dragon_active = false
	_dragon_phase = ""


func _apply_attack_damage(source: Dictionary, target: Dictionary, base_damage: float, skill_name: String, check_end: bool = true) -> int:
	var amount := base_damage
	if source.id == "katherine" and int(source.buff_turns) > 0:
		amount *= float(Cfg.KATHERINE_BUFF_DAMAGE)
	return _apply_damage(target, amount, source, skill_name, check_end)


func _apply_damage(target: Dictionary, amount: float, source: Dictionary, skill_name: String, check_end: bool = true) -> int:
	if not target.alive:
		return 0
	var final_damage := int(floor(amount + 0.00001))
	if final_damage <= 0:
		return 0
	var absorbed := minf(float(target.shield), float(final_damage))
	target.shield = maxf(0.0, float(target.shield) - absorbed)
	var hp_damage := float(final_damage) - absorbed
	target.hp = maxf(0.0, float(target.hp) - hp_damage)
	target.hit_flash = 0.18
	var feet: Vector2 = target.pos + _offset_for(target.id)
	if absorbed > 0.0:
		DamageText.pop_ex(self, feet, "护盾 -%d" % int(round(absorbed)), Cfg.COLOR_BLUE, 22, Vector2(0.0, 16.0))
	if hp_damage > 0.0:
		DamageText.pop_ex(self, feet, "-%d" % int(round(hp_damage)), Cfg.COLOR_RED, 32 if hp_damage >= 20.0 else 26)
	if absorbed > 0.0 and hp_damage <= 0.0:
		_log("%s 的护盾吸收 %d 点伤害。" % [target.name, final_damage], Cfg.COLOR_BLUE)
	elif absorbed > 0.0:
		_log("%s 受到 %d 点伤害（护盾吸收 %d）。" % [target.name, final_damage, int(round(absorbed))], Cfg.COLOR_RED)
	else:
		_log("%s 受到 %d 点伤害。" % [target.name, final_damage], Cfg.COLOR_RED)
	if float(target.hp) <= 0.0:
		target.hp = 0.0
		target.alive = false
		target.shield = 0.0
		target.gauge = 0.0
		target.buff_turns = 0
		if target.team == "enemy":
			_set_unit_anim_state(target, "death")
		if relations != null:
			relations.remove_unit(str(target.id))
		_recompute_guard_assignments()
		_log("%s 倒下了！" % target.name, Cfg.COLOR_GOLD)
		DamageText.pop_ex(self, feet, "倒下", Cfg.COLOR_MUTED, 22, Vector2(0.0, -34.0))
	if check_end:
		_check_battle_end()
	return final_damage


func _check_battle_end() -> void:
	if mode != "battle":
		return
	var enemies_alive := 0
	var party_alive := 0
	for u in units:
		if not u.alive:
			continue
		if u.team == "enemy":
			enemies_alive += 1
		else:
			party_alive += 1
	if enemies_alive == 0:
		_finish_battle(true)
	elif party_alive == 0:
		_finish_battle(false)


func _finish_battle(victory: bool) -> void:
	if mode == "ended":
		return
	mode = "ended"
	won = victory
	actor = ""
	resolution = false
	banner_text = "战斗胜利！" if victory else "战斗失败…"
	_log("战斗胜利！" if victory else "全员倒下，战斗失败。", Cfg.COLOR_GOLD)
	resolved.emit(victory)
	# The battle loop calls _reveal_result after the final effects and order-cleanup animation.


# ---------------------------------------------------------------------------
# Input: dragging during deployment, speed and pause buttons during battle
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == int(Cfg.TACTICAL_PAUSE_KEY) or event.physical_keycode == int(Cfg.TACTICAL_PAUSE_KEY):
			if mode == "battle":
				if tactical_pause:
					_resume_from_tactical_pause()
				elif not paused:
					pause_after_turn_requested = not pause_after_turn_requested
					_log("本回合结束后将进入战术暂停。" if pause_after_turn_requested else "已取消回合结束后的暂停。", Cfg.COLOR_GOLD)
					queue_redraw()
				return
	if _relation_edit_active():
		_handle_relation_input(event)
		return
	if mode != "deploy" or planning_phase != "":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging_id = _pick_party_at(event.position)
			hovered_id = dragging_id
		else:
			_end_drag()
		queue_redraw()
	elif event is InputEventMouseMotion:
		if dragging_id != "":
			_drag_unit_to(dragging_id, event.position)
		else:
			hovered_id = _pick_party_at(event.position)
		queue_redraw()


# ---------------------------------------------------------------------------
# Relationship editing: data lives in CombatRelations; this is only one view.
# ---------------------------------------------------------------------------

func _live_relation_links() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if relations == null:
		return out
	for link in relations.links():
		var source := _get_unit(str(link.source_id))
		var target := _get_unit(str(link.target_id))
		if source.is_empty() or target.is_empty() or not source.alive or not target.alive:
			continue
		if relations.kind_for_pair(source, target) != str(link.kind):
			continue
		out.append(link)
	return out


func _relation_palette(kind: String) -> Array:
	if kind == str(Relations.ATTACK):
		return [Color("ffc66e"), Color("ff7a70"), Color("ffd39b")]
	return [Color("70e2d2"), Color("b6f2cf"), Color("aef1e0")]


func _relation_label(kind: String) -> String:
	return "攻击" if kind == str(Relations.ATTACK) else "守护"


func _relation_bend_index(source_id: String, target_id: String) -> int:
	var ids: Array[String] = []
	for link in relations.links():
		if str(link.target_id) != target_id:
			continue
		if str(link.source_id) != source_id:
			ids.append(str(link.source_id))
	ids.append(source_id)
	ids.sort()
	return ids.find(source_id)


func _relation_bend_for(source_id: String, target_id: String) -> float:
	# Fan arrows sharing a target: alternate above/below, with growing arcs.
	var idx := maxi(_relation_bend_index(source_id, target_id), 0)
	var side := 1.0 if idx % 2 == 0 else -1.0
	return side * (28.0 + 16.0 * float(int(idx / 2)))


func _relation_curve_for(link: Dictionary) -> Array[Vector2]:
	var source := _get_unit(str(link.source_id))
	var target := _get_unit(str(link.target_id))
	if source.is_empty() or target.is_empty():
		return []
	var bend := _relation_bend_for(str(link.source_id), str(link.target_id))
	return RelationArrows.sample_curve(source.pos, target.pos, bend)


func _draw_diamond_at(center: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center + Vector2(0.0, -radius), center + Vector2(radius, 0.0), center + Vector2(0.0, radius), center + Vector2(-radius, 0.0)]), color)


func _draw_relation_label(text: String, at: Vector2, color: Color, alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var fs := 13
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var rect := Rect2(at.x - text_size.x * 0.5 - 5.0, at.y - text_size.y - 5.0, text_size.x + 10.0, text_size.y + 5.0)
	draw_rect(rect, Color(0.05, 0.08, 0.12, 0.80 * alpha))
	draw_rect(rect, Color(color.r, color.g, color.b, 0.42 * alpha), false, 1.0)
	draw_string(font, Vector2(rect.position.x + 5.0, rect.position.y + text_size.y - 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(color.r, color.g, color.b, alpha))


func _draw_relation_link(link: Dictionary, alpha: float) -> void:
	var target := _get_unit(str(link.target_id))
	var curve := _relation_curve_for(link)
	if target.is_empty() or curve.size() < 2:
		return
	var kind := str(link.kind)
	var palette := _relation_palette(kind)
	RelationArrows.draw_arrow(self, curve, palette[0], palette[1], 3.2, alpha, false, 12.0)
	for t in [0.32, 0.68]:
		var dot_color: Color = palette[2]
		dot_color.a = 0.85 * alpha
		_draw_diamond_at(RelationArrows.point_at(curve, float(t)), 3.6, dot_color)
	var label_pos := RelationArrows.point_at(curve, 0.5) + Vector2(0.0, -12.0)
	var label_color: Color = palette[2]
	_draw_relation_label("%s %s" % [_relation_label(kind), str(target.name)], label_pos, label_color, alpha)


func _should_show_relation_arrows() -> bool:
	# Arrows are an editing / planning aid only; normal battle stays clean.
	return relations != null and _relation_edit_active()


func _draw_relation_arrows() -> void:
	if not _should_show_relation_arrows():
		return
	var arrow_alpha := 1.0
	if mode == "battle":
		arrow_alpha = clampf(pause_fx_amount, 0.0, 1.0)
	if arrow_alpha <= 0.001:
		return
	for link in _live_relation_links():
		if str(link.source_id) == _relation_drag_source:
			continue
		_draw_relation_link(link, arrow_alpha)
	if _relation_drag_source != "":
		_draw_relation_preview()


func _draw_relation_preview() -> void:
	var source := _get_unit(_relation_drag_source)
	if source.is_empty() or not source.alive:
		return
	var target := _get_unit(_relation_hover_target)
	var kind := ""
	if not target.is_empty() and target.alive:
		kind = relations.kind_for_pair(source, target)
	if kind != "":
		var bend := _relation_bend_for(str(source.id), str(target.id))
		var curve := RelationArrows.sample_curve(source.pos, target.pos, bend)
		var palette := _relation_palette(kind)
		RelationArrows.draw_arrow(self, curve, palette[0], palette[1], 3.8, 1.0, false, 12.0)
		_draw_diamond_at(RelationArrows.point_at(curve, 0.5), 4.5, palette[2])
		var label_pos := RelationArrows.point_at(curve, 0.5) + Vector2(0.0, -12.0)
		_draw_relation_label("%s %s" % [_relation_label(kind), str(target.name)], label_pos, palette[2], 1.0)
		draw_arc(target.pos, float(Cfg.DRAG_RADIUS) - 12.0, 0.0, TAU, 48, palette[2], 2.5, true)
		draw_arc(source.pos, 40.0, 0.0, TAU, 40, Color(palette[0], 0.7), 2.0, true)
		return
	var endpoint: Vector2 = _relation_drag_pos
	var distance: float = source.pos.distance_to(endpoint)
	if distance > 1.0:
		var bend := clampf(distance * 0.18, 16.0, 56.0)
		var curve := RelationArrows.sample_curve(source.pos, endpoint, bend, 26.0, 0.0, 24)
		RelationArrows.draw_arrow(self, curve, Color("b7c7dc"), Color("9fb1c8"), 2.8, 0.95, true, 10.0)
		_draw_relation_label("松开：取消当前关系", endpoint + Vector2(0.0, -22.0), Color("cfdbea"), 0.95)
	draw_arc(source.pos, 40.0, 0.0, TAU, 40, Color(0.72, 0.81, 0.92, 0.75), 2.0, true)


func _pick_any_unit_at(point: Vector2, max_distance: float = 54.0) -> String:
	var best := max_distance + 0.01
	var found := ""
	for u in units:
		if not u.alive:
			continue
		var d: float = u.pos.distance_to(point)
		if d < best:
			best = d
			found = str(u.id)
	return found


func _relation_arrow_source_at(point: Vector2) -> String:
	var best := 15.0
	var found := ""
	for link in _live_relation_links():
		var curve := _relation_curve_for(link)
		if curve.size() < 2:
			continue
		var d := RelationArrows.distance_to_polyline(point, curve)
		if d < best:
			best = d
			found = str(link.source_id)
	return found


func _relation_source_at(point: Vector2) -> String:
	var inner := _pick_any_unit_at(point, 28.0)
	if inner != "":
		return inner
	var arrow_source := _relation_arrow_source_at(point)
	if arrow_source != "":
		return arrow_source
	return _pick_any_unit_at(point, float(Cfg.DRAG_RADIUS))


func _handle_relation_input(event: InputEvent) -> void:
	if _pause_exiting:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_relation_drag(event.position)
		else:
			_finish_relation_drag(event.position)
		queue_redraw()
	elif event is InputEventMouseMotion and _relation_drag_source != "":
		_update_relation_drag(event.position)
		queue_redraw()


func _begin_relation_drag(point: Vector2) -> void:
	if not _relation_edit_active():
		return
	var source_id := _relation_source_at(point)
	if source_id == "":
		return
	_relation_drag_source = source_id
	_relation_drag_origin = point
	_relation_drag_pos = point
	_relation_hover_target = ""
	_update_relation_drag(point)
	queue_redraw()


func _update_relation_drag(point: Vector2) -> void:
	_relation_drag_pos = point
	_relation_hover_target = ""
	if _relation_drag_source == "":
		return
	var candidate_id := _pick_any_unit_at(point, 60.0)
	if candidate_id == "" or candidate_id == _relation_drag_source:
		return
	var source := _get_unit(_relation_drag_source)
	var candidate := _get_unit(candidate_id)
	if not source.is_empty() and not candidate.is_empty() and relations.kind_for_pair(source, candidate) != "":
		_relation_hover_target = candidate_id


func _finish_relation_drag(point: Vector2) -> void:
	if _relation_drag_source == "":
		return
	var source_id: String = _relation_drag_source
	_update_relation_drag(point)
	var target_id: String = _relation_hover_target
	var moved: bool = point.distance_to(_relation_drag_origin) >= 10.0
	_relation_drag_source = ""
	_relation_hover_target = ""
	if target_id != "":
		_set_relation_from_ui(source_id, target_id)
	elif moved:
		_clear_relation_from_ui(source_id)
	queue_redraw()


func _set_relation_from_ui(source_id: String, target_id: String) -> void:
	var source := _get_unit(source_id)
	var target := _get_unit(target_id)
	if source.is_empty() or target.is_empty():
		return
	var kind: String = relations.kind_for_pair(source, target)
	if kind == "":
		return
	relations.set_link(source, target)
	_recompute_guard_assignments()
	_log("%s → %s：%s。" % [source.name, target.name, _relation_label(kind)], Cfg.COLOR_GOLD)
	queue_redraw()


func _clear_relation_from_ui(source_id: String) -> void:
	if relations == null or not relations.has_link(source_id):
		return
	var source := _get_unit(source_id)
	relations.clear(source_id)
	_recompute_guard_assignments()
	_log("%s 的关系已取消。" % str(source.get("name", source_id)), Cfg.COLOR_MUTED)
	queue_redraw()

func _pick_party_at(point: Vector2) -> String:
	var best := float(Cfg.DRAG_RADIUS) + 0.01
	var found := ""
	for u in units:
		if u.team != "party" or not u.alive:
			continue
		var d: float = u.pos.distance_to(point)
		if d < best:
			best = d
			found = u.id
	return found


func _drag_unit_to(unit_id: String, point: Vector2) -> void:
	var unit := _get_unit(unit_id)
	if unit.is_empty():
		return
	var target := Vector2(
		clampf(point.x, Cfg.DEPLOY_RECT.position.x, Cfg.DEPLOY_RECT.end.x),
		clampf(point.y, Cfg.DEPLOY_RECT.position.y, Cfg.DEPLOY_RECT.end.y)
	)
	for other in units:
		if other.id != unit_id and other.team == "party" and other.alive:
			if other.pos.distance_to(target) < float(Cfg.DEPLOY_MIN_DISTANCE):
				return
	_set_unit_pos(unit, target)
	_recompute_guard_assignments()


func _end_drag() -> void:
	dragging_id = ""


func _on_primary_pressed() -> void:
	# The big gold button advances the staged flow: deploy -> command setup -> battle.
	if mode == "deploy":
		if planning_phase == "":
			_enter_initial_relation_planning()
		elif planning_phase == "initial":
			_start_battle()
	elif mode == "battle" and tactical_pause:
		_resume_from_tactical_pause()


func _enter_initial_relation_planning() -> void:
	if mode != "deploy" or planning_phase != "":
		return
	planning_phase = "initial"
	dragging_id = ""
	hovered_id = ""
	_relation_drag_source = ""
	_relation_hover_target = ""
	start_button.text = "继续 · 开战"
	banner_text = "战前关系设置 · 拖出箭头设置守护 / 攻击"
	queue_redraw()


func _relation_edit_active() -> bool:
	return (mode == "deploy" and planning_phase == "initial") or (mode == "battle" and tactical_pause)


func _enter_tactical_pause() -> void:
	if mode != "battle" or tactical_pause:
		return
	tactical_pause = true
	pause_after_turn_requested = false
	paused = false
	actor = ""
	resolution = false
	dragging_id = ""
	_relation_drag_source = ""
	_relation_hover_target = ""
	Engine.time_scale = 1.0
	_refresh_control_texts()
	start_button.text = "继续战斗"
	start_button.show()
	speed_button.hide()
	pause_button.hide()
	restart_button.hide()
	banner_text = "战术暂停 · 本回合已结束 · 拖动箭头调整关系"
	_log("战术暂停：调整守护 / 攻击关系，按空格或「继续战斗」恢复。", Cfg.COLOR_GOLD)
	_pause_exiting = false
	start_button.disabled = false
	# Entrance: fade in + slight outward-to-home scale for the props and border.
	if _pause_fx_tween != null and _pause_fx_tween.is_valid():
		_pause_fx_tween.kill()
	pause_fx_amount = 0.0
	_pause_fx_tween = create_tween()
	_pause_fx_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pause_fx_tween.tween_property(self, "pause_fx_amount", 1.0, float(Cfg.PAUSE_FX_IN_TIME))
	queue_redraw()


func _resume_from_tactical_pause() -> void:
	if not tactical_pause or _pause_exiting:
		return
	# Exit: keep the battle frozen for a brief fade-out, then resume.
	_pause_exiting = true
	pause_after_turn_requested = false
	_relation_drag_source = ""
	_relation_hover_target = ""
	start_button.disabled = true
	if _pause_fx_tween != null and _pause_fx_tween.is_valid():
		_pause_fx_tween.kill()
	_pause_fx_tween = create_tween()
	_pause_fx_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_pause_fx_tween.tween_property(self, "pause_fx_amount", 0.0, float(Cfg.PAUSE_FX_OUT_TIME))
	await _pause_fx_tween.finished
	if not is_inside_tree():
		return
	tactical_pause = false
	_pause_exiting = false
	pause_fx_amount = 0.0
	start_button.hide()
	start_button.disabled = false
	speed_button.show()
	pause_button.show()
	restart_button.show()
	Engine.time_scale = normal_speed
	_refresh_control_texts()
	banner_text = "战斗继续！行动顺序已恢复。"
	_log("战斗继续！", Cfg.COLOR_CREAM)
	queue_redraw()

func _start_battle() -> void:
	if mode != "deploy":
		return
	mode = "battle"
	planning_phase = ""
	tactical_pause = false
	pause_after_turn_requested = false
	pause_fx_amount = 0.0
	_pause_exiting = false
	if _pause_fx_tween != null and _pause_fx_tween.is_valid():
		_pause_fx_tween.kill()
	_relation_drag_source = ""
	_relation_hover_target = ""
	action_count = 0
	greta_dragon_count = 0
	round_clock = 0.0
	battle_clock = 0.0
	actor = ""
	resolution = false
	battle_log.clear()
	dragging_id = ""
	hovered_id = ""
	for u in units:
		u.gauge = 0.0
	_recompute_guard_assignments()
	order_queue = _simulate_order(int(Cfg.ORDER_PREVIEW))
	_order_anim_active = false
	start_button.hide()
	speed_button.show()
	pause_button.show()
	restart_button.show()
	normal_speed = 1.0
	paused = false
	Engine.time_scale = 1.0
	_refresh_control_texts()
	banner_text = "战斗开始！行动顺序已排好，直接开打！"
	_log("战斗开始！", Cfg.COLOR_CREAM)
	_battle_loop()


func _cycle_speed() -> void:
	if mode != "battle" or tactical_pause:
		return
	var idx := Cfg.SPEED_STEPS.find(normal_speed)
	idx = (idx + 1) % Cfg.SPEED_STEPS.size()
	normal_speed = float(Cfg.SPEED_STEPS[idx])
	if not paused:
		Engine.time_scale = normal_speed
	_refresh_control_texts()


func _toggle_pause() -> void:
	if mode != "battle" or tactical_pause:
		return
	paused = not paused
	Engine.time_scale = 0.0 if paused else normal_speed
	_refresh_control_texts()


func _refresh_control_texts() -> void:
	speed_button.text = "速度 ×%d" % int(normal_speed)
	pause_button.text = "继续" if paused else "暂停"


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().call_deferred("reload_current_scene")


func _set_banner(text: String) -> void:
	banner_text = text


func _log(text: String, color: Color = Cfg.COLOR_CREAM) -> void:
	battle_log.append({"text": text, "color": color})
	while battle_log.size() > int(Cfg.LOG_LIMIT):
		battle_log.pop_front()


# ---------------------------------------------------------------------------
# Process: effect clocks, input cleanup, redraw
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	dust_clock += delta
	if mode == "battle":
		battle_clock += delta
	for u in units:
		u.anim_clock = float(u.anim_clock) + delta
		if float(u.hit_flash) > 0.0:
			u.hit_flash = maxf(0.0, float(u.hit_flash) - delta)
	for i in range(_thrusts.size() - 1, -1, -1):
		_thrusts[i].age = float(_thrusts[i].age) + delta
		if float(_thrusts[i].age) >= float(_thrusts[i].duration):
			_thrusts.remove_at(i)
	if not _support_fx.is_empty():
		_support_fx.clock = float(_support_fx.clock) + delta
		if float(_support_fx.clock) >= float(_support_fx.duration):
			_support_fx = {}
	if _cat_active:
		_cat_clock += delta
	if _dragon_active:
		_dragon_clock += delta
	for i in range(_light_fx.size() - 1, -1, -1):
		_light_fx[i].age = float(_light_fx[i].age) + delta
		if float(_light_fx[i].age) >= float(_light_fx[i].duration):
			_light_fx.remove_at(i)
	for i in range(_heal_fx.size() - 1, -1, -1):
		_heal_fx[i].age = float(_heal_fx[i].age) + delta
		if float(_heal_fx[i].age) >= float(_heal_fx[i].duration):
			_heal_fx.remove_at(i)
	if dragging_id != "" and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_end_drag()
	if _relation_drag_source != "" and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_finish_relation_drag(_relation_drag_pos)
	queue_redraw()


func _set_unit_anim_state(unit: Dictionary, new_state: String) -> void:
	unit.anim_state = new_state
	unit.anim_clock = 0.0


func _add_thrust(from_pos: Vector2, to_pos: Vector2, color: Color, width: float, duration: float) -> void:
	_thrusts.append({"from": from_pos, "to": to_pos, "color": color, "width": width, "age": 0.0, "duration": duration})


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0.0, 0.0, 960.0, 640.0), Cfg.COLOR_BG)
	draw_rect(Cfg.FIELD_RECT, Cfg.COLOR_FIELD)
	var inner_w := Cfg.FIELD_RECT.size.x - 30.0
	var inner_h := Cfg.FIELD_RECT.size.y - 30.0
	for i in range(112):
		var point := Cfg.FIELD_RECT.position + Vector2(15.0 + fposmod(i * 137.0, inner_w), 18.0 + fposmod(i * 83.0, inner_h))
		draw_line(point, point + Vector2(sin(dust_clock * 0.7 + i) * 3.0, -7.0), Color("a9b38a"), 2.0)
	draw_rect(Cfg.ARENA, Color(0.05, 0.08, 0.06, 0.28), false, 1.5)
	if mode == "deploy" and planning_phase == "":
		draw_rect(Cfg.DEPLOY_RECT, Color(0.62, 0.82, 0.96, 0.09))
		draw_rect(Cfg.DEPLOY_RECT, Color(0.70, 0.90, 1.0, 0.65), false, 2.0)
		draw_string(font, Cfg.DEPLOY_RECT.position + Vector2(6.0, 20.0), "布阵区 · 可拖动角色", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("d6e9f5"))
	if _cat_active and _cat_phase in ["fly", "land", "scratch"]:
		_draw_cat_telegraph()
	_draw_deploy_selection()
	_draw_all_units()
	_draw_relation_arrows()
	_draw_foreground_effects()
	_draw_tactical_pause_filter()
	if mode != "deploy" or planning_phase == "initial":
		_draw_status_bars(font)
	_draw_order_table(font)
	_draw_top_banner(font)
	_draw_bottom_hud(font)
	_draw_tactical_pause_frame(font)


func _draw_deploy_selection() -> void:
	if mode != "deploy" or planning_phase != "":
		return
	for u in units:
		if u.team != "party" or not u.alive:
			continue
		if u.id == dragging_id:
			draw_arc(u.pos, float(Cfg.DRAG_RADIUS) - 8.0, 0.0, TAU, 48, Cfg.COLOR_GOLD, 2.5, true)
			draw_circle(u.pos, 7.0, Cfg.COLOR_GOLD)
		elif u.id == hovered_id:
			draw_arc(u.pos, float(Cfg.DRAG_RADIUS) - 8.0, 0.0, TAU, 48, Color(0.93, 0.86, 0.72, 0.55), 1.5, true)


func _draw_shadow(pos: Vector2) -> void:
	draw_set_transform(pos + Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 25.0, Color(0.03, 0.05, 0.07, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_all_units() -> void:
	var g := _get_unit("greta")
	var g_draw: Vector2 = g.pos + _offset_for("greta")
	_draw_shadow(g_draw)
	greta_visual.draw_on(g_draw, false, not g.alive)
	var k := _get_unit("katherine")
	var k_draw: Vector2 = k.pos + _offset_for("katherine")
	_draw_shadow(k_draw)
	katherine_visual.draw_on(k_draw, false, not k.alive)
	var j := _get_unit("judith")
	var j_draw: Vector2 = j.pos + _offset_for("judith")
	_draw_shadow(j_draw)
	judith_visual.draw_on(j_draw, false, not j.alive)
	for e in units:
		if e.team != "enemy":
			continue
		var e_pos: Vector2 = e.pos + _offset_for(e.id)
		_draw_shadow(e_pos)
		var tint := Color(1.45, 1.45, 1.45) if float(e.hit_flash) > 0.0 else Color.WHITE
		SlimeVisual.draw_on(self, e_pos, str(e.anim_state), float(e.anim_clock), tint)


func _draw_cat_telegraph() -> void:
	var radius := float(Cfg.SKILLS.cat.radius)
	var pulse := 0.5 + 0.5 * sin(_cat_clock * 20.0)
	draw_circle(_cat_landing, radius, Color(0.95, 0.38, 0.28, 0.10))
	draw_arc(_cat_landing, radius, 0.0, TAU, 72, Color(0.98, 0.58, 0.39, 0.65 + 0.25 * pulse), 2.5, true)
	draw_arc(_cat_landing, radius * 0.55, 0.0, TAU, 48, Color(0.98, 0.58, 0.39, 0.28), 1.5, true)
	draw_string(ThemeDB.fallback_font, _cat_landing + Vector2(-radius, -radius - 10.0), "黑猫落点", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ffd2a8"))


func _draw_foreground_effects() -> void:
	for u in units:
		if float(u.hit_flash) > 0.0:
			var a := clampf(float(u.hit_flash) / 0.18, 0.0, 1.0)
			draw_arc(u.pos + _offset_for(u.id), 40.0 + (1.0 - a) * 8.0, 0.0, TAU, 36, Color(1.0, 0.86, 0.70, 0.55 * a), 3.0, true)
	_draw_thrusts()
	_draw_support_fx()
	_draw_light_fx()
	_draw_heal_fx()
	_draw_cat()
	_draw_dragon()


func _draw_thrusts() -> void:
	for fx in _thrusts:
		var t := clampf(float(fx.age) / float(fx.duration), 0.0, 1.0)
		var alpha := 1.0 - t
		var col: Color = fx.color
		var from_pos: Vector2 = fx.from
		var to_pos: Vector2 = fx.to
		draw_line(from_pos, to_pos, Color(col.r, col.g, col.b, 0.75 * alpha), float(fx.width) * (1.0 - 0.55 * t), true)
		draw_line(from_pos, to_pos, Color(1.0, 1.0, 1.0, 0.9 * alpha), maxf(1.0, float(fx.width) * 0.24 * (1.0 - t)), true)
		draw_arc(to_pos, 6.0 + 12.0 * t, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.85 * alpha), 2.0, true)


func _draw_support_fx() -> void:
	if _support_fx.is_empty():
		return
	var u := _get_unit(str(_support_fx.unit))
	if u.is_empty():
		return
	var t := clampf(float(_support_fx.clock) / float(_support_fx.duration), 0.0, 1.0)
	var alpha := 1.0 - t
	if _support_fx.kind == "shield":
		var radius := 42.0 + sin(t * PI) * 8.0
		draw_arc(u.pos, radius, 0.0, TAU, 48, Color(0.55, 0.85, 1.0, 0.9 * alpha), 3.0, true)
		draw_arc(u.pos, radius - 6.0, 0.0, TAU, 48, Color(0.75, 0.95, 1.0, 0.38 * alpha), 2.0, true)
	elif _support_fx.kind == "buff":
		draw_arc(u.pos, 38.0 + 18.0 * t, 0.0, TAU, 48, Color(1.0, 0.84, 0.45, 0.85 * alpha), 3.0, true)
		for i in range(4):
			var star_angle := t * TAU + i * PI * 0.5
			var star_pos: Vector2 = u.pos + Vector2(cos(star_angle), sin(star_angle)) * (44.0 + 10.0 * t)
			draw_circle(star_pos, 3.0, Color(1.0, 0.90, 0.60, alpha))


func _draw_light_fx() -> void:
	for fx in _light_fx:
		var t := clampf(float(fx.age) / float(fx.duration), 0.0, 1.0)
		var alpha := 1.0 - t
		var center: Vector2 = fx.center
		var max_radius: float = float(fx.radius)
		var ring_radius := max_radius * (0.55 + 0.45 * minf(t * 2.5, 1.0))
		draw_circle(center, ring_radius, Color(1.0, 0.94, 0.62, 0.08 * alpha))
		draw_arc(center, ring_radius, 0.0, TAU, 64, Color(1.0, 0.93, 0.62, 0.8 * alpha), 3.0, true)
		draw_arc(center, ring_radius * 0.62, 0.0, TAU, 48, Color(1.0, 1.0, 0.86, 0.5 * alpha), 1.5, true)
		for i in range(10):
			var a := TAU * float(i) / 10.0 + t * 0.8
			var inner := center + Vector2(cos(a), sin(a)) * ring_radius * 0.28
			var outer := center + Vector2(cos(a), sin(a)) * ring_radius * 0.95
			draw_line(inner, outer, Color(1.0, 0.95, 0.68, 0.6 * alpha), 2.5, true)


func _draw_heal_fx() -> void:
	for fx in _heal_fx:
		var unit := _get_unit(str(fx.unit_id))
		if unit.is_empty() or not unit.alive:
			continue
		var t := clampf(float(fx.age) / float(fx.duration), 0.0, 1.0)
		var alpha := 1.0 - t
		var center: Vector2 = unit.pos + _offset_for(str(unit.id))
		draw_arc(center, 34.0 + 18.0 * t, 0.0, TAU, 40, Color(0.56, 0.95, 0.68, 0.65 * alpha), 2.5, true)
		for i in range(3):
			var yy := -12.0 - t * 42.0 - float(i) * 10.0
			var xoff := (-1.0 + float(i)) * 12.0
			var spark := center + Vector2(xoff, yy)
			draw_line(spark + Vector2(-5.0, 0.0), spark + Vector2(5.0, 0.0), Color(0.66, 1.0, 0.74, 0.85 * alpha), 2.5, true)
			draw_line(spark + Vector2(0.0, -5.0), spark + Vector2(0.0, 5.0), Color(0.66, 1.0, 0.74, 0.85 * alpha), 2.5, true)

func _draw_cat() -> void:
	if not _cat_active:
		return
	var pos := _cat_from
	var frame := 0
	var flip := 1.0
	var alpha := 1.0
	var draw_size := float(Cfg.CAT_DRAW_SIZE)
	if _cat_phase == "fly":
		var t := clampf(_cat_clock / float(Cfg.CAT_AIR_TIME), 0.0, 1.0)
		pos = _cat_from.lerp(_cat_landing, t) + Vector2(0.0, -sin(t * PI) * 72.0)
		frame = 0
		flip = 1.0 if _cat_landing.x >= _cat_from.x else -1.0
	elif _cat_phase == "land":
		pos = _cat_landing + Vector2(0.0, -12.0)
		frame = 1
		flip = 1.0 if _cat_landing.x >= _cat_from.x else -1.0
	elif _cat_phase == "scratch":
		pos = _cat_landing + Vector2(0.0, -12.0)
		frame = 2
		flip = 1.0 if _cat_landing.x >= _cat_from.x else -1.0
	elif _cat_phase == "flee":
		var t := clampf(_cat_clock / float(Cfg.CAT_FLEE_TIME), 0.0, 1.0)
		pos = _cat_landing + _cat_flee_dir * 120.0 * t + Vector2(0.0, -sin(t * PI) * 26.0)
		frame = 3
		flip = 1.0 if _cat_flee_dir.x >= 0.0 else -1.0
		alpha = 1.0 - 0.85 * t
	elif _cat_phase == "return":
		var t := clampf(_cat_clock / float(Cfg.CAT_RETURN_TIME), 0.0, 1.0)
		var greta_pos: Vector2 = _get_unit("greta").pos
		var start: Vector2 = greta_pos + Vector2(0.0, -176.0)
		var end: Vector2 = greta_pos + Vector2(0.0, -56.0)
		pos = start.lerp(end, t) + Vector2(0.0, sin(t * PI) * 12.0)
		frame = 1
		alpha = clampf(0.25 + t * 2.0, 0.0, 1.0)
		draw_size = float(Cfg.CAT_DRAW_SIZE) * (1.0 - 0.2 * t)
	draw_set_transform(pos.round(), 0.0, Vector2(flip, 1.0))
	draw_texture_rect_region(CAT_SHEET, Rect2(-draw_size * 0.5, -draw_size * 0.5, draw_size, draw_size), Rect2(frame * Cfg.CAT_FRAME_PX, 0, Cfg.CAT_FRAME_PX, Cfg.CAT_FRAME_PX), Color(1.0, 1.0, 1.0, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _cat_phase == "scratch":
		for i in range(4):
			var offset := Vector2(-24.0 + i * 10.0, -30.0)
			draw_line(_cat_landing + offset, _cat_landing + offset + Vector2(13.0, 34.0), Color(1.0, 0.82, 0.52, 0.9), 3.0, true)
	if _cat_phase == "return":
		var greta_pos2: Vector2 = _get_unit("greta").pos
		for i in range(3):
			var spark: Vector2 = greta_pos2 + Vector2(-30.0 + i * 30.0, -62.0 - 8.0 * sin(_cat_clock * 16.0 + i))
			draw_circle(spark, 2.5, Color(1.0, 0.9, 0.6, 0.85))


func _draw_dragon() -> void:
	if not _dragon_active:
		return
	var alpha := 1.0
	var frame := 0
	if _dragon_phase == "summon":
		alpha = clampf(_dragon_clock / float(Cfg.DRAGON_SUMMON_TIME), 0.0, 1.0)
	elif _dragon_phase == "beam":
		frame = 1
	elif _dragon_phase == "fade":
		alpha = clampf(1.0 - _dragon_clock / float(Cfg.DRAGON_FADE_TIME), 0.0, 1.0)
		frame = 1
	if _dragon_phase == "beam":
		_draw_dragon_beam()
	var anchor: Vector2 = _get_unit("greta").pos + Vector2(0.0, -92.0 + sin(_dragon_clock * 9.0) * 4.0) + _dragon_dir * 20.0
	var flip := -1.0 if _dragon_dir.x < 0.0 else 1.0
	var scale := float(Cfg.DRAGON_DRAW_SIZE) / float(Cfg.DRAGON_FRAME_PX)
	draw_set_transform(anchor.round(), 0.0, Vector2(flip * scale, scale))
	draw_texture_rect_region(DRAGON_SHEET, Rect2(-Cfg.DRAGON_FRAME_PX * 0.5, -Cfg.DRAGON_FRAME_PX * 0.5, Cfg.DRAGON_FRAME_PX, Cfg.DRAGON_FRAME_PX), Rect2(frame * Cfg.DRAGON_FRAME_PX, 0, Cfg.DRAGON_FRAME_PX, Cfg.DRAGON_FRAME_PX), Color(1.0, 1.0, 1.0, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_dragon_beam() -> void:
	var direction := _dragon_dir.normalized()
	# The ray is infinite for hit detection and is drawn all the way to the
	# viewport edge, crossing the whole arena and continuing outside the field.
	var end_pos := _clip_ray_to_rect(_dragon_origin, direction, Cfg.VIEWPORT_RECT)
	var length := _dragon_origin.distance_to(end_pos)
	if length < 1.0:
		return
	var width := float(Cfg.SKILLS.dragon.width)
	draw_line(_dragon_origin, end_pos, Color(0.95, 0.42, 0.54, 0.22), width, true)
	draw_line(_dragon_origin, end_pos, Color(1.0, 0.60, 0.28, 0.52), width * 0.68, true)
	draw_line(_dragon_origin, end_pos, Color(1.0, 0.88, 0.58, 0.95), width * 0.34, true)
	draw_line(_dragon_origin, end_pos, Color(1.0, 0.99, 0.90, 1.0), width * 0.12, true)
	var perp := Vector2(-direction.y, direction.x)
	for i in range(12):
		var along := fposmod(i * 0.127 + _dragon_clock * 1.8, 1.0) * length
		var offset := sin(i * 2.1 + _dragon_clock * 11.0) * width * 0.28
		var spark := _dragon_origin + direction * along + perp * offset
		draw_circle(spark, 2.0 + fposmod(i * 3.0, 2.0), Color(1.0, 0.94, 0.72, 0.8))


func _clip_ray_to_rect(origin: Vector2, direction: Vector2, rect: Rect2) -> Vector2:
	var t := INF
	if direction.x > 0.00001:
		t = minf(t, (rect.end.x - origin.x) / direction.x)
	elif direction.x < -0.00001:
		t = minf(t, (rect.position.x - origin.x) / direction.x)
	if direction.y > 0.00001:
		t = minf(t, (rect.end.y - origin.y) / direction.y)
	elif direction.y < -0.00001:
		t = minf(t, (rect.position.y - origin.y) / direction.y)
	if t == INF:
		return origin
	return origin + direction * maxf(t, 0.0)


func _draw_status_bars(font: Font) -> void:
	for u in units:
		if not u.alive:
			continue
		var origin: Vector2 = u.pos + _offset_for(u.id) + Vector2(-40.0, -93.0)
		draw_rect(Rect2(origin - Vector2.ONE, Vector2(82.0, 14.0)), Color("171c28"))
		draw_rect(Rect2(origin, Vector2(80.0, 12.0)), Color("283142"))
		var hp_fraction := clampf(float(u.hp) / float(u.max_hp), 0.0, 1.0)
		draw_rect(Rect2(origin, Vector2(80.0 * hp_fraction, 12.0)), Cfg.COLOR_GREEN)
		var hp_text := "%d/%d" % [int(floor(float(u.hp) + 0.0001)), int(round(float(u.max_hp)))]
		draw_string(font, origin + Vector2(0.0, 10.0), hp_text, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 10, Color("fff6df"))
		if float(u.max_shield) > 0.0:
			var shield_origin := origin + Vector2(0.0, 13.0)
			draw_rect(Rect2(shield_origin - Vector2.ONE, Vector2(82.0, 10.0)), Color("171c28"))
			draw_rect(Rect2(shield_origin, Vector2(80.0, 8.0)), Color("283142"))
			var shield_fraction := clampf(float(u.shield) / float(u.max_shield), 0.0, 1.0)
			if shield_fraction > 0.0:
				draw_rect(Rect2(shield_origin, Vector2(80.0 * shield_fraction, 8.0)), Cfg.COLOR_BLUE)
		var label_x := origin.x + 84.0
		if int(u.buff_turns) > 0:
			draw_string(font, Vector2(label_x, origin.y + 11.0), "强化 %d" % int(u.buff_turns), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Cfg.COLOR_GOLD)
		if float(u.max_shield) > 0.0:
			draw_string(font, Vector2(label_x, origin.y + 25.0), "护盾 %d" % int(floor(float(u.shield) + 0.0001)), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Cfg.COLOR_BLUE)


func _order_unit_color(unit_id: String) -> Color:
	if unit_id == "katherine":
		return Cfg.COLOR_GOLD
	if unit_id == "greta":
		return Color("b39be1")
	if unit_id == "judith":
		return Color("8fd8c0")
	return Color("cf8f8b")


func _order_slot_rect(index: int) -> Rect2:
	var pos := Vector2(Cfg.ORDER_ORIGIN.x, Cfg.ORDER_ORIGIN.y + index * (Cfg.ORDER_CELL_SIZE.y + Cfg.ORDER_GAP.y))
	return Rect2(pos, Cfg.ORDER_CELL_SIZE)


func _draw_order_token(font: Font, unit_id: String, slot_pos: Vector2, alpha: float) -> void:
	var unit := _get_unit(unit_id)
	if unit.is_empty() or alpha <= 0.01:
		return
	var token_rect := Rect2(slot_pos + Vector2(24.0, 1.0), Vector2(Cfg.ORDER_CELL_SIZE.x - 25.0, Cfg.ORDER_CELL_SIZE.y - 2.0))
	var col := _order_unit_color(unit_id)
	draw_rect(token_rect, Color(col.r * 0.24, col.g * 0.24, col.b * 0.24, 0.96 * alpha))
	draw_rect(token_rect, Color(col.r, col.g, col.b, 0.85 * alpha), false, 1.5)
	draw_string(font, slot_pos + Vector2(30.0, 17.0), str(unit.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.91, 0.84, alpha))


func _make_pause_vignette() -> ImageTexture:
	# A low-resolution radial vignette stretched over the viewport: fully clear
	# in the centre and saturated teal/gold toward every screen edge.  It is a
	# static texture; the frame adds a gentle breathing modulation while paused.
	var w := 240
	var h := 160
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	# Leather-brown / kraft-paper tones instead of the old teal-gold filter.
	var umber := Color("7a5131")
	var parchment := Color("d2ae7b")
	for y in range(h):
		for x in range(w):
			var nx := (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var ny := (float(y) + 0.5) / float(h) * 2.0 - 1.0
			var dist := sqrt(nx * nx + ny * ny)
			var alpha := smoothstep(0.48, 1.15, dist) * 0.72
			var mix := clampf(0.5 + nx * 0.48 + ny * 0.16, 0.0, 1.0)
			var col := umber.lerp(parchment, mix)
			col.a = alpha
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

func _draw_tactical_pause_filter() -> void:
	# Drawn after the battlefield and before all text HUD, so the tint colours
	# the world without reducing text contrast.  The middle stays untouched.
	if not tactical_pause:
		return
	var fade := clampf(pause_fx_amount, 0.0, 1.0)
	if fade <= 0.001:
		return
	if _pause_vignette == null:
		_pause_vignette = _make_pause_vignette()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var breath := (0.86 + 0.14 * (0.5 + 0.5 * sin(dust_clock * 2.2))) * fade
	draw_texture_rect(_pause_vignette, Rect2(0.0, 0.0, 960.0, 640.0), false, Color(1.0, 1.0, 1.0, breath))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Procedural tabletop props sit between the vignette and the text HUD.
	# On entry they settle from slightly outside the frame while fading in.
	PauseOrnaments.opacity_scale = fade
	var prop_scale := lerpf(1.045, 1.0, fade)
	var prop_center := Vector2(480.0, 320.0)
	draw_set_transform(prop_center * (1.0 - prop_scale), 0.0, Vector2(prop_scale, prop_scale))
	PauseOrnaments.draw_all(self, dust_clock)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	PauseOrnaments.opacity_scale = 1.0


func _draw_tactical_pause_frame(font: Font) -> void:
	if not tactical_pause:
		return
	var fade := clampf(pause_fx_amount, 0.0, 1.0)
	if fade <= 0.001:
		return
	var inset := lerpf(28.0, 6.0, fade)
	var x0 := inset
	var y0 := inset
	var x1 := 960.0 - inset
	var y1 := 640.0 - inset
	var per_edge := 20
	var points: Array[Vector2] = []
	for i in range(per_edge):
		var t := float(i) / float(per_edge)
		points.append(Vector2(lerpf(x0, x1, t), y0))
	for i in range(per_edge):
		var t := float(i) / float(per_edge)
		points.append(Vector2(x1, lerpf(y0, y1, t)))
	for i in range(per_edge):
		var t := float(i) / float(per_edge)
		points.append(Vector2(lerpf(x1, x0, t), y1))
	for i in range(per_edge):
		var t := float(i) / float(per_edge)
		points.append(Vector2(x0, lerpf(y1, y0, t)))
	points.append(points[0])
	var teal := Color("b0855d")
	var gold := Color("f1d6a2")
	var gradients := PackedColorArray()
	var glow := PackedColorArray()
	for i in range(points.size()):
		var t := float(i) / float(points.size())
		var mix := 0.5 + 0.5 * sin(TAU * (t * 2.0 + dust_clock * 0.32))
		var col := teal.lerp(gold, mix)
		col.a = 0.90 * fade
		gradients.append(col)
		glow.append(Color(col.r, col.g, col.b, 0.16 * fade))
	draw_polyline_colors(PackedVector2Array(points), glow, 20.0, true)
	draw_polyline_colors(PackedVector2Array(points), gradients, 5.0, true)
	# Small corner ornaments echo the arrow glow.
	var corners: Array[Vector2] = [Vector2(x0 + 30.0, y0 + 30.0), Vector2(x1 - 30.0, y0 + 30.0), Vector2(x1 - 30.0, y1 - 30.0), Vector2(x0 + 30.0, y1 - 30.0)]
	for corner in corners:
		var c: Color = teal.lerp(gold, 0.5 + 0.5 * sin(dust_clock * 1.8 + corner.x * 0.01))
		draw_arc(corner, 14.0, 0.0, TAU, 20, Color(c.r, c.g, c.b, 0.80 * fade), 2.0, true)
		draw_circle(corner, 2.5, Color(c.r, c.g, c.b, 0.85 * fade))

func _draw_order_table(font: Font) -> void:
	var panel_rect := Rect2(Cfg.ORDER_ORIGIN - Vector2(4.0, 4.0), Vector2(Cfg.ORDER_CELL_SIZE.x + 8.0, Cfg.ORDER_PREVIEW * Cfg.ORDER_CELL_SIZE.y + (Cfg.ORDER_PREVIEW - 1) * Cfg.ORDER_GAP.y + 8.0))
	draw_rect(panel_rect, Cfg.COLOR_PANEL)
	for i in range(int(Cfg.ORDER_PREVIEW)):
		var rect := _order_slot_rect(i)
		draw_rect(rect, Color(0.075, 0.105, 0.160, 0.96))
		draw_rect(rect, Color(0.21, 0.27, 0.37, 0.75), false, 1.0)
		draw_string(font, rect.position + Vector2(5.0, 17.0), "%02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Cfg.COLOR_MUTED)
	if _order_anim_active:
		var e := clampf(_order_anim_progress, 0.0, 1.0)
		for i in range(_order_anim_old.size()):
			var target_i := -1
			if i < _order_anim_targets.size():
				target_i = int(_order_anim_targets[i])
			if i == 0:
				_draw_order_token(font, _order_anim_old[i], _order_slot_rect(0).position + Vector2(0.0, -14.0 * e), 1.0 - e)
			elif target_i < 0:
				_draw_order_token(font, _order_anim_old[i], _order_slot_rect(i).position + Vector2(0.0, 8.0 * e), 1.0 - e)
			else:
				var from_pos := _order_slot_rect(i).position
				var to_pos := _order_slot_rect(target_i).position
				# Ease the opacity a little while sliding so crossing rows do not turn
				# into a wall of overlapping coloured chips mid-animation.
				var slide_alpha := 1.0 - 0.35 * sin(e * PI)
				_draw_order_token(font, _order_anim_old[i], from_pos.lerp(to_pos, e), slide_alpha)
		for j in range(_order_anim_survivors, _order_anim_new.size()):
			var entry_pos := _order_slot_rect(j).position + Vector2(0.0, (1.0 - e) * 12.0)
			_draw_order_token(font, _order_anim_new[j], entry_pos, e * e)
	else:
		for i in range(mini(order_queue.size(), int(Cfg.ORDER_PREVIEW))):
			_draw_order_token(font, order_queue[i], _order_slot_rect(i).position, 1.0)
	if actor != "" and mode == "battle":
		draw_rect(_order_slot_rect(0), Cfg.COLOR_GOLD, false, 2.0)


func _draw_top_banner(font: Font) -> void:
	if banner_text != "":
		draw_string(font, Vector2(32.0, 34.0), banner_text, HORIZONTAL_ALIGNMENT_LEFT, 660.0, 21, Cfg.COLOR_CREAM)
	if tactical_pause:
		draw_string(font, Vector2(720.0, 34.0), "战术暂停", HORIZONTAL_ALIGNMENT_RIGHT, 210.0, 18, Cfg.COLOR_GOLD)
	elif paused:
		draw_string(font, Vector2(720.0, 34.0), "已暂停", HORIZONTAL_ALIGNMENT_RIGHT, 210.0, 18, Cfg.COLOR_GOLD)
	elif pause_after_turn_requested:
		draw_string(font, Vector2(690.0, 34.0), "本回合结束后暂停", HORIZONTAL_ALIGNMENT_RIGHT, 240.0, 15, Cfg.COLOR_GOLD)
	else:
		draw_string(font, Vector2(690.0, 34.0), "行动顺序 · 接下来 %d 步" % int(Cfg.ORDER_PREVIEW), HORIZONTAL_ALIGNMENT_RIGHT, 240.0, 15, Cfg.COLOR_MUTED)


func _draw_bottom_hud(font: Font) -> void:
	draw_line(Vector2(24.0, 450.0), Vector2(936.0, 450.0), Color(1.0, 1.0, 1.0, 0.07), 1.0)
	if _relation_edit_active():
		draw_string(font, Vector2(32.0, 484.0), "关系编辑：从角色拖出箭头，或拖动已有箭头；青色=守护，橙金=攻击。", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Cfg.COLOR_CREAM)
		draw_string(font, Vector2(32.0, 516.0), "拖到空白处（虚线预览）松手 = 取消该角色当前的关系。", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Cfg.COLOR_MUTED)
		draw_string(font, Vector2(32.0, 548.0), "每名角色只能有一个关系；默认凯瑟琳、朱迪斯守护格蕾塔，可组成守护链。", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Cfg.COLOR_MUTED)
		if tactical_pause:
			draw_string(font, Vector2(32.0, 580.0), "当前为战术暂停 · 按空格或点击「继续战斗」恢复。", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Cfg.COLOR_GOLD)
		else:
			draw_string(font, Vector2(32.0, 580.0), "战前设置 · 调整完毕后点击「继续 · 开战」开始战斗。", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Cfg.COLOR_GOLD)
	elif mode == "deploy":
		draw_string(font, Vector2(32.0, 484.0), "拖动角色调整站位。只能放在左侧布阵区，角色之间至少保持一点距离。", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Cfg.COLOR_CREAM)
		draw_string(font, Vector2(32.0, 516.0), "点击「继续」进入战前关系设置，再按一次「继续 · 开战」才开始战斗。", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Cfg.COLOR_MUTED)
		draw_string(font, Vector2(32.0, 548.0), "战斗中按空格：会在本回合结束后进入战术暂停，可以重画守护 / 攻击关系。", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Cfg.COLOR_MUTED)
		draw_string(font, Vector2(32.0, 580.0), "凯瑟琳和朱迪斯默认守护格蕾塔；关系会用弧形箭头显示。", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Cfg.COLOR_MUTED)
	else:
		for i in range(battle_log.size()):
			var entry: Dictionary = battle_log[i]
			draw_string(font, Vector2(32.0, 472.0 + i * 25.0), str(entry.text), HORIZONTAL_ALIGNMENT_LEFT, 640.0, 16, entry.color)


# ---------------------------------------------------------------------------
# Programmatic UI (CanvasLayer + Buttons + result overlay)
# ---------------------------------------------------------------------------

func _style_flat(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	return style


func _make_button(parent: Node, text: String, btn_pos: Vector2, btn_size: Vector2, font_size: int = 18, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.position = btn_pos
	button.size = btn_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	var normal_bg: Color = Color("c8a35d") if primary else Color(0.09, 0.12, 0.20, 0.96)
	var hover_bg: Color = Color("e2c078") if primary else Color(0.15, 0.21, 0.32, 0.98)
	var pressed_bg: Color = Color("aa8642") if primary else Color(0.06, 0.09, 0.15, 0.98)
	var normal_font: Color = Color("1a2030") if primary else Cfg.COLOR_CREAM
	var hover_font: Color = Color("111724") if primary else Color("fff6df")
	var border: Color = Color("f2ddb0") if primary else Cfg.COLOR_GOLD
	button.add_theme_stylebox_override("normal", _style_flat(normal_bg, border))
	button.add_theme_stylebox_override("hover", _style_flat(hover_bg, border))
	button.add_theme_stylebox_override("pressed", _style_flat(pressed_bg, border))
	button.add_theme_stylebox_override("disabled", _style_flat(Color(0.12, 0.14, 0.18, 0.8), Color("4b5161")))
	button.add_theme_color_override("font_color", normal_font)
	button.add_theme_color_override("font_hover_color", hover_font)
	button.add_theme_color_override("font_pressed_color", normal_font)
	button.add_theme_color_override("font_disabled_color", Color("626b7c"))
	parent.add_child(button)
	return button


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	start_button = _make_button(ui_layer, "继  续", Vector2(740.0, 556.0), Vector2(184.0, 62.0), 26, true)
	start_button.pressed.connect(_on_primary_pressed)
	speed_button = _make_button(ui_layer, "速度 ×1", Vector2(694.0, 578.0), Vector2(108.0, 44.0), 16)
	speed_button.pressed.connect(_cycle_speed)
	pause_button = _make_button(ui_layer, "暂停", Vector2(808.0, 578.0), Vector2(76.0, 44.0), 16)
	pause_button.pressed.connect(_toggle_pause)
	restart_button = _make_button(ui_layer, "重开", Vector2(890.0, 578.0), Vector2(58.0, 44.0), 16)
	restart_button.pressed.connect(_restart)
	speed_button.hide()
	pause_button.hide()
	restart_button.hide()
	result_backdrop = ColorRect.new()
	result_backdrop.color = Color(0.03, 0.05, 0.08, 0.76)
	result_backdrop.position = Vector2.ZERO
	result_backdrop.size = Vector2(960.0, 640.0)
	result_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	result_backdrop.visible = false
	ui_layer.add_child(result_backdrop)
	result_panel = Panel.new()
	result_panel.position = Vector2(290.0, 185.0)
	result_panel.size = Vector2(380.0, 270.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("1d2839")
	panel_style.border_color = Cfg.COLOR_GOLD
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	result_panel.add_theme_stylebox_override("panel", panel_style)
	result_panel.visible = false
	ui_layer.add_child(result_panel)
	result_title = Label.new()
	result_title.position = Vector2(0.0, 24.0)
	result_title.size = Vector2(380.0, 62.0)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result_title.add_theme_font_size_override("font_size", 44)
	result_panel.add_child(result_title)
	result_info = Label.new()
	result_info.position = Vector2(24.0, 96.0)
	result_info.size = Vector2(332.0, 78.0)
	result_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_info.add_theme_font_size_override("font_size", 18)
	result_info.add_theme_color_override("font_color", Cfg.COLOR_CREAM)
	result_panel.add_child(result_info)
	retry_button = _make_button(result_panel, "再来一局", Vector2(110.0, 196.0), Vector2(160.0, 50.0), 20, true)
	retry_button.pressed.connect(_restart)


func _reveal_result() -> void:
	if mode != "ended" or result_panel.visible:
		return
	result_title.text = "胜利！" if won else "失败…"
	result_title.add_theme_color_override("font_color", Cfg.COLOR_GOLD if won else Color("ff9c8c"))
	if won:
		result_info.text = "四只史莱姆都被击败了！\n共行动 %d 次 · 龙射线 %d 次" % [action_count, greta_dragon_count]
	else:
		result_info.text = "凯瑟琳、格蕾塔和朱迪斯都倒下了……\n共行动 %d 次 · 龙射线 %d 次" % [action_count, greta_dragon_count]
	result_backdrop.show()
	result_panel.show()
	start_button.hide()
	speed_button.hide()
	pause_button.hide()
	restart_button.hide()
