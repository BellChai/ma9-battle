extends SceneTree
## Headless regression test for the auto-battle demo.
## Run: godot --headless --path . --script res://smoke.gd

var failures := 0
const Cfg = preload("res://scripts/battle_config.gd")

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
	_check(b.units.size() == 6, "Katherine, Greta and four slimes exist")
	var k: Dictionary = b._get_unit("katherine")
	var g: Dictionary = b._get_unit("greta")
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
	_check(is_equal_approx(float(k.agi), 32.0) and is_equal_approx(float(g.agi), 20.0) and is_equal_approx(float(sa.agi), 18.0) and is_equal_approx(float(sb.agi), 18.0) and is_equal_approx(float(sc.agi), 18.0) and is_equal_approx(float(sd.agi), 18.0), "original ma9 agility values are kept (32/20/18/18/18/18)")
	_check(is_equal_approx(float(Cfg.KATHERINE_BUFF_DAMAGE), 1.5), "Katherine's buff now multiplies her own attack damage by 1.5 (+50%)")
	_check(is_equal_approx(float(Cfg.GRETA_WEIGHTS.poke), 0.20) and is_equal_approx(float(Cfg.GRETA_WEIGHTS.cat), 0.50) and is_equal_approx(float(Cfg.GRETA_WEIGHTS.dragon), 0.30), "Greta weights are poke 20% / cat 50% / dragon 30%")
	_check(is_equal_approx(float(Cfg.KATHERINE_EXTRA_WEIGHTS.shield), 0.40) and is_equal_approx(float(Cfg.KATHERINE_EXTRA_WEIGHTS.buff), 0.40) and is_equal_approx(float(Cfg.KATHERINE_EXTRA_WEIGHTS.none), 0.20), "Katherine extra weights are shield 40% / buff 40% / none 20%")
	_check(is_equal_approx(float(Cfg.MOVE_CHANCE_IN_RANGE), 0.80), "in-range move roll is now 80%")
	_check(is_equal_approx(float(Cfg.MOVE_BASE), 225.0) and is_equal_approx(float(Cfg.MOVE_BUFFED), 240.0), "base movement is +50% (150 -> 225), buffed range follows as 160 -> 240")
	_check(is_equal_approx(float(Cfg.SKILLS.cat.radius), 110.0 * 2.0 / 3.0), "cat AoE radius is two thirds of the previous 110")
	_check(is_equal_approx(float(Cfg.SKILLS.bounce.damage), 4.0), "slime bounce damage is halved from 8 to 4")
	_check(Cfg.FIELD_RECT.position.y < 110.0 and Cfg.ARENA.size.y > 195.0 and Cfg.ARENA.end.y <= Cfg.FIELD_RECT.end.y, "battlefield and the movable arena were made taller upward")
	_check(order_n == 15 and b.order_queue.size() == 15, "single-column order preview holds the 15 rows that fit the left sidebar")
	var slot0: Rect2 = b._order_slot_rect(0)
	var slot1: Rect2 = b._order_slot_rect(1)
	_check(is_equal_approx(slot1.position.x, slot0.position.x) and slot1.position.y > slot0.position.y and slot1.position.x < Cfg.FIELD_RECT.position.x, "order rows form one vertical column on the left of the battlefield")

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
	_check(cat_ids.has("katherine") and cat_ids.has("greta") and cat_ids.has("slime_a") and cat_ids.has("slime_b") and cat_ids.has("slime_c") and cat_ids.has("slime_d"), "cat area damage includes all four slimes and both party members when clustered at the smaller radius")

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
	_check(is_equal_approx(float(b._get_unit("katherine").gauge), 0.0) and is_equal_approx(float(b._get_unit("greta").gauge), 62.5) and is_equal_approx(float(b._get_unit("slime_a").gauge), 56.25) and is_equal_approx(float(b._get_unit("slime_b").gauge), 56.25) and is_equal_approx(float(b._get_unit("slime_c").gauge), 56.25) and is_equal_approx(float(b._get_unit("slime_d").gauge), 56.25), "hidden gauges still use the original agility math (32/20/18/18/18/18)")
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
	_check(g.pos.is_equal_approx(g_before), "dragging cannot stack the two party members")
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
	b.start_button.pressed.emit()
	_check(b.mode == "battle", "start button switches to battle mode")
	_check(b.greta_visual != null and b.katherine_visual != null, "visual controllers exist")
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
	var wall_start := Time.get_ticks_msec()
	while b.mode == "battle" and Time.get_ticks_msec() - wall_start < 100000:
		await process_frame
	Engine.time_scale = 1.0
	var elapsed := (Time.get_ticks_msec() - wall_start) / 1000.0
	_check(b.mode == "ended", "full seeded auto battle ends within 100s wall time (took %.1fs, actions=%d)" % [elapsed, b.action_count])
	print("BATTLE seed=20260101 won=%s actions=%d dragon=%d k_hp=%.1f g_hp=%.1f slime_hp=[%.1f, %.1f, %.1f, %.1f]" % [str(b.won), b.action_count, b.greta_dragon_count, float(b._get_unit("katherine").hp), float(b._get_unit("greta").hp), float(b._get_unit("slime_a").hp), float(b._get_unit("slime_b").hp), float(b._get_unit("slime_c").hp), float(b._get_unit("slime_d").hp)])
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
		_check(not b._get_unit("katherine").alive and not b._get_unit("greta").alive, "defeat means both party members are down")
	_check(b.result_title.text == ("胜利！" if b.won else "失败…"), "result title matches the outcome")
	var old_scene_id: int = b.get_instance_id()
	b.retry_button.pressed.emit()
	await scene_changed
	b = current_scene
	await process_frame
	_check(b.get_instance_id() != old_scene_id and b.mode == "deploy", "retry reloads into a fresh deployment phase")
	var retry_hp_ok: bool = b.units.size() == 6 and is_equal_approx(float(b._get_unit("greta").hp), 170.0)
	for sid in slime_ids:
		if not is_equal_approx(float(b._get_unit(sid).hp), 90.0): retry_hp_ok = false
	_check(retry_hp_ok, "retry restores all four slimes to 90 HP and the party to full HP")

	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("TESTS FAILED: %d" % failures)
	quit(1 if failures > 0 else 0)