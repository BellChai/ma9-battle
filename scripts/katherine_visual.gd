extends Node
## Source grid: front/right/back idle, front/right/back walk, front/right/back sword.
## Left facings mirror right. All frames share one foot anchor and integer scale.
const SHEET = preload("res://assets/characters/katherine.png")
var sheet: Texture2D = SHEET
const CELL := 32
const PIXEL_SCALE := 3.0
const FOOT_ANCHOR := Vector2(16, 18)
var body: Node2D
var canvas: Node2D
var position_property: StringName = &""
var previous_position := Vector2.ZERO
var direction := Vector2.DOWN
var moving := false
var stationary_time := 0.0
var clock := 0.0
var attack_left := 0.0
var attack_duration := 0.32
var facing_lock := Vector2.ZERO
var down_state := false
var fall_clock := 0.0
const FALL_DURATION := 0.6

func lock_facing(toward: Vector2) -> void:
	facing_lock = toward
	if toward != Vector2.ZERO: direction = toward

func set_down(value: bool, snap_to_end: bool = false) -> void:
	if value != down_state:
		down_state = value
		fall_clock = 0.0
	if snap_to_end and value: fall_clock = FALL_DURATION
	if value:
		moving = false
		attack_left = 0.0

func setup(target: Node2D, drawing_canvas: Node2D) -> void:
	body = target
	canvas = drawing_canvas
	previous_position = body.position

func _process(delta: float) -> void:
	var current_position: Vector2 = body.get(position_property) if position_property != &"" else body.position
	update_animation(delta, current_position)
	canvas.queue_redraw()

func setup_companion(host: Node2D, property: StringName, texture: Texture2D) -> void:
	body = host
	canvas = host
	position_property = property
	sheet = texture
	previous_position = host.get(property)

func update_animation(delta: float, current_position: Vector2) -> void:
	var displacement := current_position - previous_position
	previous_position = current_position
	if down_state:
		fall_clock = minf(FALL_DURATION, fall_clock + delta)
		moving = false
		return
	# Room changes/save loads are teleports, not a walking step.
	var teleport_distance := maxf(80.0, 750.0 * minf(delta, 0.25))
	var walk_step := displacement.length() > 0.05 and displacement.length() < teleport_distance
	stationary_time = 0.0 if walk_step else stationary_time + delta
	if displacement.length() >= teleport_distance:
		stationary_time = 0.05
	# Render frames can outnumber physics ticks. Do not alternate idle/walk between ticks.
	var now_moving := walk_step or (moving and stationary_time < 0.05)
	if attack_left > 0.0:
		attack_left = maxf(0.0, attack_left - delta)
		now_moving = false
	elif walk_step:
		var next := displacement.normalized()
		# Keep the previous facing near a diagonal to absorb thumb jitter.
		if moving and absf(absf(next.x)-absf(next.y)) < 0.12 and direction.dot(next)>0:
			next = Vector2(signf(next.x),0) if absf(direction.x)>absf(direction.y) else Vector2(0,signf(next.y))
		direction = facing_lock if facing_lock != Vector2.ZERO else next
	if facing_lock != Vector2.ZERO: direction = facing_lock
	if now_moving != moving:
		clock = 0.0
	moving = now_moving
	clock += delta

func play_sword(toward: Vector2, duration: float = 0.32) -> void:
	if toward != Vector2.ZERO:
		direction = toward.normalized()
	attack_duration = maxf(duration, 0.08)
	attack_left = attack_duration
	moving = false
	clock = 0.0

func frame_info() -> Dictionary:
	if down_state:
		return {"row":9,"column":mini(3,int(fall_clock / (FALL_DURATION / 4.0))),"flip":false}
	var facing_row := 1 if absf(direction.x) > absf(direction.y) else (2 if direction.y < 0 else 0)
	var attacking := attack_left > 0.0
	var row: int = facing_row + (6 if attacking else 3 if moving else 0)
	var column := mini(3, int((1.0 - attack_left / attack_duration) * 4.0)) if attacking else int(clock * (10.0 if moving else 5.0)) % 6
	return {"row":row, "column":column, "flip":facing_row == 1 and direction.x < 0}

func draw_on(pos: Vector2, kneel: bool, down: bool) -> void:
	set_down(down)
	var info := frame_info()
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var scale_ := Vector2(PIXEL_SCALE, PIXEL_SCALE * (0.72 if kneel else 1.0))
	if info.flip:
		scale_.x = -scale_.x
	canvas.draw_set_transform(pos.round(), 0.0, scale_)
	var destination := Rect2(-FOOT_ANCHOR, Vector2(CELL, CELL))
	canvas.draw_texture_rect_region(sheet, destination, Rect2(info.column * CELL, info.row * CELL, CELL, CELL))
	canvas.draw_set_transform(Vector2.ZERO)
