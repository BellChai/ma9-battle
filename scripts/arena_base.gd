extends Node2D
const Visual = preload("res://scripts/katherine_visual.gd")
var player := CharacterBody2D.new()
var greta := Vector2.ZERO
var katherine_visual := Visual.new()
var greta_visual := Visual.new()
var wolf := Vector2(700,310)
var hp := 10
var wolf_hp := 8
var phase := ""
var mode := "battle"
var line_index := 0
var battle_note := ""
var dust_clock := 0.0
var slash := 0.0

func _ready() -> void:
	add_child(player)
	add_child(CanvasLayer.new())
	katherine_visual.body=player
	greta_visual.sheet=preload("res://assets/characters/greta.png")
	greta_visual.body=self
	greta_visual.position_property=&"greta"
	for v in [katherine_visual,greta_visual]:
		v.canvas=self
		add_child(v)
	connect("resolved",_result)

func _begin_battle() -> void:
	player.position=Vector2(415,310)

func _process(delta: float) -> void:
	dust_clock+=delta
	queue_redraw()

func _draw_person(pos: Vector2, second: bool, kneel: bool, down: bool) -> void:
	var v=greta_visual if second else katherine_visual
	v.draw_on(pos,kneel,down)

func _result(win: bool,_a:int,_b:int,_c:int) -> void:
	mode="finished"
	var layer=CanvasLayer.new()
	add_child(layer)
	var again=Button.new()
	again.position=Vector2(370,470)
	again.size=Vector2(220,56)
	again.text=("??" if win else "??")+" ? ??"
	layer.add_child(again)
	again.pressed.connect(func(): get_tree().call_deferred("reload_current_scene"))
var facing := Vector2.RIGHT
