extends SceneTree
func _initialize():
 run.call_deferred()
func run():
 change_scene_to_file("res://arena.tscn")
 await scene_changed
 var b=current_scene
 await create_timer(3.5).timeout
 assert(b.actor=="katherine")
 b.wolf=b.player.position+Vector2(75,0)
 b.wolf_hp=3
 b.selection="slash"
 assert(b._attack_target(b.wolf))
 await create_timer(1.0).timeout
 assert(b.won and b.wolf_hp==0)
 b.get_child(-1).get_child(0).pressed.emit()
 await scene_changed
 assert(current_scene.wolf_hp==10 and not current_scene.won)
 print("PASS first turn / slash / win / retry")
 quit()
