extends SceneTree
## Headless regression test for the auto-battle demo.
## Run: godot --headless --path . --script res://smoke.gd

var failures := 0
const Cfg = preload("res://scripts/battle_config.gd")
const RelationArrows = preload("res://scripts/relation_arrows.gd")

func _initialize() -> void:
	run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS  ", label)
	else:
		failures += 1
		push_error("FAIL  " + label)


func _load_arena() -> Node:
	change_scene_to_file("res://arena.tscn")
	await scene_changed
	await process_frame
	return current_scene


func _copy_order(queue: Array[String]) -> Array[String]:
	var copy: Array[String] = []
	for entry in queue:
		copy.append(entry)
	return copy


func run() -> void:
	var b: Node = await _load_arena()
	var order_n := int(Cfg.ORDER_PREVIEW)
	_check(b.mode == "deploy", "starts in deployment mode")
	_check(b.units.size() == 7, "Katherine, Judith, Greta and four slimes exist")
	var k: Dictionary = b._get_unit("katherine")
	var g: Dictionary = b._get_unit("greta")
	var jud: Dictionary = b._get_unit("judith")
	var sa: Dictionary = b._get_unit("slime_a")
	var sb: Dictionary = b._get_unit("slime_b")
	var sc: Dictionary = b._get_unit("slime_c")
	var sd: Dictionary = b._get_unit("slime_d")
	var slime_ids := ["slime_a", "slime_b", "slime_c", "slime_d"]
	var slimes_ok := true
	for sid in slime_ids:
		var su: Dictionary = b._get_unit(sid)
		if su.is_empty() or su.team != "enemy" or not is_equal_approx(float(su.max_hp), 90.0): slimes_ok = false
	_check(slimes_ok, "four separate slime enemies exist, each now halved to 90 HP")
	_check(is_equal_approx(float(k.max_shield), 35.0), "Katherine shield cap is half of 70 HP")
	_check(is_equal_approx(float(k.shield), 0.0), "Katherine starts with no shield until she rolls the extra action")
	_check(is_equal_approx(float(k.agi), 32.0) and is_equal_approx(float(jud.agi), 26.0) and is_equal_approx(float(g.agi), 20.0) and is_equal_approx(float(sa.agi), 18.0) and is_equal_approx(float(sb.agi), 18.0) and is_equal_approx(float(sc.agi), 18.0) and is_equal_approx(float(sd.agi), 18.0), "agility values are K 32 / Judith 26 / Greta 20 / slimes 18")
	_check(is_equal_approx(float(jud.max_hp), 85.0) and is_equal_approx(float(jud.mass), 4.0), "Judith starts with 85 HP and mass 4")
	_check(is_equal_approx(float(Cfg.KATHERINE_BUFF_DAMAGE), 1.5), "Katherine's buff now multiplies her own attack damage by 1.5 (+50%)")
	_check(is_equal_approx(float(Cfg.GRETA_WEIGHTS.poke), 0.20) and is_equal_approx(float(Cfg.GRETA_WEIGHTS.cat), 0.50) and is_equal_approx(float(Cfg.GRETA_WEIGHTS.dragon), 0.30), "Greta weights are poke 20% / cat 50% / dragon 30%")
	_check(is_equal_approx(float(Cfg.KATHERINE_EXTRA_WEIGHTS.shield), 0.40) and is_equal_approx(float(Cfg.KATHERINE_EXTRA_WEIGHTS.buff), 0.40) and is_equal_approx(float(Cfg.KATHERINE_EXTRA_WEIGHTS.none), 0.20), "Katherine extra weights are shield 40% / buff 40% / none 20%")
	_check(is_equal_approx(float(Cfg.JUDITH_WEIGHTS.holy_sword), 0.30) and is_equal_approx(float(Cfg.JUDITH_WEIGHTS.light), 0.40) and is_equal_approx(float(Cfg.JUDITH_WEIGHTS.heal), 0.30), "Judith weights are holy sword 30% / light 40% / heal 30%")
	_check(is_equal_approx(float(Cfg.MOVE_CHANCE_IN_RANGE), 0.80), "in-range move roll is now 80%")
	_check(is_equal_approx(float(Cfg.MOVE_BASE), 225.0) and is_equal_approx(float(Cfg.MOVE_BUFFED), 240.0), "base movement is +50% (150 -> 225), buffed range follows as 160 -> 240")
	_check(is_equal_approx(float(Cfg.SKILLS.cat.radius), 110.0 * 2.0 / 3.0), "cat AoE radius is two thirds of the previous 110")
	_check(is_equal_approx(float(Cfg.SKILLS.bounce.damage), 4.0), "slime bounce damage is halved from 8 to 4")
	_check(Cfg.FIELD_RECT.position.y < 110.0 and Cfg.ARENA.size.y > 195.0 and Cfg.ARENA.end.y <= Cfg.FIELD_RECT.end.y, "battlefield and the movable arena were made taller upward")
	_check(order_n == 15 and b.order_queue.size() == 15, "single-column order preview holds the 15 rows that fit the left sidebar")
	var slot0: Rect2 = b._order_slot_rect(0)
	var slot1: Rect2 = b._order_slot_rect(1)
	_check(is_equal_approx(slot1.position.x, slot0.position.x) and slot1.position.y > slot0.position.y and slot1.position.x < Cfg.FIELD_RECT.position.x, "order rows form one vertical column on the left of the battlefield")
	var ri_vignette_img: Image = b._pause_vignette.get_image()
	_check(ri_vignette_img != null and ri_vignette_img.get_pixel(120, 80).a < 0.001 and ri_vignette_img.get_pixel(120, 0).a > 0.5, "tactical pause vignette is transparent in the centre and strong at the edges")
	_check(not b._should_show_relation_arrows(), "relationship arrows are hidden before the pre-battle setup")

	# --- Probability distributions (statistical, seeded) -------------------
	b.set_battle_seed(20260101)
	var k_counts := {"shield": 0, "buff": 0, "none": 0}
	var k_bad_skill := 0
	var g_counts := {"poke": 0, "cat": 0, "dragon": 0}
	var g_bad_extra := 0
	var slime_ok := true
	for i in range(20000):
		var kp: Dictionary = b._roll_plan(k)
		k_counts[kp.extra] += 1
		if kp.skill != "stab": k_bad_skill += 1
		var gp: Dictionary = b._roll_plan(g)
		g_counts[gp.skill] += 1
		if gp.extra != "none": g_bad_extra += 1
		for sid in slime_ids:
			var sp: Dictionary = b._roll_plan(b._get_unit(sid))
			if sp.skill != "bounce" or sp.extra != "none": slime_ok = false
	_check(absf(k_counts.shield / 20000.0 - 0.40) < 0.015 and absf(k_counts.buff / 20000.0 - 0.40) < 0.015 and absf(k_counts.none / 20000.0 - 0.20) < 0.012, "Katherine extra roll is 40/40/20 (got %s)" % str(k_counts))
	_check(k_bad_skill == 0, "Katherine always follows the extra action with sword stab")
	_check(absf(g_counts.poke / 20000.0 - 0.20) < 0.012 and absf(g_counts.cat / 20000.0 - 0.50) < 0.015 and absf(g_counts.dragon / 20000.0 - 0.30) < 0.012, "Greta skill roll is 20/50/30 (got %s)" % str(g_counts))
	_check(g_bad_extra == 0 and slime_ok, "Greta has no extra and all four slimes only roll bounce")
	b.set_battle_seed(20260102)
	var jud_counts := {"holy_sword": 0, "light": 0, "heal": 0}
	var jud_bad_extra := 0
	for i in range(20000):
		var jp: Dictionary = b._roll_plan(jud)
		jud_counts[jp.skill] += 1
		if jp.extra != "none": jud_bad_extra += 1
	_check(absf(jud_counts.holy_sword / 20000.0 - 0.30) < 0.012 and absf(jud_counts.light / 20000.0 - 0.40) < 0.015 and absf(jud_counts.heal / 20000.0 - 0.30) < 0.012, "Judith skill roll is 30/40/30 (got %s)" % str(jud_counts))
	_check(jud_bad_extra == 0, "Judith has no extra action and always rolls one of her three skills")

	# --- Reflection and pass-through movement -----------------------------
	var xmax: float = Cfg.ARENA.end.x
	var ymax: float = Cfg.ARENA.end.y
	var path1: Array[Vector2] = b._move_with_reflection(Vector2(xmax - 20.0, 300.0), Vector2.RIGHT, 100.0)
	_check(path1.size() == 3 and absf(path1[1].x - xmax) < 0.01 and absf(path1[path1.size() - 1].x - (xmax - 80.0)) < 0.01, "hits right wall and mirrors remaining distance")
	var corner: Array[Vector2] = b._move_with_reflection(Vector2(xmax - 10.0, ymax - 10.0), Vector2(1, 1).normalized(), 40.0)
	var corner_ok := false
	for p in corner:
		if p.distance_to(Vector2(xmax, ymax)) < 0.02: corner_ok = true
	_check(corner_ok and corner[corner.size() - 1].x < xmax and corner[corner.size() - 1].y < ymax, "reflects off a corner and stays inside the larger arena")
	var through: Array[Vector2] = b._move_with_reflection(Vector2(300.0, 300.0), Vector2.RIGHT, 160.0)
	_check(absf(through[through.size() - 1].x - 460.0) < 0.01, "straight movement ignores unit bodies and travels the full distance")
	_check(b._can_hit(k, sa, Cfg.SKILLS.stab) == false, "sword stab checks its range before movement")
	sa.pos = k.pos + Vector2(100.0, 0.0)
	_check(b._can_hit(k, sa, Cfg.SKILLS.stab) == true, "sword stab can hit inside its range")
	sa.pos = Cfg.SLIME_A_START

	# --- Dragon ray hit set and friendly fire ----------------------------
	k.pos = Vector2(420.0, 310.0)
	sa.pos = Vector2(700.0, 300.0)
	sb.pos = Vector2(760.0, 320.0)
	sc.pos = Vector2(820.0, 300.0)
	sd.pos = Vector2(840.0, 320.0)
	var victims: Array[Dictionary] = b._dragon_victims("greta", Vector2(300.0, 310.0), Vector2.RIGHT, 120.0)
	var victim_ids: Array[String] = []
	for v in victims: victim_ids.append(v.id)
	_check(victim_ids.has("slime_a") and victim_ids.has("slime_b") and victim_ids.has("slime_c") and victim_ids.has("slime_d") and victim_ids.has("katherine") and not victim_ids.has("greta"), "dragon ray pierces all four slimes and allies but not the caster")
	_check(b._ray_hits(Vector2(300, 310), Vector2.RIGHT, Vector2(500, 310), 60.0) == true, "a target on the ray is hit")
	_check(b._ray_hits(Vector2(300, 310), Vector2.RIGHT, Vector2(500, 380), 60.0) == false, "a target 70px off the ray is outside the 120px-wide beam")
	_check(b._ray_hits(Vector2(300, 310), Vector2.RIGHT, Vector2(250, 310), 60.0) == false, "a target behind the ray origin is not hit")

	# --- Shield, buff, damage floor --------------------------------------
	b._apply_extra(k, "shield")
	_check(is_equal_approx(float(k.shield), 35.0), "shield fills to 35")
	b._apply_extra(k, "shield")
	_check(is_equal_approx(float(k.shield), 35.0), "shield does not stack")
	b._apply_extra(k, "buff")
	_check(int(k.buff_turns) == 3 and is_equal_approx(float(b._max_move_for(k)), 240.0), "buff lasts 3 turns including cast and sets 225 -> 240 move")
	k.shield = 35.0; k.hp = 70.0; sa.hp = 90.0
	var dealt: int = b._apply_damage(k, 10.0, sa, "test", false)
	_check(dealt == 10 and is_equal_approx(float(k.shield), 25.0) and is_equal_approx(float(k.hp), 70.0), "shield absorbs damage before HP")
	dealt = b._apply_damage(k, 30.0, sa, "test", false)
	_check(dealt == 30 and is_equal_approx(float(k.shield), 0.0) and is_equal_approx(float(k.hp), 65.0), "overflow damage goes to HP")
	sa.hp = 90.0
	dealt = b._apply_damage(sa, 5.9, k, "test", false)
	_check(dealt == 5 and is_equal_approx(float(sa.hp), 85.0), "damage is floored only when applied")
	sa.hp = 90.0
	dealt = b._apply_attack_damage(k, sa, 10.0, "stab", false)
	_check(dealt == 15 and is_equal_approx(float(sa.hp), 75.0), "Katherine's buffed attack uses 1.5x then floors (10 -> 15)")
	k.buff_turns = 0
	sa.hp = 90.0
	dealt = b._apply_attack_damage(k, sa, 10.0, "stab", false)
	_check(dealt == 10 and is_equal_approx(float(sa.hp), 80.0), "Katherine's unbuffed attack stays at 10")
	# At the new 73.33px radius all four units can still be caught when clustered.
	var cat_center := Vector2(450.0, 300.0)
	k.pos = Vector2(430.0, 300.0)
	g.pos = Vector2(470.0, 310.0)
	sa.pos = Vector2(455.0, 305.0)
	sb.pos = Vector2(480.0, 295.0)
	sc.pos = Vector2(440.0, 290.0)
	sd.pos = Vector2(475.0, 320.0)
	var cat_ids: Array[String] = []
	for v in b._cat_victims(cat_center, float(Cfg.SKILLS.cat.radius)): cat_ids.append(v.id)
	_check(cat_ids.has("katherine") and cat_ids.has("greta") and cat_ids.has("slime_a") and cat_ids.has("slime_b") and cat_ids.has("slime_c") and cat_ids.has("slime_d"), "cat area damage includes all four slimes and Katherine and Greta when clustered at the smaller radius")

	# --- Post-move target reselection -------------------------------------
	k.pos = Vector2(300.0, 320.0)
	sa.pos = Vector2(450.0, 320.0)
	sb.pos = Vector2(530.0, 330.0)
	sc.pos = Vector2(830.0, 400.0)
	sd.pos = Vector2(840.0, 200.0)
	var old_target: Dictionary = b._pick_nearest_enemy(k)
	_check(old_target.id == "slime_a", "the target chosen before moving is the nearest enemy at the old position")
	k.pos = Vector2(525.0, 320.0) # simulate the end of a 225-distance move toward A
	var new_target: Dictionary = b._retarget_after_move(k, old_target)
	_check(new_target.id == "slime_b" and b._can_hit(k, new_target, Cfg.SKILLS.stab), "after moving, the nearest enemy is selected again and range is checked against the new nearest")

	# --- Greta AoE aim search: grid + enemy candidates, max net damage ----
	b = await _load_arena()
	k = b._get_unit("katherine"); g = b._get_unit("greta")
	sa = b._get_unit("slime_a"); sb = b._get_unit("slime_b"); sc = b._get_unit("slime_c"); sd = b._get_unit("slime_d")
	var grid_points: Array[Vector2] = b._make_aoe_grid()
	_check(grid_points.size() == int(Cfg.AOE_GRID_COLS) * int(Cfg.AOE_GRID_ROWS) and int(Cfg.AOE_GRID_COLS) * int(Cfg.AOE_GRID_ROWS) <= 100, "AoE aim search uses a 10 x 9 = 90 point grid (at most 100)")
	# Cat: both reachable slimes are close together; allies are far, so best net = 12.
	g.pos = Vector2(450.0, 300.0)
	sa.pos = Vector2(680.0, 300.0)
	sb.pos = Vector2(690.0, 320.0)
	sc.pos = Vector2(860.0, 200.0)
	sd.pos = Vector2(860.0, 400.0)
	k.pos = Vector2(300.0, 360.0)
	var cat_aim: Dictionary = b._best_aoe_aim(g, "cat")
	_check(not cat_aim.is_empty() and int(cat_aim.enemy_hits) == 2 and int(cat_aim.ally_hits) == 0 and int(cat_aim.score) == 12 and cat_aim.point.distance_to(g.pos) <= float(Cfg.SKILLS.cat.range) + 0.01, "cat picks a landing point in range that hits both clustered slimes for net 12 and no friendly fire")
	# Dragon: all four slimes line up along y~300-340; a horizontal ray hits all four and misses K.
	g.pos = Vector2(300.0, 320.0)
	sa.pos = Vector2(650.0, 300.0)
	sb.pos = Vector2(660.0, 320.0)
	sc.pos = Vector2(660.0, 340.0)
	sd.pos = Vector2(800.0, 320.0)
	k.pos = Vector2(500.0, 420.0)
	var dragon_aim: Dictionary = b._best_aoe_aim(g, "dragon")
	_check(not dragon_aim.is_empty() and int(dragon_aim.enemy_hits) == 4 and int(dragon_aim.ally_hits) == 0 and int(dragon_aim.score) == 96, "dragon ray scores every victim along the full beam and picks a direction hitting all four slimes without K")
	# If no cat candidate in range can hit any enemy, the AI must pass instead of wasting an aim.
	g.pos = Vector2(250.0, 300.0)
	sa.pos = Vector2(850.0, 180.0)
	sb.pos = Vector2(850.0, 240.0)
	sc.pos = Vector2(850.0, 300.0)
	sd.pos = Vector2(850.0, 360.0)
	k.pos = Vector2(250.0, 400.0)
	var no_aim: Dictionary = b._best_aoe_aim(g, "cat")
	_check(no_aim.is_empty(), "cat finds no eligible landing point when all enemies are out of range, so the turn passes")

	# --- Weighted collision movement: push or bounce -------------------------
	b = await _load_arena()
	k = b._get_unit("katherine"); g = b._get_unit("greta")
	sa = b._get_unit("slime_a"); sb = b._get_unit("slime_b"); sc = b._get_unit("slime_c"); sd = b._get_unit("slime_d")
	_check(is_equal_approx(float(k.mass), 5.0) and is_equal_approx(float(sa.mass), 3.0) and is_equal_approx(float(g.mass), 2.0), "masses are Katherine 5, slimes 3, Greta 2")
	k.pos = Vector2(300.0, 300.0)
	sa.pos = Vector2(400.0, 290.0)
	sb.pos = Vector2(880.0, 180.0); sc.pos = Vector2(880.0, 300.0); sd.pos = Vector2(880.0, 400.0)
	g.pos = Vector2(250.0, 400.0)
	var gc_push: Dictionary = b._simulate_collision_move(k, Vector2.RIGHT, 225.0)
	var gc_push_events: Array = gc_push.pushes
	_check(gc_push_events.size() == 1 and str(gc_push_events[0].unit_id) == "slime_a", "Katherine moving right collides with slime A exactly once")
	if gc_push_events.size() == 1:
		var gc_ev: Dictionary = gc_push_events[0]
		_check(is_equal_approx(gc_ev.delta.length(), 52.0) and is_equal_approx(gc_ev.new_pos.x, 400.0) and is_equal_approx(gc_ev.new_pos.y, 238.0), "the lighter slime above the path is pushed further upward by one 52px body width")
		_check(float(gc_ev.at_distance) > 40.0 and float(gc_ev.at_distance) < 55.0, "the push is scheduled at the collision distance along the path")
	var gc_path_end: Vector2 = gc_push.path[gc_push.path.size() - 1]
	_check(gc_path_end.distance_to(Vector2(525.0, 300.0)) < 0.1, "the heavier Katherine still finishes at her intended destination")

	sa.pos = Vector2(400.0, 300.0)
	var gc_center: Dictionary = b._simulate_collision_move(k, Vector2.RIGHT, 100.0)
	var gc_center_events: Array = gc_center.pushes
	_check(gc_center_events.size() == 1 and absf(float(gc_center_events[0].delta.x)) < 0.01 and absf(absf(float(gc_center_events[0].delta.y)) - 52.0) < 0.01, "a slime dead-centre on the path is pushed left or right by one body width")

	k.pos = Vector2(800.0, 200.0)
	g.pos = Vector2(400.0, 300.0)
	sa.pos = Vector2(300.0, 300.0)
	var gc_slime_push: Dictionary = b._simulate_collision_move(sa, Vector2.RIGHT, 150.0)
	var gc_slime_events: Array = gc_slime_push.pushes
	_check(gc_slime_events.size() == 1 and str(gc_slime_events[0].unit_id) == "greta" and is_equal_approx(float(gc_slime_events[0].new_pos.x), 400.0) and absf(absf(float(gc_slime_events[0].delta.y)) - 52.0) < 0.01, "a mass-3 slime pushes the lighter mass-2 Greta sideways by one body width")

	k.pos = Vector2(400.0, 300.0)
	g.pos = Vector2(800.0, 200.0)
	sa.pos = Vector2(300.0, 300.0)
	var gc_bounce: Dictionary = b._simulate_collision_move(sa, Vector2.RIGHT, 150.0)
	_check(gc_bounce.pushes.is_empty() and gc_bounce.path.size() >= 3 and absf(float(gc_bounce.path[gc_bounce.path.size() - 1].x) - 246.0) < 0.1, "a mass-3 slime cannot push mass-5 Katherine and bounces back like off a wall")

	k.pos = Vector2(300.0, 300.0)
	g.pos = Vector2(380.0, 300.0)
	sa.pos = Vector2(880.0, 180.0); sb.pos = Vector2(880.0, 240.0); sc.pos = Vector2(880.0, 300.0); sd.pos = Vector2(880.0, 360.0)
	var gc_teammate: Dictionary = b._simulate_collision_move(k, Vector2.RIGHT, 150.0)
	_check(gc_teammate.pushes.is_empty() and gc_teammate.path[gc_teammate.path.size() - 1].distance_to(Vector2(450.0, 300.0)) < 0.1, "same-team Katherine passes through Greta without collision")

	# --- Guard ring weights, 120px target, and optimal assignment ---------
	b = await _load_arena()
	k = b._get_unit("katherine"); g = b._get_unit("greta")
	sa = b._get_unit("slime_a"); sb = b._get_unit("slime_b"); sc = b._get_unit("slime_c"); sd = b._get_unit("slime_d")
	jud = b._get_unit("judith")
	g.pos = Vector2(450.0, 300.0); k.pos = Vector2(300.0, 300.0); sa.pos = Vector2(700.0, 300.0)
	sb.alive = false; sc.alive = false; sd.alive = false
	jud.alive = false
	b._recompute_guard_assignments()
	var gc_guard: Dictionary = b.guard_assignments.get("katherine", {})
	_check(not gc_guard.is_empty() and gc_guard.point.is_equal_approx(Vector2(570.0, 300.0)), "one enemy directly right assigns Katherine to the rightmost point on the 120px guard ring")
	sa.pos = Vector2(450.0, 160.0)
	b._recompute_guard_assignments()
	var gc_guard2: Dictionary = b.guard_assignments.get("katherine", {})
	_check(not gc_guard2.is_empty() and gc_guard2.point.is_equal_approx(Vector2(450.0, 180.0)), "after the enemy moves above Greta, recomputing shifts the guard point to the top of the ring")

	var gc_cost: Array = [[4.0, 1.0, 3.0], [2.0, 0.0, 5.0], [3.0, 2.0, 2.0]]
	var gc_match: Array[int] = b._hungarian_min_cost(gc_cost)
	_check(gc_match.size() == 3 and gc_match[0] == 1 and gc_match[1] == 0 and gc_match[2] == 2, "Hungarian algorithm returns the minimum-cost 3x3 matching")
	var gc_protectors: Array[Dictionary] = [{"id": "p1", "pos": Vector2(0, 50)}, {"id": "p2", "pos": Vector2(100, 0)}, {"id": "p3", "pos": Vector2(0, 0)}]
	var gc_points: Array[Vector2] = [Vector2(0, 0), Vector2(100, 0), Vector2(0, 50)]
	var gc_assign: Dictionary = b._assign_guard_points(gc_protectors, gc_points)
	_check(gc_assign["p1"] == Vector2(0, 50) and gc_assign["p2"] == Vector2(100, 0) and gc_assign["p3"] == Vector2(0, 0), "three protectors are assigned to the points with minimum total travel distance")
	var gc_prot3: Array[Dictionary] = [{"id": "p1", "pos": Vector2(0, 100)}, {"id": "p2", "pos": Vector2(100, 0)}, {"id": "p3", "pos": Vector2(0, 0)}]
	var gc_points2: Array[Vector2] = [Vector2(0, 0), Vector2(100, 0)]
	var gc_assign2: Dictionary = b._assign_guard_points(gc_prot3, gc_points2)
	_check(gc_assign2.size() == 2 and gc_assign2["p3"] == Vector2(0, 0) and gc_assign2["p2"] == Vector2(100, 0) and not gc_assign2.has("p1"), "with more protectors than points, only the closest protectors get the two slots")

	# --- Guardian movement uses the guard point plus ±30° randomness -------
	b.set_battle_seed(777)
	var gc_angles: Array[float] = []
	for i in range(60):
		var gc_dir: Vector2 = b._guard_direction({"pos": Vector2(400.0, 300.0)}, Vector2(500.0, 300.0))
		gc_angles.append(rad_to_deg(gc_dir.angle()))
	var gc_angles_ok := true
	var gc_min_angle := 999.0
	var gc_max_angle := -999.0
	for angle in gc_angles:
		if angle < -30.01 or angle > 30.01: gc_angles_ok = false
		gc_min_angle = minf(gc_min_angle, angle); gc_max_angle = maxf(gc_max_angle, angle)
	_check(gc_angles_ok and gc_max_angle - gc_min_angle > 5.0, "guard movement direction keeps a random ±30° spread around the guard point")

	b = await _load_arena()
	k = b._get_unit("katherine"); g = b._get_unit("greta"); sa = b._get_unit("slime_a"); sb = b._get_unit("slime_b"); sc = b._get_unit("slime_c"); sd = b._get_unit("slime_d")
	jud = b._get_unit("judith")
	g.pos = Vector2(450.0, 300.0); k.pos = Vector2(350.0, 300.0); sa.pos = Vector2(520.0, 300.0)
	sb.alive = false; sc.alive = false; sd.alive = false
	jud.alive = false
	b._set_unit_pos(g, g.pos); b._set_unit_pos(k, k.pos)
	b._recompute_guard_assignments()
	var gc_guard_before: Vector2 = b.guard_assignments.get("katherine", {}).point
	_check(gc_guard_before.is_equal_approx(Vector2(570.0, 300.0)), "the guardian integration setup assigns the rightmost guard point")
	var gc_start: Vector2 = k.pos
	b.mode = "battle"; b.actor = "katherine"; b.resolution = true
	await b._run_turn("katherine")
	var gc_delta_k: Vector2 = k.pos - gc_start
	_check(absf(gc_delta_k.length() - 220.0) < 1.0 and absf(rad_to_deg(gc_delta_k.angle())) <= 30.5, "Katherine moves 220 toward her guard point and only uses the ±30° directional deviation")

	# --- Judith: second guardian, light magic aim, and party healing --------
	b = await _load_arena()
	k = b._get_unit("katherine"); g = b._get_unit("greta"); jud = b._get_unit("judith")
	sa = b._get_unit("slime_a"); sb = b._get_unit("slime_b"); sc = b._get_unit("slime_c"); sd = b._get_unit("slime_d")
	g.pos = Vector2(450.0, 300.0); k.pos = Vector2(560.0, 300.0); jud.pos = Vector2(300.0, 300.0); sa.pos = Vector2(700.0, 300.0)
	sb.alive = false; sc.alive = false; sd.alive = false
	b._recompute_guard_assignments()
	var jg_k: Dictionary = b.guard_assignments.get("katherine", {})
	var jg_j: Dictionary = b.guard_assignments.get("judith", {})
	_check(b.guard_assignments.size() == 2 and not jg_k.is_empty() and not jg_j.is_empty(), "both Katherine and Judith receive a guard slot when both are alive")
	_check(jg_k.point.is_equal_approx(Vector2(570.0, 300.0)), "Katherine takes the highest-weight guard point closest to her")
	_check(jg_j.point.distance_to(g.pos) > 119.9 and jg_j.point.distance_to(g.pos) < 120.1 and not jg_j.point.is_equal_approx(jg_k.point), "Judith gets a distinct second guard point on the 120px ring")

	jud.pos = Vector2(450.0, 300.0); g.pos = Vector2(250.0, 400.0); k.pos = Vector2(250.0, 300.0)
	sb.alive = true; sc.alive = true; sd.alive = true
	sa.pos = Vector2(650.0, 300.0); sb.pos = Vector2(660.0, 320.0); sc.pos = Vector2(860.0, 200.0); sd.pos = Vector2(860.0, 400.0)
	var jlight: Dictionary = b._best_aoe_aim(jud, "light")
	_check(not jlight.is_empty() and int(jlight.enemy_hits) == 2 and int(jlight.ally_hits) == 0 and int(jlight.score) == 16 and jlight.point.distance_to(jud.pos) <= float(Cfg.SKILLS.light.range) + 0.01, "light magic aims within 300px and hits two clustered slimes for net 16 with no friendly fire")
	k.pos = jud.pos + Vector2(20.0, 0.0)
	var jlight_ids: Array[String] = []
	for jv in b._aoe_victims_for_point(jud, "light", jud.pos): jlight_ids.append(jv.id)
	_check(jlight_ids.is_empty(), "light magic never includes Judith or another ally inside its 80px radius")

	b = await _load_arena()
	jud = b._get_unit("judith"); k = b._get_unit("katherine"); g = b._get_unit("greta"); sa = b._get_unit("slime_a")
	jud.hp = 80.0; k.hp = 50.0; g.hp = 160.0; sa.hp = 50.0
	await b._cast_heal(jud, Cfg.SKILLS.heal)
	_check(is_equal_approx(float(k.hp), 70.0) and is_equal_approx(float(g.hp), 170.0) and is_equal_approx(float(jud.hp), 85.0) and is_equal_approx(float(sa.hp), 50.0), "Judith's heal restores 20 HP to every living ally, caps at max HP, and never heals enemies")

	# --- Relationship registry, guard chains and attack commands ------------
	b = await _load_arena()
	k = b._get_unit("katherine"); g = b._get_unit("greta"); jud = b._get_unit("judith")
	sa = b._get_unit("slime_a"); sb = b._get_unit("slime_b"); sc = b._get_unit("slime_c"); sd = b._get_unit("slime_d")
	var ri_k: Dictionary = b.relations.get_link("katherine")
	var ri_j: Dictionary = b.relations.get_link("judith")
	_check(str(ri_k.get("kind", "")) == "guard" and str(ri_k.get("target_id", "")) == "greta" and str(ri_j.get("kind", "")) == "guard" and str(ri_j.get("target_id", "")) == "greta", "a fresh run defaults Katherine and Judith to guarding Greta")
	_check(not b.relations.has_link("greta") and not b.relations.has_link("slime_a"), "units without a command have no relationship")
	b.relations.clear_all()
	_check(b.relations.set_link(jud, g) and b.relations.set_link(g, k), "guard commands allow a chain: Judith guards Greta and Greta guards Katherine")
	_check(b.relations.guard_groups().size() == 2, "guard groups are derived per guarded target (two groups for the chain)")
	b.relations.set_link(k, g)
	_check(str(b.relations.get_link("katherine").kind) == "guard", "pointing at an ally records a guard command")
	b.relations.set_link(k, sb)
	_check(str(b.relations.get_link("katherine").kind) == "attack" and str(b.relations.get_link("katherine").target_id) == "slime_b" and b.relations.links().size() == 3, "pointing at an enemy creates an attack command and replaces the source's outgoing link")
	b._recompute_guard_assignments()
	_check(b.guard_assignments.has("judith") and b.guard_assignments.has("greta") and not b.guard_assignments.has("katherine"), "guard assignments follow the live chain and attack-linked Katherine gets no guard point")
	k.pos = Vector2(300.0, 300.0); sa.pos = Vector2(380.0, 300.0); sb.pos = Vector2(800.0, 300.0)
	sc.pos = Vector2(850.0, 260.0); sd.pos = Vector2(850.0, 340.0); g.pos = Vector2(250.0, 420.0); jud.pos = Vector2(200.0, 200.0)
	_check(b._pick_nearest_enemy(k).id == "slime_a", "slime A is still the nearest enemy to Katherine")
	_check(b._target_for_turn(k).id == "slime_b", "Katherine's attack command targets slime B even though slime A is nearer")
	_check(b._single_target_after_move(k, sa).id == "slime_b", "single-target selection after movement keeps the commanded slime B")
	b.relations.clear("katherine")
	_check(b._target_for_turn(k).id == "slime_a", "clearing an attack command falls back to the nearest enemy")
	b.relations.clear_all()
	g.pos = Vector2(300.0, 320.0); sa.pos = Vector2(650.0, 300.0); sb.pos = Vector2(660.0, 320.0); sc.pos = Vector2(660.0, 340.0); sd.pos = Vector2(800.0, 320.0); k.pos = Vector2(500.0, 420.0); jud.pos = Vector2(200.0, 200.0)
	b.relations.set_link(g, sd)
	var ri_required: String = b._required_aoe_target_id(g)
	var ri_dragon_aim: Dictionary = b._best_aoe_aim(g, "dragon", ri_required)
	var ri_dragon_ids: Array[String] = []
	if not ri_dragon_aim.is_empty():
		for ri_v in b._aoe_victims_for_point(g, "dragon", ri_dragon_aim.point): ri_dragon_ids.append(ri_v.id)
	_check(ri_required == "slime_d" and not ri_dragon_aim.is_empty() and ri_dragon_ids.has("slime_d"), "an AoE with an attack command only accepts landing points that hit its commanded enemy")
	_check(b._best_aoe_aim(g, "cat", "slime_d").is_empty(), "the commanded enemy cannot be reached by an AoE when out of range, so that aim passes")

	# --- Arrow geometry and pre-battle relationship editing ----------------
	var ri_curve: Array[Vector2] = RelationArrows.sample_curve(Vector2(0.0, 0.0), Vector2(200.0, 0.0), 36.0)
	_check(ri_curve.size() > 2 and ri_curve[ri_curve.size() / 2].y < -1.0, "relationship arrows are sampled as curved arcs, not straight lines")
	b = await _load_arena()
	k = b._get_unit("katherine"); g = b._get_unit("greta"); jud = b._get_unit("judith"); sb = b._get_unit("slime_b")
	b.start_button.pressed.emit()
	_check(b.planning_phase == "initial" and b._relation_edit_active() and b._should_show_relation_arrows(), "the pre-battle relationship editor is active after the first continue and shows arrows")
	var ri_press := InputEventMouseButton.new()
	ri_press.button_index = MOUSE_BUTTON_LEFT; ri_press.pressed = true; ri_press.position = k.pos
	b._unhandled_input(ri_press)
	_check(b._relation_drag_source == "katherine", "mouse press on Katherine starts a relationship drag in setup")
	var ri_motion := InputEventMouseMotion.new()
	ri_motion.position = sb.pos
	b._unhandled_input(ri_motion)
	_check(b._relation_hover_target == "slime_b", "dragging over an enemy previews an attack relationship")
	var ri_release := InputEventMouseButton.new()
	ri_release.button_index = MOUSE_BUTTON_LEFT; ri_release.pressed = false; ri_release.position = sb.pos
	b._unhandled_input(ri_release)
	_check(b._relation_drag_source == "" and str(b.relations.get_link("katherine").kind) == "attack" and str(b.relations.get_link("katherine").target_id) == "slime_b", "dropping on an enemy sets an attack relationship")
	_check(not b.guard_assignments.has("katherine") and b.guard_assignments.has("judith"), "switching Katherine to attack leaves Judith as Greta's only guard")
	var ri_press2 := InputEventMouseButton.new()
	ri_press2.button_index = MOUSE_BUTTON_LEFT; ri_press2.pressed = true; ri_press2.position = g.pos
	b._unhandled_input(ri_press2)
	var ri_motion2 := InputEventMouseMotion.new()
	ri_motion2.position = jud.pos
	b._unhandled_input(ri_motion2)
	var ri_release2 := InputEventMouseButton.new()
	ri_release2.button_index = MOUSE_BUTTON_LEFT; ri_release2.pressed = false; ri_release2.position = jud.pos
	b._unhandled_input(ri_release2)
	_check(str(b.relations.get_link("greta").kind) == "guard" and str(b.relations.get_link("greta").target_id) == "judith", "dropping Greta's arrow on Judith sets a guard relationship")
	var ri_blank := Vector2(600.0, 500.0)
	var ri_press3 := InputEventMouseButton.new()
	ri_press3.button_index = MOUSE_BUTTON_LEFT; ri_press3.pressed = true; ri_press3.position = g.pos
	b._unhandled_input(ri_press3)
	var ri_motion3 := InputEventMouseMotion.new()
	ri_motion3.position = ri_blank
	b._unhandled_input(ri_motion3)
	_check(b._relation_drag_source == "greta" and b._relation_hover_target == "", "over blank space the drag stays active with no target (dashed cancel preview)")
	var ri_release3 := InputEventMouseButton.new()
	ri_release3.button_index = MOUSE_BUTTON_LEFT; ri_release3.pressed = false; ri_release3.position = ri_blank
	b._unhandled_input(ri_release3)
	_check(not b.relations.has_link("greta"), "releasing on blank space cancels Greta's relationship")
	var ri_kb_link: Dictionary = {}
	for ri_link in b._live_relation_links():
		if str(ri_link.source_id) == "katherine": ri_kb_link = ri_link
	var ri_kb_curve: Array[Vector2] = b._relation_curve_for(ri_kb_link)
	var ri_grab := Vector2.ZERO
	var ri_found_grab := false
	for ri_pt in ri_kb_curve:
		if b._pick_any_unit_at(ri_pt, 30.0) == "" and b._relation_arrow_source_at(ri_pt) == "katherine":
			ri_grab = ri_pt; ri_found_grab = true; break
	_check(ri_found_grab, "Katherine's attack arrow has a curved shaft that can be grabbed away from unit centres")
	if ri_found_grab:
		var ri_press4 := InputEventMouseButton.new()
		ri_press4.button_index = MOUSE_BUTTON_LEFT; ri_press4.pressed = true; ri_press4.position = ri_grab
		b._unhandled_input(ri_press4)
		_check(b._relation_drag_source == "katherine", "pressing the arrow shaft grabs that relationship")
		var ri_motion4 := InputEventMouseMotion.new()
		ri_motion4.position = ri_blank
		b._unhandled_input(ri_motion4)
		var ri_release4 := InputEventMouseButton.new()
		ri_release4.button_index = MOUSE_BUTTON_LEFT; ri_release4.pressed = false; ri_release4.position = ri_blank
		b._unhandled_input(ri_release4)
		_check(not b.relations.has_link("katherine"), "dragging an arrow shaft to blank space cancels Katherine's relationship")
	# A plain click without dragging must not erase Judith's guard command.
	var ri_press5 := InputEventMouseButton.new()
	ri_press5.button_index = MOUSE_BUTTON_LEFT; ri_press5.pressed = true; ri_press5.position = jud.pos
	b._unhandled_input(ri_press5)
	var ri_release5 := InputEventMouseButton.new()
	ri_release5.button_index = MOUSE_BUTTON_LEFT; ri_release5.pressed = false; ri_release5.position = jud.pos
	b._unhandled_input(ri_release5)
	_check(str(b.relations.get_link("judith").kind) == "guard" and str(b.relations.get_link("judith").target_id) == "greta", "a click without dragging does not cancel Judith's guard command")

	# --- Precomputed action order -----------------------------------------
	b = await _load_arena()
	var first_order: Array[String] = _copy_order(b.order_queue)
	_check(first_order.size() == order_n and first_order[0] == "katherine", "battle starts with a 15-step precomputed order whose first actor is Katherine")
	b._advance_gauges_for_turn(first_order[0])
	var after_advance: Array[String] = b._simulate_order(order_n)
	var tail_ok := true
	for i in range(1, order_n):
		if after_advance[i - 1] != first_order[i]:
			tail_ok = false
	_check(tail_ok, "taking the first actor advances the hidden gauges consistently with the remaining preview")
	_check(is_equal_approx(float(b._get_unit("katherine").gauge), 0.0) and is_equal_approx(float(b._get_unit("judith").gauge), 81.25) and is_equal_approx(float(b._get_unit("greta").gauge), 62.5) and is_equal_approx(float(b._get_unit("slime_a").gauge), 56.25) and is_equal_approx(float(b._get_unit("slime_b").gauge), 56.25) and is_equal_approx(float(b._get_unit("slime_c").gauge), 56.25) and is_equal_approx(float(b._get_unit("slime_d").gauge), 56.25), "hidden gauges use the agility math with Judith (32/26/20/18/18/18/18)")
	b._update_order_after_turn()
	_check(b._order_anim_active, "finishing a turn starts the order-shift animation")
	var map_ok: bool = b._order_anim_old.size() == order_n and b._order_anim_new.size() == order_n
	if map_ok:
		for i in range(1, order_n):
			if int(b._order_anim_targets[i]) != i - 1:
				map_ok = false
	_check(map_ok and b._order_anim_survivors == order_n - 1, "the remaining 14 entries slide one row upward in the single-column order table")
	await b._wait(float(Cfg.ORDER_ANIM_TIME) + 0.08)
	_check(not b._order_anim_active, "order-shift animation finishes")
	var shifted_ok: bool = b.order_queue.size() == order_n
	for i in range(1, order_n):
		if i - 1 >= b.order_queue.size() or b.order_queue[i - 1] != first_order[i]:
			shifted_ok = false
	_check(shifted_ok, "after the shift the old remaining 14 are still at the front and a new action fills row 15")

	# Killing a unit clears its already-displayed entries and refills the gaps.
	b = await _load_arena()
	var kill_order: Array[String] = _copy_order(b.order_queue)
	b._advance_gauges_for_turn(kill_order[0])
	var slime_count := 0
	for i in range(1, kill_order.size()):
		if kill_order[i] == "slime_a": slime_count += 1
	var doomed: Dictionary = b._get_unit("slime_a")
	doomed.alive = false
	doomed.hp = 0.0
	b._update_order_after_turn()
	_check(not b.order_queue.has("slime_a") and b.order_queue.has("slime_b") and b.order_queue.size() == order_n, "a dead slime's future entries are cleared, the other slime stays, and the table is refilled")
	_check(slime_count > 0, "the death test actually removes at least one already-visible entry")
	var clear_ok := true
	for i in range(1, b._order_anim_old.size()):
		if b._order_anim_old[i] == "slime_a" and int(b._order_anim_targets[i]) != -1:
			clear_ok = false
	_check(clear_ok, "dead entries are marked to fade out instead of sliding")
	await b._wait(float(Cfg.ORDER_ANIM_TIME) + 0.08)
	_check(not b.order_queue.has("slime_a") and b.order_queue.size() == order_n, "compacted order stays valid after the animation")

	# --- Deploy dragging clamps to the zone and respects spacing ----------
	b = await _load_arena()
	k = b._get_unit("katherine"); g = b._get_unit("greta")
	b._drag_unit_to("katherine", Vector2(9999, 9999))
	_check(k.pos.is_equal_approx(Cfg.DEPLOY_RECT.end), "dragging clamps to the deployment rectangle")
	var g_before: Vector2 = g.pos
	b._drag_unit_to("greta", k.pos)
	_check(g.pos.is_equal_approx(g_before), "dragging cannot stack other party members")
	b._drag_unit_to("katherine", Cfg.KATHERINE_START)
	_check(k.pos.is_equal_approx(Cfg.KATHERINE_START), "characters can be dragged back to valid positions")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = k.pos
	b._unhandled_input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(350, 290)
	b._unhandled_input(motion)
	_check(k.pos.is_equal_approx(Vector2(350, 290)) and b.dragging_id == "katherine", "mouse press/motion drags a party member")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = motion.position
	b._unhandled_input(release)
	_check(b.dragging_id == "", "mouse release ends the drag")

	# --- Full auto battle with a fixed seed ------------------------------
	b = await _load_arena()
	b.set_battle_seed(20260101)
	_check(b.mode == "deploy" and b.planning_phase == "", "a new run starts in deployment")
	b.start_button.pressed.emit()
	_check(b.mode == "deploy" and b.planning_phase == "initial" and b._relation_edit_active(), "first continue enters the pre-battle relationship setup")
	_check(b.start_button.text == "继续 · 开战", "the pre-battle setup button offers the final continue")
	b.start_button.pressed.emit()
	_check(b.mode == "battle", "second continue starts the battle")
	_check(not b._should_show_relation_arrows(), "relationship arrows are hidden during normal battle")
	_check(b.greta_visual != null and b.katherine_visual != null and b.judith_visual != null, "visual controllers exist")
	b.speed_button.pressed.emit()
	_check(is_equal_approx(b.normal_speed, 2.0) and is_equal_approx(Engine.time_scale, 2.0), "speed button cycles to x2")
	b.speed_button.pressed.emit()
	b.speed_button.pressed.emit()
	_check(is_equal_approx(b.normal_speed, 1.0) and is_equal_approx(Engine.time_scale, 1.0), "speed button cycles x4 and back to x1")
	b.pause_button.pressed.emit()
	_check(b.paused and Engine.time_scale == 0.0 and b.pause_button.text == "继续", "pause button freezes battle time")
	b.pause_button.pressed.emit()
	_check(not b.paused and is_equal_approx(Engine.time_scale, 1.0) and b.pause_button.text == "暂停", "resume restores the battle speed")
	Engine.time_scale = 6.0
	var ri_space := InputEventKey.new()
	ri_space.keycode = KEY_SPACE
	ri_space.pressed = true
	var ri_before_request: int = int(b.action_count)
	b._unhandled_input(ri_space)
	_check(b.pause_after_turn_requested and not b.tactical_pause and b.mode == "battle", "space schedules a tactical pause after the current turn, not immediately")
	var ri_pause_start := Time.get_ticks_msec()
	while not b.tactical_pause and b.mode == "battle" and Time.get_ticks_msec() - ri_pause_start < 8000:
		await process_frame
	_check(b.tactical_pause and b.mode == "battle" and not b._order_anim_active and b.actor == "" and b.action_count == ri_before_request, "the battle pauses at the end of the current turn after its order animation")
	_check(b._should_show_relation_arrows(), "relationship arrows reappear in tactical pause")
	_check(b.start_button.visible and b.start_button.text == "继续战斗" and not b.speed_button.visible and not b.pause_button.visible, "tactical pause shows the continue button and hides speed controls")
	_check(b.pause_fx_amount < 0.999, "the pause filter begins with a short entrance transition")
	var ri_paused_at: int = int(b.action_count)
	await b._wait(0.12)
	_check(b.pause_fx_amount > 0.0 and b.pause_fx_amount < 0.999, "the pause filter is visibly mid-transition while fading in")
	var ri_in_start := Time.get_ticks_msec()
	while b.pause_fx_amount < 0.999 and Time.get_ticks_msec() - ri_in_start < 3000:
		await process_frame
	_check(b.pause_fx_amount >= 0.999 and b.tactical_pause, "the pause filter entrance completes at full strength")
	_check(b.action_count == ri_paused_at, "no further actions run while tactically paused")
	b._unhandled_input(ri_space)
	_check(b.tactical_pause and b._pause_exiting, "pressing space starts the filter exit before resuming")
	var ri_exit_amount: float = float(b.pause_fx_amount)
	await b._wait(0.08)
	_check(b.pause_fx_amount < ri_exit_amount and b.pause_fx_amount > 0.0, "the pause filter fades out over multiple frames")
	var ri_exit_start := Time.get_ticks_msec()
	while b.tactical_pause and b.mode == "battle" and Time.get_ticks_msec() - ri_exit_start < 3000:
		await process_frame
	_check(not b.tactical_pause and b.mode == "battle" and not b.start_button.visible and b.speed_button.visible, "pressing space again resumes the battle after the exit transition")
	_check(is_equal_approx(float(b.pause_fx_amount), 0.0) and not b._pause_exiting, "the pause filter exit transition has finished")
	_check(not b._should_show_relation_arrows(), "relationship arrows are hidden again after resuming normal battle")
	Engine.time_scale = 6.0
	var wall_start := Time.get_ticks_msec()
	while b.mode == "battle" and Time.get_ticks_msec() - wall_start < 100000:
		await process_frame
	Engine.time_scale = 1.0
	var elapsed := (Time.get_ticks_msec() - wall_start) / 1000.0
	_check(b.mode == "ended", "full seeded auto battle ends within 100s wall time (took %.1fs, actions=%d)" % [elapsed, b.action_count])
	print("BATTLE seed=20260101 won=%s actions=%d dragon=%d k_hp=%.1f j_hp=%.1f g_hp=%.1f slime_hp=[%.1f, %.1f, %.1f, %.1f]" % [str(b.won), b.action_count, b.greta_dragon_count, float(b._get_unit("katherine").hp), float(b._get_unit("judith").hp), float(b._get_unit("greta").hp), float(b._get_unit("slime_a").hp), float(b._get_unit("slime_b").hp), float(b._get_unit("slime_c").hp), float(b._get_unit("slime_d").hp)])
	_check(b.action_count >= 20, "battle is long enough to show several turns (actions=%d)" % b.action_count)
	var overlay_start := Time.get_ticks_msec()
	while not b.result_panel.visible and Time.get_ticks_msec() - overlay_start < 8000:
		await process_frame
	_check(b.result_panel.visible and b.result_backdrop.visible and not b._order_anim_active, "result overlay appears only after the final effects and death-cleanup animation finish")
	if b.won:
		var all_enemies_gone := true
		for sid in slime_ids:
			if b.order_queue.has(sid) or b._get_unit(sid).alive: all_enemies_gone = false
		_check(all_enemies_gone, "win clears all four dead slimes' entries from the order table")
	else:
		_check(not b._get_unit("katherine").alive and not b._get_unit("greta").alive and not b._get_unit("judith").alive, "defeat means all three party members are down")
	_check(b.result_title.text == ("胜利！" if b.won else "失败…"), "result title matches the outcome")
	var old_scene_id: int = b.get_instance_id()
	b.retry_button.pressed.emit()
	await scene_changed
	b = current_scene
	await process_frame
	_check(b.get_instance_id() != old_scene_id and b.mode == "deploy", "retry reloads into a fresh deployment phase")
	var retry_hp_ok: bool = b.units.size() == 7 and is_equal_approx(float(b._get_unit("greta").hp), 170.0)
	for sid in slime_ids:
		if not is_equal_approx(float(b._get_unit(sid).hp), 90.0): retry_hp_ok = false
	_check(retry_hp_ok, "retry restores all four slimes to 90 HP and the party to full HP")

	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("TESTS FAILED: %d" % failures)
	quit(1 if failures > 0 else 0)