extends RefCounted
const SHEET = preload("res://Cute_Fantasy_Free/Enemies/Slime_Green.png")
const CELL := 64

static func frame_info(state: String, clock: float) -> Vector2i:
	if state=="death": return Vector2i(mini(7,int(clock*12)),2)
	if state=="bounce": return Vector2i(int(clock*12)%8,1)
	return Vector2i(int(clock*6)%4,0)

static func draw_on(canvas: Node2D, pos: Vector2, state: String, clock: float, tint: Color = Color.WHITE) -> void:
	var frame := frame_info(state,clock)
	canvas.draw_set_transform(pos.round(),0,Vector2(3,3))
	canvas.draw_texture_rect_region(SHEET,Rect2(-32,-40,64,64),Rect2(frame.x*CELL,frame.y*CELL,CELL,CELL),tint)
	canvas.draw_set_transform(Vector2.ZERO)
