extends "res://scripts/tactical_wolf.gd"
signal resolved(victory: bool, remaining_hp: int, remaining_greta_hp: int, remaining_greta_mp: int)
const SlimeVisual = preload("res://scripts/slime_visual.gd")
const ENEMY := {"name":"绿色史莱姆", "hp":10, "agility":18.0, "experience":6}
const ENEMY_SKILLS := {
 "bounce":{"name":"弹跳撞击","damage":2,"range":68.0,"move":100.0},
 "press":{"name":"蓄力重压","damage":3,"range":60.0,"move":220.0}}
var slime_state := "idle"
var slime_clock := 0.0
var slime_turns := 0
var slime_hit := 0.0
const PARTY_SKILLS := {
 "slash":{"description":"挥剑斩击近处的敌人。","name":"斩击","range":105.0,"damage":3,"cost":0,"type":"物理"},
 "thrust":{"description":"向前突刺，命中后击退目标。","name":"突刺","range":155.0,"damage":2,"cost":0,"type":"物理"},
 "tap":{"description":"用木棍敲打近处的敌人。","name":"敲击","range":85.0,"damage":1,"cost":0,"type":"物理"},
 "cat":{"description":"将黑猫丢向远处目标，造成物理伤害。","name":"丢黑猫","range":300.0,"damage":1,"cost":0,"type":"物理"},
 "missile":{"description":"凝聚魔力射出飞弹，消耗2 MP。","name":"魔法飞弹","range":360.0,"damage":2,"cost":2,"type":"魔法"}}
var starting_mp := 6
var maximum_mp := 6
var maximum_greta_mp := 8
var starting_hp := 10
var maximum_hp := 10
var starting_greta_hp := 8
var starting_greta_mp := 8
var maximum_greta_hp := 8
var greta_hp := 8
var greta_mp := 8
var defenses := {"katherine":false,"greta":false}
var projectile_time := 0.0
var projectile_origin := Vector2.ZERO
var projectile_target := Vector2.ZERO
var projectile_kind := ""
var used_skills: Array[String] = []

func _ready() -> void:
 super._ready()
 _begin_battle()

func _show_line() -> void:
 pass # Field encounters never replay the chapter's story paragraphs.

func _begin_battle() -> void:
 super._begin_battle()
 hp = starting_hp
 mp = starting_mp
 max_mp = maximum_mp
 greta_hp = starting_greta_hp
 greta_mp = starting_greta_mp
 greta = Vector2(300,360)
 line_index = 40
 wolf_hp = int(ENEMY.hp)
 agility = {"katherine":32.0,"greta":20.0,"wolf":float(ENEMY.agility)}
 gauges = {"katherine":0.0,"greta":0.0,"wolf":0.0}
 defenses = {"katherine":false,"greta":false}
 slime_turns = 0
 slime_state = "idle"
 slime_clock = 0.0
 battle_note = "绿色史莱姆跳了过来。"

func member_position(key: String) -> Vector2:
 return player.position if key=="katherine" else greta

func member_hp(key: String) -> int:
 return hp if key=="katherine" else greta_hp

func _tick_timeline(delta: float) -> void:
 if mode!="battle" or actor!="" or resolution: return
 var next_actor := ""
 var soonest := INF
 for key in ["katherine","greta","wolf"]:
  if key!="wolf" and member_hp(key)<=0: continue
  var until: float = (100.0-float(gauges[key]))/float(agility[key])
  if until<soonest:
   soonest = until
   next_actor = key
 var advance := minf(delta,soonest)
 round_clock += advance
 for key in gauges:
  if key=="wolf" or member_hp(key)>0: gauges[key] = minf(100.0,float(gauges[key])+float(agility[key])*advance)
 if soonest<=delta+0.00001:
  actor = next_actor
  action_history.append(actor)
  if actor=="wolf": _wolf_turn()
  else:
   action_used = false
   defenses[actor] = false
   guarded = false
   movement_left = MOVE_BUDGET
   selection = "move"
   battle_note = ("凯瑟琳" if actor=="katherine" else "格蕾塔")+"的行动"

func _select(key: String) -> void:
 if mode!="battle" or actor not in ["katherine","greta"] or resolution: return
 if actor=="greta":
  if key=="slash": key = "tap"
  if key=="thrust": key = "cat"
 elif key=="missile": return
 if key=="move" and movement_left<=.01: return
 if key!="move" and action_used: return
 selection = key
 if key=="guard":
  defenses[actor] = true
  action_used = true
  battle_note = "架起防御。"
  commands.after_move()
 elif key=="wait": _finish_turn()

func _reachable(destination: Vector2) -> bool:
 if actor not in ["katherine","greta"]: return false
 var other := "greta" if actor=="katherine" else "katherine"
 return movement_left>.01 and LIMITS.has_point(destination) and destination.distance_to(member_position(actor))<=movement_left+0.01 and destination.distance_to(wolf)>=38 and (member_hp(other)<=0 or destination.distance_to(member_position(other))>=32)

func _move_to(destination: Vector2) -> bool:
 if mode!="battle" or resolution or not _reachable(destination): return false
 var origin_: Vector2 = member_position(actor)
 var other := "greta" if actor=="katherine" else "katherine"
 for obstacle in [wolf,member_position(other)] if member_hp(other)>0 else [wolf]:
  if Geometry2D.get_closest_point_to_segment(obstacle,origin_,destination).distance_to(obstacle)<32:
   battle_note = "路线被挡住了，请绕行。"
   return false
 movement_left = maxf(0,movement_left-origin_.distance_to(destination))
 resolution = true
 motion = create_tween()
 if actor=="katherine": motion.tween_property(player,"position",destination,.24)
 else: motion.tween_property(self,"greta",destination,.24)
 motion.tween_callback(func():
  resolution=false
  commands.after_move())
 return true

func _attack_target(position: Vector2) -> bool:
 if mode!="battle" or actor not in ["katherine","greta"] or resolution or action_used or not PARTY_SKILLS.has(selection): return false
 if (actor=="katherine" and selection not in ["slash","thrust"]) or (actor=="greta" and selection not in ["tap","cat","missile"]): return false
 var skill: Dictionary = PARTY_SKILLS[selection]
 if position.distance_to(wolf)>38 or member_position(actor).distance_to(wolf)>float(skill.range):
  battle_note = "目标不在射程内。"
  return false
 if actor=="greta" and greta_mp<int(skill.cost):
  battle_note = "MP不足，不消耗行动。"
  return false
 action_used = true
 if actor=="greta": greta_mp -= int(skill.cost)
 if actor=="greta": greta_visual.direction = greta.direction_to(wolf)
 used_skills.append(selection)
 preload("res://scripts/damage_number.gd").pop(self,wolf,int(skill.damage))
 wolf_hp = maxi(0,wolf_hp-int(skill.damage))
 slime_hit = .15
 if wolf_hp==0:
  slime_state = "death"
  slime_clock = 0.0
  wolf_winding = false
 battle_note = skill.name+"命中：%d点%s伤害。" % [skill.damage,skill.type]
 resolution = true
 if selection in ["cat","missile"]:
  projectile_time = .32
  projectile_origin = greta+Vector2(0,-18)
  projectile_target = wolf+Vector2(0,-12)
  projectile_kind = selection
 else:
  slash = .25
  facing = member_position(actor).direction_to(wolf)
  if actor=="katherine": katherine_visual.play_sword(facing, .32)
  elif actor=="greta": greta_visual.play_sword(facing, .32)
 motion = create_tween()
 if selection=="thrust": motion.tween_property(self,"wolf",(wolf+facing*30).clamp(LIMITS.position,LIMITS.end-Vector2.ONE),.25)
 else: motion.tween_interval(.35)
 if wolf_hp==0: motion.tween_interval(.4)
 motion.tween_callback(func():
  resolution = false
  if wolf_hp<=0:
   won = true
   mode = "ended"
   resolved.emit(true,hp,greta_hp,greta_mp)
  else: commands.after_move())
 return true

func _wolf_turn() -> void:
 # Internal wolf position/gauge fields are inherited; only the field enemy uses this AI.
 resolution = true
 slime_turns += 1
 motion = create_tween()
 if wolf_winding:
  battle_note = "史莱姆发动重压！离开预告落点可以避开。"
  slime_state = "bounce"
  slime_clock = 0.0
  # Commit to the displayed landing point even if a thrust knocked the slime back.
  var destination: Vector2 = locked_target.clamp(LIMITS.position,LIMITS.end-Vector2.ONE)
  motion.tween_property(self,"wolf",destination,.5)
  motion.tween_callback(func():
   for key in ["katherine","greta"]:
    if member_hp(key)>0 and member_position(key).distance_to(wolf)<float(ENEMY_SKILLS.press.range): _hurt_member(key,int(ENEMY_SKILLS.press.damage))
   wolf_winding = false)
 else:
  var chosen := "katherine"
  if hp<=0 or (greta_hp>0 and wolf.distance_to(greta)<wolf.distance_to(player.position)): chosen = "greta"
  if slime_turns%3==2:
   locked_target = wolf.move_toward(member_position(chosen),float(ENEMY_SKILLS.press.move)).clamp(LIMITS.position,LIMITS.end-Vector2.ONE)
   wolf_winding = true
   slime_state = "idle"
   battle_note = "史莱姆缩起身体蓄力：下次行动重压红圈，快离开落点。"
   motion.tween_interval(.35)
  else:
   slime_state = "bounce"
   slime_clock = 0.0
   var desired: Vector2 = wolf.move_toward(member_position(chosen),maxf(0,minf(float(ENEMY_SKILLS.bounce.move),wolf.distance_to(member_position(chosen))-42)))
   battle_note = "史莱姆弹跳撞击！"
   motion.tween_property(self,"wolf",desired,.5)
   motion.tween_callback(func():
    if member_hp(chosen)>0 and member_position(chosen).distance_to(wolf)<float(ENEMY_SKILLS.bounce.range): _hurt_member(chosen,int(ENEMY_SKILLS.bounce.damage))
    else: battle_note = "史莱姆够不到目标，撞击落空。")
 motion.tween_interval(.15)
 motion.tween_callback(func():
  slime_state = "idle"
  resolution = false
  if mode=="battle": _finish_turn())

func _hurt_member(key: String, amount: int) -> void:
 var damage := maxi(0,amount-(2 if defenses[key] else 0))
 preload("res://scripts/damage_number.gd").pop(self,member_position(key),damage)
 if key=="katherine": hp = maxi(0,hp-damage)
 else: greta_hp = maxi(0,greta_hp-damage)
 if member_hp(key)==0: gauges[key] = 0.0
 if hp==0 and greta_hp==0 and mode=="battle":
  mode = "ended"
  resolved.emit(false,1,1,greta_mp)

func _take_damage(amount: int) -> void:
 _hurt_member("katherine",amount)

func _process(delta: float) -> void:
 super._process(delta)
 slime_clock += delta
 slime_hit = maxf(0.0,slime_hit-delta)
 projectile_time = maxf(0,projectile_time-delta)

func _ui_player_turn() -> bool:
 return actor in ["katherine","greta"]

func _ui_actor_position() -> Vector2:
 return member_position(actor)

func _ui_skills() -> Dictionary:
 var result := {}
 for key in ["tap","cat","missile"] if actor=="greta" else ["slash","thrust"]:
  result[key] = PARTY_SKILLS[key]
 return result

func _ui_mp() -> int:
 return greta_mp if actor=="greta" else mp

func _ui_name(key: String) -> String:
 return str(ENEMY.name) if key=="wolf" else super._ui_name(key)

func _preview_reachable(destination: Vector2) -> bool:
 if not _reachable(destination): return false
 var other := "greta" if actor=="katherine" else "katherine"
 for obstacle in [wolf,member_position(other)] if member_hp(other)>0 else [wolf]:
  if Geometry2D.get_closest_point_to_segment(obstacle,member_position(actor),destination).distance_to(obstacle)<32: return false
 return true

func _is_controlled_character(is_greta: bool) -> bool:
 return is_greta if actor=="greta" else not is_greta

func _draw_person(pos: Vector2, is_greta: bool, kneel: bool, down: bool) -> void:
 super._draw_person(pos,is_greta,kneel,down or (greta_hp<=0 if is_greta else hp<=0))

func _draw_healthbars() -> void:
 _resource_bars(player.position,hp,maximum_hp,mp,maximum_mp)
 _resource_bars(greta,greta_hp,maximum_greta_hp,greta_mp,maximum_greta_mp)
 _resource_bars(wolf,wolf_hp,int(ENEMY.hp),0,0)

func _draw() -> void:
 texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 draw_rect(Rect2(0,0,960,640),Color("182333"))
 draw_rect(Rect2(80,110,800,335),Color("77876c"))
 for i in range(70):
  var point := Vector2(110+(i*137)%745,195+(i*83)%240)
  draw_line(point,point+Vector2(sin(dust_clock+i)*3,-7),Color("a9b38a"),2)
 if wolf_winding:
  draw_circle(locked_target,float(ENEMY_SKILLS.press.range),Color(1,.25,.2,.12))
  draw_arc(locked_target,float(ENEMY_SKILLS.press.range),0,TAU,48,Color("e38a78"),2)
  draw_line(wolf,locked_target,Color("c2796d"),2)
 _draw_person(greta,true,false,false)
 _draw_person(player.position,false,false,false)
 SlimeVisual.draw_on(self,wolf,slime_state,slime_clock,Color(1.4,1.4,1.4) if slime_hit>0 else Color.WHITE)
 if mode!="battle": return
 draw_rect(Rect2(24,450,912,190),Color("182333"))
 _draw_timeline(["katherine","greta","wolf"])
 commands.draw_world(self)
 _draw_healthbars()
 if projectile_time>0:
  var pos := projectile_origin.lerp(projectile_target,1-projectile_time/.32)
  if projectile_kind=="missile":
   draw_circle(pos,8,Color("b9a3f3"))
   draw_arc(pos,13,0,TAU,24,Color("e3d8ff"),2)
  else:
   draw_circle(pos,9,Color("252531"))
   for side in [-1,1]:
    draw_colored_polygon(PackedVector2Array([pos+Vector2(side*8,-3),pos+Vector2(side*7,-16),pos+Vector2(side*2,-7)]),Color("252531"))
    draw_circle(pos+Vector2(side*4,-2),2,Color("dcc582"))
