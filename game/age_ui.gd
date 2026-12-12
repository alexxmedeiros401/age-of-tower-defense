## Shared campaign presentation. Gameplay decisions stay in the caller.
extends RefCounted

const EDGE_SHADE := """
shader_type canvas_item;
void fragment() {
	vec2 edge = abs(UV * 2.0 - 1.0);
	float shade = smoothstep(0.55, 1.09, edge.y) * 0.52 + smoothstep(0.80, 1.35, length(edge)) * 0.24;
	COLOR = vec4(0.015, 0.035, 0.085, shade);
}
"""
const GLOSS := """
shader_type canvas_item;
uniform vec2 extent;
uniform float radius;
void fragment() {
	vec2 d = abs((UV - 0.5) * extent) - extent * 0.5 + radius;
	float dist = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;
	float mask = 1.0 - smoothstep(-6.5, -5.0, dist);
	float shine = smoothstep(-18.0, -8.0, dist) * (1.0 - UV.y);
	float fade = 1.0 - smoothstep(0.34, 0.52, UV.y);
	float shadow = smoothstep(0.68, 1.0, UV.y);
	COLOR = vec4(mix(vec3(0.72, 1.0, 0.97), vec3(0.01, 0.04, 0.15), shadow),
		mask * (0.16 * fade + 0.38 * shine + 0.30 * shadow));
}
"""
const INK := Color("#101c33")
const GOLD := Color("#ffca58")
const BRASS := Color("#d99534")
const AQUA := Color("#53f8d7")


static func portrait(texture: Texture2D, width: int) -> TextureRect:
	var art := TextureRect.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(width, width)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.texture = texture
	return art


static func frame(fill := INK, border := BRASS, radius := 22, width := 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0.01, 0.025, 0.08, 0.5)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0, 4)
	box.set_content_margin_all(8)
	return box


static func style_card(button: Button) -> void:
	button.add_theme_stylebox_override("normal", frame())
	button.add_theme_stylebox_override("hover", frame(Color("#223659"), GOLD))
	button.add_theme_stylebox_override("pressed", frame(Color("#09334a"), AQUA))
	button.add_theme_stylebox_override("focus", frame(Color.TRANSPARENT, AQUA, 22, 2))
	button.add_theme_stylebox_override("disabled", frame(INK, Color("#957244"), 22, 2))


static func tower_card(b: Button, texture: Texture2D, title: Label, cost: Label) -> void:
	style_card(b)
	b.custom_minimum_size.y = 105
	var art := portrait(texture, 1)
	b.resized.connect(_fit_card.bind(b, art, title, cost))
	b.add_child(art)
	title.position = Vector2(105, 15)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(title)
	cost.position = Vector2(106, 54)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cost)
	b.set_meta("price", cost)


static func _fit_card(b: Button, art: TextureRect, title: Label, cost: Label) -> void:
	var diameter := minf(94.0, b.size.y - 8.0)
	art.size = Vector2.ONE * diameter
	art.position = Vector2(51.0 - diameter * 0.5, (b.size.y - diameter) * 0.5)
	title.position.y = b.size.y * 0.5 - 34
	cost.position.y = b.size.y * 0.5 + 2


static func price(b: Button, unlocked: bool, next: bool, cost: int) -> void:
	var label: Label = b.get_meta("price")
	label.text = "%d gold" % cost if unlocked else ("Unlock · %d Scrap" % cost if next else "Locked")
	label.add_theme_color_override("font_color", GOLD if unlocked else Color("#b6d2ed"))
	b.self_modulate = Color.WHITE if unlocked else Color(0.74, 0.8, 0.92)


static func gloss(button: Button, radius: float) -> void:
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = GLOSS
	material.set_shader_parameter("extent", button.custom_minimum_size)
	material.set_shader_parameter("radius", radius)
	overlay.material = material
	button.add_child(overlay)


static func nav(b: Button, art: TextureRect, caption: Label, badge: bool) -> void:
	style_card(b)
	b.custom_minimum_size = Vector2(183, 158)
	gloss(b, 22.0)
	art.size = Vector2(110, 110)
	art.position = Vector2(36, 5)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(art)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, 109)
	caption.size = Vector2(183, 40)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(caption)
	if badge:
		var alert := TextureRect.new()
		alert.texture = load("res://assets/ui/mm_badge.png")
		alert.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		alert.position = Vector2(140, -8)
		alert.size = Vector2(50, 50)
		alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(alert)
