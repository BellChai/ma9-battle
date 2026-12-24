extends RefCounted
## View helpers for relationship arrows.  This file receives plain points and
## colors; it never reads CombatRelations or battle state.  Another renderer
## (or no arrows at all) can reuse the same relation registry.


static func _up_normal(dir: Vector2) -> Vector2:
	var n := Vector2(-dir.y, dir.x)
	if n.y > 0.0001:
		n = -n
	elif absf(n.y) <= 0.0001 and n.x > 0.0:
		n = -n
	return n


static func sample_curve(from_center: Vector2, to_center: Vector2, bend: float, start_trim: float = 28.0, end_trim: float = 36.0, segments: int = 28) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var delta := to_center - from_center
	var distance := delta.length()
	if distance < 1.0:
		points.append(from_center)
		points.append(to_center)
		return points
	var dir := delta / distance
	var trim_a := minf(start_trim, distance * 0.22)
	var trim_b := minf(end_trim, distance * 0.28)
	var a := from_center + dir * trim_a
	var b := to_center - dir * trim_b
	var control := (a + b) * 0.5 + _up_normal(dir) * bend
	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var u := 1.0 - t
		points.append(u * u * a + 2.0 * u * t * control + t * t * b)
	return points


static func point_at(points: Array[Vector2], t: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	if points.size() == 1:
		return points[0]
	var scaled := clampf(t, 0.0, 1.0) * float(points.size() - 1)
	var i := mini(int(floor(scaled)), points.size() - 2)
	return points[i].lerp(points[i + 1], scaled - float(i))


static func distance_to_polyline(point: Vector2, points: Array[Vector2]) -> float:
	var best := INF
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var ab := b - a
		var len2 := ab.length_squared()
		var t := 0.0 if len2 <= 0.00001 else clampf((point - a).dot(ab) / len2, 0.0, 1.0)
		best = minf(best, point.distance_to(a.lerp(b, t)))
	return best


static func arrowhead_points(points: Array[Vector2], size: float = 12.0) -> PackedVector2Array:
	var result := PackedVector2Array()
	if points.size() < 2:
		return result
	var tip: Vector2 = points[points.size() - 1]
	var back: Vector2 = points[points.size() - 3] if points.size() >= 3 else points[points.size() - 2]
	var dir := (tip - back).normalized()
	if dir.length_squared() < 0.01:
		return result
	var normal := Vector2(-dir.y, dir.x)
	var base := tip - dir * size
	result.append(tip)
	result.append(base + normal * size * 0.52)
	result.append(base - dir * size * 0.22)
	result.append(base - normal * size * 0.52)
	return result


static func draw_dashed(canvas: CanvasItem, points: Array[Vector2], color: Color, width: float = 3.0, dash: float = 10.0, gap: float = 7.0) -> void:
	var draw_on := true
	var left := dash
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var seg_len := a.distance_to(b)
		if seg_len <= 0.00001:
			continue
		var travelled := 0.0
		while seg_len - travelled > 0.001:
			var step := minf(left, seg_len - travelled)
			if draw_on:
				canvas.draw_line(a.lerp(b, travelled / seg_len), a.lerp(b, (travelled + step) / seg_len), color, width, true)
			travelled += step
			left -= step
			if left <= 0.0001:
				draw_on = not draw_on
				left = dash if draw_on else gap


static func draw_arrow(canvas: CanvasItem, points: Array[Vector2], color_start: Color, color_end: Color, width: float = 3.2, alpha: float = 1.0, dashed: bool = false, arrow_size: float = 12.0) -> void:
	if points.size() < 2:
		return
	if dashed:
		var dashed_col := Color(color_end.r, color_end.g, color_end.b, alpha * 0.8)
		draw_dashed(canvas, points, dashed_col, width, 9.0, 7.0)
	else:
		var glow_colors := PackedColorArray()
		for i in range(points.size()):
			var t := float(i) / float(maxi(points.size() - 1, 1))
			var base := color_start.lerp(color_end, t)
			glow_colors.append(Color(base.r, base.g, base.b, 0.20 * alpha))
		canvas.draw_polyline_colors(PackedVector2Array(points), glow_colors, width * 4.6, true)
		var colors := PackedColorArray()
		for i in range(points.size()):
			var t := float(i) / float(maxi(points.size() - 1, 1))
			var c := color_start.lerp(color_end, t)
			colors.append(Color(c.r, c.g, c.b, alpha))
		canvas.draw_polyline_colors(PackedVector2Array(points), colors, width, true)
		var shine := PackedColorArray()
		for i in range(points.size()):
			var t := float(i) / float(maxi(points.size() - 1, 1))
			var c := color_start.lerp(color_end, t)
			shine.append(Color(1.0, 1.0, 1.0, 0.28 * alpha * (0.4 + 0.6 * t)))
		canvas.draw_polyline_colors(PackedVector2Array(points), shine, width * 0.34, true)
	var head := arrowhead_points(points, arrow_size)
	if head.size() == 4:
		var head_color := Color(color_end.r, color_end.g, color_end.b, alpha)
		canvas.draw_colored_polygon(head, head_color)
		var outline := PackedVector2Array([head[0], head[1], head[2], head[3], head[0]])
		canvas.draw_polyline(outline, Color(1.0, 0.98, 0.88, alpha * 0.55), 1.2, true)
