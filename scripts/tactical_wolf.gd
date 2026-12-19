extends "res://scripts/arena_base.gd"
const LIMITS := Rect2(150,230,670,195)
const MOVE_BUDGET := 150.0
const SKILLS := {
	"slash":{"name":"斩击","range":105.0,"damage":2,"cost":0,"type":"物理","description":"挥剑斩击近处的敌人。"},
	"thrust":{"name":"突刺","range":155.0,"damage":1,"cost":0,"type":"物理","description":"向前突刺，命中后击退目标。"}}
var agility := {"katherine":32.0,"wolf":23.0}
var gauges := {"katherine":0.0,"wolf":0.0}
var actor := ""
var selection := "move"
var movement_left := MOVE_BUDGET
var action_used := false
var guarded := false
var wolf_winding := false
var locked_target := Vector2.ZERO
var commands: Control
var mp := 6
var max_mp := 6
var tactical_panel: Control
var action_buttons: Dictionary = {}
var action_hint: Label
var explanation: Label
var cursor := Vector2.ZERO
var action_history: Array[String] = []
var round_clock := 0.0
var highlights: Array[Vector2] = []
var motion: Tween
var resolution := false

func _ready() -> void:
	super._ready()
	_make_actions()

func _make_actions() -> void:
	commands = preload("res://scripts/battle_commands.gd").new()
	commands.battle = self
	for c in get_children():
		if c is CanvasLayer:
			c.add_child(commands)
			break
	tactical_panel = commands

func _begin_battle() -> void:
	super._begin_battle()
	hp=10
	wolf_hp=8
	phase="tactical"
	gauges={"katherine":0.0,"wolf":0.0}
	actor=""
	selection="move"
	guarded=false
	wolf_winding=false
	resolution=false
	action_used=false
	movement_left=MOVE_BUDGET
	action_history.clear()
	round_clock=0
	battle_note="时间轴推进中：凯瑟琳敏捷32，狼敏捷23。轮到你时会暂停。"

func _physics_process(delta: float) -> void:
	if mode=="battle" and actor=="" and not resolution:
		_tick_timeline(delta)

func _tick_timeline(_delta: float) -> void: pass
func _finish_turn() -> void:
	if actor!="": gauges[actor]=0.0
	actor=""
	selection="move"

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed: return
	if mode=="battle" and commands.key_input(event): get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if mode=="battle" and event is InputEventMouseButton and commands.pointer_input(event):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	super._process(delta)
	slash=maxf(0,slash-delta)

	if is_instance_valid(commands): commands.sync()

func _ui_player_turn() -> bool:
	return actor=="katherine"

func _ui_actor_position() -> Vector2:
	return player.position

func _ui_skills() -> Dictionary:
	return SKILLS

func _ui_mp() -> int:
	return mp

func _ui_name(key: String) -> String:
	return "凯瑟琳" if key=="katherine" else "格蕾塔" if key=="greta" else "狼"

func _ui_turn_text() -> String:
	return _ui_name(actor)+"的行动" if actor!="" else "等待行动"

func _preview_reachable(destination: Vector2) -> bool:
	return _reachable(destination) and Geometry2D.get_closest_point_to_segment(wolf,player.position,destination).distance_to(wolf)>=36

func _draw_timeline(keys: Array) -> void:
	draw_rect(Rect2(100,55,760,76),Color("222b3a"))
	for i in range(keys.size()):
		var key: String = keys[i]
		var y := 70+i*20
		draw_string(ThemeDB.fallback_font,Vector2(110,y+5),_ui_name(key),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("f2e4cb"))
		draw_line(Vector2(205,y),Vector2(830,y),Color("637386"),3)
		draw_circle(Vector2(205+6.25*float(gauges[key]),y),6,Color("ebc976") if key=="katherine" else Color("b39be1") if key=="greta" else Color("cf8f8b"))

func _resource_bars(pos: Vector2, current_hp: int, max_hp: int, current_mp: int, maximum_mp: int) -> void:
	var origin_ := pos+Vector2(-32,-83)
	for i in range(2):
		var current: int = current_hp if i==0 else current_mp
		var maximum: int = max_hp if i==0 else maximum_mp
		var at := origin_+Vector2(0,i*12)
		var tint := Color("69bf84") if i==0 else Color("629ddc")
		draw_rect(Rect2(at-Vector2.ONE,Vector2(66,11)),Color("171c28"))
		draw_rect(Rect2(at,Vector2(64,9)),Color("283142"))
		if maximum>0: draw_rect(Rect2(at,Vector2(64*clampf(float(current)/maximum,0,1),9)),tint)
		draw_string(ThemeDB.fallback_font,at+Vector2(-19,8),"HP" if i==0 else "MP",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("f2e9d9"))
		var text_ := "%d/%d" % [current,maximum]
		draw_string(ThemeDB.fallback_font,at+Vector2(15,9),text_,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("141b2c"))
		draw_string(ThemeDB.fallback_font,at+Vector2(14,8),text_,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("fff6df"))

func _draw_healthbars() -> void:
	_resource_bars(player.position,hp,10,mp,max_mp)
	_resource_bars(wolf,wolf_hp,8,0,0)

var won := false
func _reachable(destination: Vector2) -> bool:
	return movement_left>.01 and LIMITS.has_point(destination) and destination.distance_to(player.position)<=movement_left+0.01 and destination.distance_to(wolf)>=38

