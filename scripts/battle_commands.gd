extends Control
## One keyboard/mouse command flow shared by the story battle and field party.
var battle: Node2D
var guided_command := -1
var basic_range := 0.0
var state := "command"
var command_index := 0
var skill_index := 0
var last_actor := ""
var command_panel: Control
var skill_panel: Control
var command_buttons: Array[Button] = []
var skill_buttons: Array[Button] = []
var skill_keys: Array[String] = []
var turn_label: Label
var skill_info: Label
var cancel_button: Button
var pointer := Vector2.ZERO
const COMMANDS := ["移动","攻击","防御","结束回合"]
var confirm_panel: Panel
var confirm_label: Label
var confirm_buttons: Array[Button] = []
var confirm_index := 0
var confirm_actor := ""

func _ready() -> void:
	size = Vector2(960,640)
	pointer = get_global_mouse_position()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	command_panel = Control.new()
	add_child(command_panel)
	for i in range(COMMANDS.size()):
		var button := _button(command_panel,COMMANDS[i],i)
		var index: int = i
		button.pressed.connect(func():activate_command(index))
		button.mouse_entered.connect(func():
			if not command_disabled(index): command_index=index)
		command_buttons.append(button)
	skill_panel = Control.new()
	add_child(skill_panel)
	turn_label = _label(Vector2(32,463),20,Vector2(896,31))
	skill_info = _label(Vector2(32,505),17,Vector2(896,115))
	skill_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cancel_button = _button(self,"取消",0)
	cancel_button.position = Vector2(768,516)
	cancel_button.size = Vector2(160,76)
	cancel_button.add_theme_font_size_override("font_size",24)
	cancel_button.mouse_filter = Control.MOUSE_FILTER_STOP
	cancel_button.hide()
	cancel_button.pressed.connect(func():
		if available() and state in ["move","skills","target"]: back()
	)
	confirm_panel = Panel.new()
	confirm_panel.position = Vector2(280,205)
	confirm_panel.size = Vector2(400,180)
	add_child(confirm_panel)
	confirm_label = Label.new()
	confirm_label.position = Vector2(24,24)
	confirm_label.size = Vector2(352,65)
	confirm_label.add_theme_font_size_override("font_size",20)
	confirm_panel.add_child(confirm_label)
	for i in range(2):
		var button := _button(confirm_panel,["继续行动","结束回合"][i],0)
		button.position = Vector2(24+i*194,110)
		var choice: int = i
		button.pressed.connect(func():resolve_end_turn(choice==1))
		button.mouse_entered.connect(func():confirm_index=choice)
		confirm_buttons.append(button)
	confirm_panel.hide()

func _label(pos: Vector2, font_size: int, dimensions: Vector2) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = dimensions
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("eddbb7"))
	add_child(label)
	return label

func _button(parent: Control, text: String, row: int) -> Button:
	var button := Button.new()
	button.text = text
	button.position = Vector2(0,row*38)
	button.size = Vector2(156,34)
	if get_window().content_scale_size.y>1000:
		button.position.y=row*68
		button.size=Vector2(200,64)
		button.add_theme_font_size_override("font_size",28)
	button.focus_mode = Control.FOCUS_NONE
	if get_window().content_scale_size.y<=1000: button.add_theme_font_size_override("font_size",18)
	for key in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(.09,.12,.2,.96)
		style.border_color = Color("c4a978") if key!="disabled" else Color("4b5161")
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		button.add_theme_stylebox_override(key,style)
	button.add_theme_color_override("font_disabled_color",Color("626b7c"))
	parent.add_child(button)
	return button

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion: pointer=event.position
	if state=="confirm" and available() and event is InputEventKey and event.pressed:
		key_input(event)
		get_viewport().set_input_as_handled()

func command_disabled(index: int) -> bool:
	if guided_command >= 0: return index != guided_command
	return (index==0 and battle.movement_left<=.01) or (index in [1,2] and battle.action_used)

func request_end_turn() -> void:
	if not available() or guided_command >= 0: return
	var settings := get_tree().get_first_node_in_group("game_settings")
	if settings!=null and not settings.confirm_end_turn:
		battle._finish_turn()
		state = "command"
		sync()
		return
	confirm_actor = battle.actor
	confirm_index = 0
	state = "confirm"
	battle.selection = ""
	confirm_label.text = "是否结束%s的回合？" % battle._ui_name(battle.actor)
	sync()

func resolve_end_turn(confirmed: bool) -> void:
	if state!="confirm": return
	state = "command"
	if confirmed and available() and battle.actor==confirm_actor:
		battle._finish_turn()
	confirm_actor = ""
	sync()

func available() -> bool:
	return battle.mode=="battle" and battle._ui_player_turn() and not battle.resolution

func sync() -> void:
	visible = battle.mode=="battle"
	turn_label.text = battle._ui_turn_text()
	confirm_panel.visible = available() and state=="confirm"
	if battle.actor!=last_actor:
		last_actor = battle.actor
		state = "command"
		command_index = 0 if battle.movement_left>.01 else 1
		skill_index = 0
		_rebuild_skills()
		confirm_panel.hide()
	cancel_button.visible = available() and state in ["move","skills","target"]
	skill_info.size.x = 716 if cancel_button.visible else 896
	if not available():
		command_panel.hide()
		skill_panel.hide()
		skill_info.text = ""
		return
	while command_disabled(command_index): command_index=posmod(command_index+1,COMMANDS.size())
	var pos: Vector2 = battle._ui_actor_position()
	var x := pos.x+55
	if x+156>925: x=pos.x-205
	var anchor := Vector2(clampf(x,12,792),clampf(pos.y-80,158,324))
	command_panel.position = anchor
	skill_panel.position = anchor
	command_panel.visible = state=="command"
	skill_panel.visible = state=="skills"
	for i in range(COMMANDS.size()):
		command_buttons[i].disabled = command_disabled(i)
		command_buttons[i].text = ("▸ " if i==command_index else "  ")+COMMANDS[i]
	for i in range(2):
		confirm_buttons[i].text = ("▸ " if i==confirm_index else "  ")+["继续行动","结束回合"][i]
	for i in range(skill_buttons.size()):
		var skill: Dictionary = battle._ui_skills()[skill_keys[i]]
		skill_buttons[i].disabled = int(skill.get("cost",0))>battle._ui_mp()
		skill_buttons[i].text = ("▸ " if i==skill_index else "  ")+str(skill.name)
	skill_info.text = description() if state in ["skills","target"] else ""

func _rebuild_skills() -> void:
	for child in skill_panel.get_children():
		skill_panel.remove_child(child)
		child.queue_free()
	skill_keys.clear()
	skill_buttons.clear()
	for key in battle._ui_skills(): skill_keys.append(key)
	for i in range(skill_keys.size()):
		var skill: Dictionary = battle._ui_skills()[skill_keys[i]]
		var button := _button(skill_panel,str(skill.name),i)
		var index: int = i
		button.pressed.connect(func():activate_skill(index))
		button.mouse_entered.connect(func():skill_index=index)
		skill_buttons.append(button)

func activate_command(index: int) -> void:
	if not available() or state=="confirm" or command_disabled(index): return
	if battle.actor!=last_actor: sync()
	command_index = index
	match index:
		0:
			if battle.movement_left<=.01: return
			state = "move"
			battle._select("move")
		1:
			state = "target" if basic_range > 0 else "skills"
			battle.selection = "basic" if basic_range > 0 else ""
			_rebuild_skills()
		2: battle._select("guard")
		3: request_end_turn()
	sync()

func activate_skill(index: int) -> void:
	if not available() or battle.action_used or state=="confirm" or index<0 or index>=skill_keys.size(): return
	skill_index = index
	var key: String = skill_keys[index]
	if int(battle._ui_skills()[key].get("cost",0))>battle._ui_mp(): return
	battle._select(key)
	state = "target"
	sync()

func after_move() -> void:
	state = "command"
	command_index = 0 if battle.movement_left>.01 else 1
	battle.selection = ""
	sync()

func back() -> void:
	if state=="confirm":
		resolve_end_turn(false)
		return
	if state=="target" and basic_range<=0: state="skills"
	else: state="command"
	battle.selection = ""
	sync()

func key_input(event: InputEventKey) -> bool:
	if not available(): return false
	if state=="confirm":
		if event.echo: return true
		if event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: confirm_index=1-confirm_index
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]: resolve_end_turn(confirm_index==1)
		elif event.keycode in [KEY_ESCAPE,KEY_BACKSPACE]: resolve_end_turn(false)
		sync()
		return true
	if event.keycode in [KEY_UP,KEY_DOWN]:
		var step := -1 if event.keycode==KEY_UP else 1
		if state=="command":
			command_index = posmod(command_index+step,COMMANDS.size())
			while command_disabled(command_index): command_index=posmod(command_index+step,COMMANDS.size())
		elif state in ["skills","target"] and basic_range<=0:
			state = "skills"
			battle.selection = ""
			if not skill_keys.is_empty(): skill_index=posmod(skill_index+step,skill_keys.size())
		sync()
		return true
	if event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]:
		if event.echo: return true
		if state=="command": activate_command(command_index)
		elif state=="skills": activate_skill(skill_index)
		elif state=="target" and target_hovered(): battle._attack_target(battle.wolf)
		return true
	if event.keycode==KEY_BACKSPACE:
		back()
		return true
	return false

func pointer_input(event: InputEventMouseButton) -> bool:
	if not available() or not event.pressed: return false
	pointer = event.position
	if event.button_index==MOUSE_BUTTON_RIGHT:
		back()
		return true
	if event.button_index!=MOUSE_BUTTON_LEFT: return false
	if state=="move":
		battle._move_to(pointer)
		return true
	if state=="target" and target_hovered():
		battle._attack_target(battle.wolf)
		return true
	return false

func target_hovered() -> bool:
	return Rect2(battle.wolf+Vector2(-46,-58),Vector2(92,88)).has_point(pointer) and battle.wolf_hp>0

func description() -> String:
	if skill_keys.is_empty(): return ""
	var skill: Dictionary = battle._ui_skills()[skill_keys[skill_index]]
	return "%s　%s\n范围：以自身为中心，半径 %.0f　伤害：%d（%s）　消耗 MP：%d" % [skill.name,skill.get("description",""),skill.range,skill.damage,skill.get("type","物理"),skill.get("cost",0)]

func range_radius() -> float:
	if not available(): return 0
	if state=="move": return battle.movement_left
	if state=="target" and basic_range>0: return basic_range
	if state=="target": return float(battle._ui_skills()[skill_keys[skill_index]].range)
	return 0

func draw_world(canvas: Node2D) -> void:
	if not available(): return
	var origin_: Vector2 = battle._ui_actor_position()
	var radius := range_radius()
	if radius>0:
		# Do not clamp circle vertices to the rectangular arena. Bounds still constrain valid moves.
		canvas.draw_arc(origin_,radius,0,TAU,128,Color("85c7e6") if state=="move" else Color("e5c68d"),2,true)
	if state=="move" and Rect2(0,0,960,640).has_point(pointer):
		var valid: bool = battle._preview_reachable(pointer)
		var tint := Color("85c7e6") if valid else Color("df756d")
		canvas.draw_line(origin_,pointer,tint,2,true)
		canvas.draw_arc(pointer,11,0,TAU,32,tint,2,true)
	if state=="target" and target_hovered():
		canvas.draw_set_transform(battle.wolf,0,Vector2(1,.45))
		canvas.draw_arc(Vector2.ZERO,42,0,TAU,64,Color("f05d5d"),3,true)
		canvas.draw_set_transform(Vector2.ZERO)
