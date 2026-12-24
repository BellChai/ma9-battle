extends RefCounted
## Decorative tabletop props for the tactical-pause filter.  Purely a view:
## all shapes are procedural vector art, drawn before the text HUD so they
## sit behind the interface and never block input or gameplay.

const GOLD := Color("e4bd76")
const GOLD_HI := Color("fff0bd")
const GOLD_DEEP := Color("937244")
const TEAL := Color("67ded2")
const TEAL_DEEP := Color("2e7377")
const INK := Color("3d2f2b")
const PARCHMENT := Color("d7c28e")
const SAND := Color("efbd6d")

## Driven by the pause-filter transition: every colour fades with this value.
static var opacity_scale := 1.0


static func _c(base: Color, alpha: float) -> Color:
	return Color(base.r, base.g, base.b, alpha * opacity_scale)


static func _quad(from: Vector2, control: Vector2, to: Vector2, count: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for i in range(count + 1):
		var t := float(i) / float(count)
		var u := 1.0 - t
		points.append(u * u * from + 2.0 * u * t * control + t * t * to)
	return points


static func draw_all(canvas: CanvasItem, _clock: float) -> void:
	_draw_sextant(canvas)
	_draw_element_wheel(canvas)
	_draw_hourglass(canvas)
	_draw_scroll_and_quill(canvas)
	_draw_dice(canvas)


# Top-right: a brass sextant / astrolabe limb peeking out of the edge.
static func _draw_sextant(canvas: CanvasItem) -> void:
	var pivot := Vector2(975.0, -6.0)
	var a0 := deg_to_rad(84.0)
	var a1 := deg_to_rad(188.0)
	var n := 46
	var outer: Array[Vector2] = []
	var inner: Array[Vector2] = []
	for i in range(n + 1):
		var t := float(i) / float(n)
		var a := lerpf(a0, a1, t)
		var d := Vector2(cos(a), sin(a))
		outer.append(pivot + d * 136.0)
		inner.append(pivot + d * 108.0)
	var band_pts := PackedVector2Array()
	var band_cols := PackedColorArray()
	for i in range(n + 1):
		var t := float(i) / float(n)
		band_pts.append(outer[i])
		band_cols.append(_c(GOLD, 0.30 * (1.0 - 0.45 * t)))
	for i in range(n, -1, -1):
		var t := float(i) / float(n)
		band_pts.append(inner[i])
		band_cols.append(_c(GOLD_DEEP, 0.24 * (1.0 - 0.50 * t)))
	canvas.draw_polygon(band_pts, band_cols)
	var out_cols := PackedColorArray()
	var in_cols := PackedColorArray()
	for i in range(n + 1):
		var t := float(i) / float(n)
		out_cols.append(_c(GOLD_HI.lerp(GOLD, t), 0.72 * (1.0 - 0.55 * t)))
		in_cols.append(_c(GOLD, 0.52 * (1.0 - 0.55 * t)))
	canvas.draw_polyline_colors(PackedVector2Array(outer), out_cols, 2.7, true)
	canvas.draw_polyline_colors(PackedVector2Array(inner), in_cols, 1.4, true)
	for i in range(27):
		var t := float(i) / 26.0
		var a := lerpf(a0, a1, t)
		var d := Vector2(cos(a), sin(a))
		var ln := 10.0 if i % 4 == 0 else 5.0
		var alpha := (0.54 if i % 4 == 0 else 0.30) * (1.0 - 0.55 * t)
		canvas.draw_line(pivot + d * 108.0, pivot + d * (108.0 - ln), _c(GOLD_HI, alpha), 1.4 if i % 4 == 0 else 1.0, true)
	for ang_deg in [92.0, 164.0]:
		var a := deg_to_rad(float(ang_deg))
		var d := Vector2(cos(a), sin(a))
		var p1 := pivot + d * 30.0
		var p2 := pivot + d * 136.0
		canvas.draw_line(p1, p2, _c(GOLD, 0.34), 5.0, true)
		canvas.draw_line(p1, p2, _c(GOLD_HI, 0.55), 1.3, true)
	var lens := pivot + Vector2(cos(deg_to_rad(125.0)), sin(deg_to_rad(125.0))) * 76.0
	canvas.draw_circle(lens, 15.0, _c(TEAL_DEEP, 0.45))
	canvas.draw_circle(lens, 11.5, _c(TEAL, 0.20))
	canvas.draw_arc(lens, 15.0, 0.0, TAU, 24, _c(GOLD_HI, 0.64), 2.0, true)
	canvas.draw_line(lens + Vector2(-9.0, 0.0), lens + Vector2(9.0, 0.0), _c(GOLD_HI, 0.33), 1.0, true)
	canvas.draw_line(lens + Vector2(0.0, -9.0), lens + Vector2(0.0, 9.0), _c(GOLD_HI, 0.33), 1.0, true)
	var knob := pivot + Vector2(cos(a0), sin(a0)) * 136.0
	canvas.draw_circle(knob, 5.0, _c(GOLD, 0.55))
	canvas.draw_arc(knob, 5.0, 0.0, TAU, 16, _c(GOLD_HI, 0.5), 1.2, true)


# Top-centre: an element wheel, cropped by the top edge.
static func _draw_element_wheel(canvas: CanvasItem) -> void:
	var center := Vector2(552.0, 20.0)
	var outer_r := 86.0
	var inner_r := 30.0
	var quad_cols: Array[Color] = [Color("63d7cf"), Color("8fc37a"), Color("e4a456"), Color("8997da")]
	for q in range(4):
		var start := deg_to_rad(float(q) * 90.0)
		var end := start + deg_to_rad(90.0)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		pts.append(center)
		cols.append(_c(quad_cols[q], 0.04))
		for i in range(11):
			var a := lerpf(start, end, float(i) / 10.0)
			pts.append(center + Vector2(cos(a), sin(a)) * outer_r)
			cols.append(_c(quad_cols[q], 0.30))
		canvas.draw_polygon(pts, cols)
	canvas.draw_arc(center, outer_r, 0.0, TAU, 72, _c(GOLD, 0.55), 2.2, true)
	canvas.draw_arc(center, outer_r - 5.0, 0.0, TAU, 72, _c(GOLD_HI, 0.23), 1.0, true)
	canvas.draw_circle(center, inner_r, _c(Color(0.04, 0.07, 0.11), 0.78))
	canvas.draw_arc(center, inner_r, 0.0, TAU, 40, _c(GOLD, 0.52), 1.8, true)
	for i in range(36):
		var a := TAU * float(i) / 36.0
		var d := Vector2(cos(a), sin(a))
		var rr := outer_r - (8.0 if i % 3 == 0 else 4.0)
		canvas.draw_line(center + d * rr, center + d * (outer_r - 2.0), _c(GOLD_HI, 0.36), 1.2, true)
	var font := ThemeDB.fallback_font
	var glyphs: Array[String] = ["水", "地", "火", "风"]
	for q in range(4):
		var a := deg_to_rad(45.0 + float(q) * 90.0)
		var pos := center + Vector2(cos(a), sin(a)) * 58.0
		canvas.draw_string(font, pos + Vector2(-8.0, 5.0), glyphs[q], HORIZONTAL_ALIGNMENT_CENTER, 16.0, 13, _c(quad_cols[q].lerp(Color.WHITE, 0.25), 0.88))
	# central four-point compass star
	canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(0.0, -8.0), center + Vector2(3.5, 0.0), center + Vector2(0.0, 8.0), center + Vector2(-3.5, 0.0)]), _c(GOLD_HI, 0.55))
	canvas.draw_circle(center, 2.0, _c(GOLD_HI, 0.8))


# Bottom-centre: a partly cropped hourglass standing between HUD and button.
static func _draw_hourglass(canvas: CanvasItem) -> void:
	var c := Vector2(684.0, 562.0)
	var top_y := c.y - 68.0
	var bottom_y := c.y + 70.0
	# brass side pillars
	canvas.draw_line(Vector2(c.x - 27.0, top_y + 9.0), Vector2(c.x - 26.0, bottom_y - 8.0), _c(GOLD_DEEP, 0.38), 2.0, true)
	canvas.draw_line(Vector2(c.x + 27.0, top_y + 9.0), Vector2(c.x + 26.0, bottom_y - 8.0), _c(GOLD_DEEP, 0.38), 2.0, true)
	# upper glass bulb
	var n := 18
	var upper_pts := PackedVector2Array()
	var upper_cols := PackedColorArray()
	for i in range(n + 1):
		var t := float(i) / float(n)
		var y := lerpf(top_y + 9.0, c.y - 2.0, t)
		var w := 7.0 + 21.0 * pow(1.0 - t, 1.5)
		upper_pts.append(Vector2(c.x - w, y))
		upper_cols.append(_c(TEAL, 0.15 * (1.0 - 0.25 * t)))
	for i in range(n, -1, -1):
		var t := float(i) / float(n)
		var y := lerpf(top_y + 9.0, c.y - 2.0, t)
		var w := 7.0 + 21.0 * pow(1.0 - t, 1.5)
		upper_pts.append(Vector2(c.x + w, y))
		upper_cols.append(_c(TEAL, 0.15 * (1.0 - 0.25 * t)))
	canvas.draw_polygon(upper_pts, upper_cols)
	# lower glass bulb
	var lower_pts := PackedVector2Array()
	var lower_cols := PackedColorArray()
	for i in range(n + 1):
		var t := float(i) / float(n)
		var y := lerpf(c.y + 2.0, bottom_y - 8.0, t)
		var w := 7.0 + 22.0 * pow(t, 1.5)
		lower_pts.append(Vector2(c.x - w, y))
		lower_cols.append(_c(TEAL_DEEP, 0.19 * (0.6 + 0.4 * t)))
	for i in range(n, -1, -1):
		var t := float(i) / float(n)
		var y := lerpf(c.y + 2.0, bottom_y - 8.0, t)
		var w := 7.0 + 22.0 * pow(t, 1.5)
		lower_pts.append(Vector2(c.x + w, y))
		lower_cols.append(_c(TEAL_DEEP, 0.19 * (0.6 + 0.4 * t)))
	canvas.draw_polygon(lower_pts, lower_cols)
	# sand: upper mound, stream and lower pile
	var sand_upper := PackedVector2Array([c + Vector2(-12.0, -26.0), c + Vector2(12.0, -26.0), c + Vector2(5.0, -9.0), c + Vector2(0.0, -1.0), c + Vector2(-5.0, -9.0)])
	canvas.draw_colored_polygon(sand_upper, _c(SAND, 0.50))
	canvas.draw_line(c + Vector2(0.0, -1.0), c + Vector2(0.0, 32.0), _c(SAND, 0.42), 1.3, true)
	var sand_lower := PackedVector2Array([c + Vector2(-16.0, 47.0), c + Vector2(16.0, 47.0), c + Vector2(21.0, 61.0), c + Vector2(11.0, 66.0), c + Vector2(-11.0, 66.0), c + Vector2(-21.0, 61.0)])
	canvas.draw_colored_polygon(sand_lower, _c(SAND, 0.45))
	# glass outlines
	canvas.draw_polyline(PackedVector2Array([Vector2(c.x - 28.0, top_y + 10.0), Vector2(c.x - 20.0, top_y + 28.0), Vector2(c.x - 10.0, c.y - 12.0), Vector2(c.x - 7.0, c.y - 1.0)]), _c(GOLD_HI, 0.42), 1.5, true)
	canvas.draw_polyline(PackedVector2Array([Vector2(c.x + 28.0, top_y + 10.0), Vector2(c.x + 20.0, top_y + 28.0), Vector2(c.x + 10.0, c.y - 12.0), Vector2(c.x + 7.0, c.y - 1.0)]), _c(GOLD_HI, 0.42), 1.5, true)
	canvas.draw_polyline(PackedVector2Array([Vector2(c.x - 7.0, c.y + 1.0), Vector2(c.x - 10.0, c.y + 12.0), Vector2(c.x - 21.0, c.y + 47.0), Vector2(c.x - 27.0, bottom_y - 9.0)]), _c(GOLD, 0.38), 1.5, true)
	canvas.draw_polyline(PackedVector2Array([Vector2(c.x + 7.0, c.y + 1.0), Vector2(c.x + 10.0, c.y + 12.0), Vector2(c.x + 21.0, c.y + 47.0), Vector2(c.x + 27.0, bottom_y - 9.0)]), _c(GOLD, 0.38), 1.5, true)
	# brass caps
	var cap_top := PackedVector2Array([Vector2(c.x - 32.0, top_y), Vector2(c.x + 32.0, top_y), Vector2(c.x + 29.0, top_y + 10.0), Vector2(c.x + 24.0, top_y + 14.0), Vector2(c.x - 24.0, top_y + 14.0), Vector2(c.x - 29.0, top_y + 10.0)])
	canvas.draw_colored_polygon(cap_top, _c(GOLD_DEEP, 0.43))
	canvas.draw_line(Vector2(c.x - 30.0, top_y + 1.0), Vector2(c.x + 30.0, top_y + 1.0), _c(GOLD_HI, 0.58), 1.5, true)
	var cap_bottom := PackedVector2Array([Vector2(c.x - 24.0, bottom_y - 13.0), Vector2(c.x + 24.0, bottom_y - 13.0), Vector2(c.x + 29.0, bottom_y - 8.0), Vector2(c.x + 32.0, bottom_y), Vector2(c.x - 32.0, bottom_y), Vector2(c.x - 29.0, bottom_y - 8.0)])
	canvas.draw_colored_polygon(cap_bottom, _c(GOLD_DEEP, 0.45))
	canvas.draw_line(Vector2(c.x - 30.0, bottom_y - 1.0), Vector2(c.x + 30.0, bottom_y - 1.0), _c(GOLD_HI, 0.50), 1.4, true)
	canvas.draw_circle(Vector2(c.x, top_y + 5.0), 2.5, _c(GOLD_HI, 0.55))


# Bottom-left: rolled parchment under a feather quill, moved here for balance.
# It is deliberately behind the text HUD, so partial text overlap is fine.
static func _draw_scroll_and_quill(canvas: CanvasItem) -> void:
	var center := Vector2(109.0, 532.0)
	var xf := Transform2D(deg_to_rad(12.0), center)
	var page: Array[Vector2] = [Vector2(-96.0, -23.0), Vector2(72.0, -25.0), Vector2(81.0, -19.0), Vector2(79.0, 20.0), Vector2(70.0, 25.0), Vector2(-94.0, 24.0), Vector2(-98.0, 17.0)]
	var page_pts := PackedVector2Array()
	var page_cols := PackedColorArray()
	for i in range(page.size()):
		page_pts.append(xf * page[i])
		var t := float(i) / float(page.size() - 1)
		page_cols.append(_c(PARCHMENT.lerp(Color("f2dfb6"), 0.25 * t), 0.44 * (1.0 - 0.18 * t)))
	canvas.draw_polygon(page_pts, page_cols)
	# rolled left and right ends
	canvas.draw_polyline(PackedVector2Array([xf * Vector2(-92.0, -21.0), xf * Vector2(-92.0, 22.0)]), _c(GOLD_DEEP, 0.42), 8.0, true)
	canvas.draw_polyline(PackedVector2Array([xf * Vector2(-92.0, -20.0), xf * Vector2(-92.0, 20.0)]), _c(GOLD_HI, 0.25), 1.5, true)
	canvas.draw_polyline(PackedVector2Array([xf * Vector2(75.0, -22.0), xf * Vector2(75.0, 21.0)]), _c(GOLD_DEEP, 0.42), 8.0, true)
	canvas.draw_polyline(PackedVector2Array([xf * Vector2(75.0, -21.0), xf * Vector2(75.0, 19.0)]), _c(GOLD_HI, 0.25), 1.5, true)
	# ink sketch: small compass circle and a few lines of writing
	var ink_c: Vector2 = xf * Vector2(-4.0, 0.0)
	canvas.draw_arc(ink_c, 15.0, 0.0, TAU, 28, _c(INK, 0.35), 1.3, true)
	canvas.draw_arc(ink_c, 7.0, 0.0, TAU, 20, _c(INK, 0.26), 1.0, true)
	for i in range(4):
		var a := float(i) * PI * 0.5 + 0.3
		canvas.draw_line(ink_c + Vector2(cos(a), sin(a)) * 7.0, ink_c + Vector2(cos(a), sin(a)) * 15.0, _c(INK, 0.28), 1.0, true)
	for row in range(3):
		var yy := -13.0 + float(row) * 12.0
		canvas.draw_line(xf * Vector2(-80.0, yy), xf * Vector2(-33.0, yy + 1.5), _c(INK, 0.22), 1.2, true)
		canvas.draw_line(xf * Vector2(21.0, yy), xf * Vector2(63.0, yy + 2.0), _c(INK, 0.19), 1.1, true)
	# feather quill: curved shaft, soft vane fill and barbs
	var base := Vector2(38.0, 544.0)
	var tip := Vector2(163.0, 437.0)
	var control := Vector2(78.0, 468.0)
	var q := _quad(base, control, tip, 28)
	var left: Array[Vector2] = []
	var right: Array[Vector2] = []
	for i in range(q.size()):
		var t := float(i) / float(q.size() - 1)
		var tangent := (q[min(i + 1, q.size() - 1)] - q[max(i - 1, 0)]).normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		var w := 24.0 * pow(sin(PI * t), 0.8)
		left.append(q[i] + normal * w * 0.88)
		right.append(q[i] - normal * w * 1.12)
	var vane_pts := PackedVector2Array()
	var vane_cols := PackedColorArray()
	for i in range(q.size()):
		var t := float(i) / float(q.size() - 1)
		vane_pts.append(left[i])
		var col := Color("73bbb4").lerp(Color("fff0c9"), t)
		vane_cols.append(_c(col, 0.16 + 0.34 * t))
	for i in range(q.size() - 1, -1, -1):
		var t := float(i) / float(q.size() - 1)
		vane_pts.append(right[i])
		var col := Color("73bbb4").lerp(Color("fff0c9"), t)
		vane_cols.append(_c(col, 0.14 + 0.30 * t))
	canvas.draw_polygon(vane_pts, vane_cols)
	var shaft_cols := PackedColorArray()
	for i in range(q.size()):
		var t := float(i) / float(q.size() - 1)
		shaft_cols.append(_c(GOLD_HI.lerp(Color("fff8e6"), t), 0.35 + 0.30 * t))
	canvas.draw_polyline_colors(PackedVector2Array(q), shaft_cols, 1.8, true)
	for i in range(4, 25, 2):
		var t := float(i) / float(q.size() - 1)
		var tangent := (q[min(i + 1, q.size() - 1)] - q[i - 1]).normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		var w := 24.0 * pow(sin(PI * t), 0.8)
		var end_l := q[min(i + 1, q.size() - 1)] + normal * w * 0.82
		var end_r := q[min(i + 1, q.size() - 1)] - normal * w * 1.00
		canvas.draw_line(q[i], end_l, _c(GOLD_HI, 0.24), 1.0, true)
		canvas.draw_line(q[i], end_r, _c(GOLD_HI, 0.22), 1.0, true)
	# nib tucked near the base of the shaft
	canvas.draw_colored_polygon(PackedVector2Array([base + Vector2(-3.0, -3.0), base + Vector2(8.0, 9.0), base + Vector2(10.0, 20.0), base + Vector2(-4.0, 7.0)]), _c(GOLD, 0.42))


# Bottom-centre: a small ivory die, partly cut off by the bottom edge.
static func _draw_dice(canvas: CanvasItem) -> void:
	canvas.draw_circle(Vector2(589.0, 613.0), 47.0, _c(GOLD, 0.045))
	var left_face := PackedVector2Array([Vector2(558.0, 593.0), Vector2(588.0, 606.0), Vector2(588.0, 640.0), Vector2(558.0, 628.0)])
	var right_face := PackedVector2Array([Vector2(588.0, 606.0), Vector2(616.0, 593.0), Vector2(616.0, 628.0), Vector2(588.0, 640.0)])
	var top_face := PackedVector2Array([Vector2(587.0, 580.0), Vector2(616.0, 593.0), Vector2(588.0, 606.0), Vector2(558.0, 593.0)])
	canvas.draw_polygon(left_face, PackedColorArray([_c(PARCHMENT, 0.37), _c(PARCHMENT, 0.42), _c(GOLD_DEEP, 0.34), _c(GOLD_DEEP, 0.31)]))
	canvas.draw_polygon(right_face, PackedColorArray([_c(TEAL_DEEP, 0.42), _c(TEAL_DEEP, 0.34), _c(TEAL_DEEP, 0.29), _c(TEAL_DEEP, 0.25)]))
	canvas.draw_polygon(top_face, PackedColorArray([_c(GOLD_HI, 0.52), _c(GOLD, 0.46), _c(GOLD_DEEP, 0.37), _c(GOLD, 0.43)]))
	var edge := _c(GOLD_HI, 0.55)
	canvas.draw_polyline(PackedVector2Array([Vector2(587.0, 580.0), Vector2(616.0, 593.0), Vector2(588.0, 606.0), Vector2(558.0, 593.0), Vector2(587.0, 580.0)]), edge, 1.5, true)
	canvas.draw_line(Vector2(588.0, 606.0), Vector2(588.0, 640.0), _c(GOLD_HI, 0.42), 1.3, true)
	canvas.draw_line(Vector2(558.0, 593.0), Vector2(558.0, 628.0), _c(GOLD_HI, 0.35), 1.2, true)
	canvas.draw_line(Vector2(616.0, 593.0), Vector2(616.0, 628.0), _c(GOLD_HI, 0.33), 1.2, true)
	var pip := _c(Color(0.20, 0.13, 0.09), 0.70)
	canvas.draw_circle(Vector2(587.0, 593.0), 3.2, pip)
	for p in [Vector2(570.0, 611.0), Vector2(577.0, 620.0)]:
		canvas.draw_circle(p, 2.7, pip)
	for p in [Vector2(598.0, 612.0), Vector2(604.0, 619.0), Vector2(600.0, 628.0)]:
		canvas.draw_circle(p, 2.5, pip)
