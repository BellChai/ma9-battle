extends Label
## Floating combat text used for damage, shields and short status messages.

static func pop(host: Node2D, feet: Vector2, amount: int) -> void:
	pop_ex(host, feet, "-%d" % amount, Color("ff997a"), 36 if amount >= 1000 else 26)

static func pop_ex(host: Node2D, feet: Vector2, text: String, color: Color = Color("ff997a"), font_size: int = 26, offset: Vector2 = Vector2.ZERO) -> void:
	var label := Label.new()
	label.name = "DamageNumber"
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(220, 52)
	label.position = feet - Vector2(110, 112) + offset
	label.pivot_offset = label.size * 0.5
	label.z_index = 30
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("281625"))
	label.add_theme_constant_override("outline_size", 6)
	host.add_child(label)
	var jump := label.create_tween()
	jump.tween_property(label, "position:y", maxf(4.0, label.position.y - 38.0), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	jump.parallel().tween_property(label, "scale", Vector2.ONE, 0.24).from(Vector2(1.4, 1.4))
	jump.tween_property(label, "position:y", label.position.y - 24.0, 0.16)
	jump.tween_interval(0.28)
	jump.tween_property(label, "modulate:a", 0.0, 0.3)
	jump.tween_callback(label.queue_free)