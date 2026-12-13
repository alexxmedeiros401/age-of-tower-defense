## Palette, road relief and soft ground shadows for the hand-painted battlefields.
## Cache the static field on entry. Only cleared landmarks trigger an update.
extends RefCounted

enum { WILD, DECK, CIRCUIT }
# Dirt lanes show paired wheel marks. Paving, snow and technical floors keep their own finish.
const DIRT_THEMES := [
	"meadow", "volcano", "delta", "desert", "canyon", "highland", "forge",
	"bog", "olive", "farmland", "darkwood", "jungle", "satellite",
]

# Ground wash, road stain, exposed strata, cap, lichen or signal paint, construction.
const PALETTES := {
	"meadow": ["bacfac", "ffb34d", "635156", "94ac4c", "f3d055", WILD],
	"snow": ["c1d6f8", "388fec", "516790", "eafdff", "81ecff", WILD],
	"volcano": ["ead4cd", "dd8e53", "3a2633", "71413c", "ff8330", WILD],
	"delta": ["bcccae", "ffc07c", "865943", "b0b960", "f8d984", WILD],
	"desert": ["ebd8bf", "bc7748", "a45437", "eab278", "ffe096", WILD],
	"canyon": ["e5c9b4", "f2bd7c", "873934", "e3824d", "f9ce8d", WILD],
	"highland": ["bdc8bf", "edbf88", "5e5052", "86984f", "d8a6ed", WILD],
	"forge": ["dbd4d4", "e2a269", "48383d", "73473c", "fc9336", WILD],
	"bog": ["cadcd1", "ffb063", "50404a", "869547", "d5ec67", WILD],
	"olive": ["c3c6a9", "edb877", "90675f", "c3b970", "ffe49a", WILD],
	"coast": ["c6d6cf", "f6cf93", "796567", "f0d4a2", "84c38b", WILD],
	"acropolis": ["d5d0ca", "b48766", "927568", "efd3a9", "e2b550", WILD],
	"farmland": ["bacdae", "f4b579", "7f5745", "9eb651", "ffda74", WILD],
	"castle": ["c0ccbc", "e7c39d", "514b59", "85994d", "e8b360", WILD],
	"darkwood": ["c5d9dc", "f89a5d", "3e3449", "507356", "b19cfa", WILD],
	"harbor": ["b9ced1", "cb935e", "81594c", "dfbc83", "68bca4", WILD],
	"fortress": ["c4cfba", "e2a96d", "79594c", "929d55", "f8ca6a", WILD],
	"jungle": ["bad0c2", "e4a561", "594345", "65a249", "ff8b4a", WILD],
	"railyard": ["c9c5c2", "daa773", "422e30", "997961", "ffc864", DECK],
	"factory": ["d1d3d6", "dda677", "3e3037", "87564b", "ff9b34", DECK],
	"smog": ["ced5d8", "ffc47c", "393442", "846a5b", "efae42", DECK],
	"suburb": ["c4d6bd", "6581a3", "655158", "8dba5b", "ffdd85", WILD],
	"military": ["d1d5c2", "474d5a", "39333b", "7f825c", "ffca4a", DECK],
	"metro": ["c6cfea", "674951", "38374a", "73778a", "f6b847", DECK],
	"neon": ["b4ceec", "26e9ff", "21133d", "383064", "fa4fc3", CIRCUIT],
	"satellite": ["dacec9", "f8c285", "7a4346", "d99561", "ffdd99", WILD],
	"lab": ["b8cde1", "45587b", "32455d", "abbfd6", "3ad7ff", DECK],
	"server": ["adc1df", "5bf5ff", "1c2038", "3b516f", "88afff", CIRCUIT],
	"cooling": ["b1cde2", "4c92bb", "2a405c", "75a7bb", "7efbff", DECK],
	"core": ["b6bfd0", "39eafb", "191127", "39304e", "1ce1ed", CIRCUIT],
}

const Rim := preload("res://game/terrain_rim.gd")
var apron: ArrayMesh

const FIELD := Rect2(-21, -18, 42, 36)
const DENSITY := 9
const WIDTH := int(FIELD.size.x) * DENSITY
const HEIGHT := int(FIELD.size.y) * DENSITY
var _pixels := PackedByteArray()
var _light_dir := Vector2.ZERO
var _footprints: ImageTexture

func build(ground_map: Dictionary, map_id: String, rect: Rect2, paths: Array, roots: Array, sun: DirectionalLight3D, bank_gap: Callable, marks: Dictionary = {}) -> ShaderMaterial:
	var pal: Array = PALETTES.get(ground_map.get("theme"), PALETTES.meadow)
	var mat := ShaderMaterial.new()
	var base := "res://assets/textures/ground_%s" % map_id
	if Packs.has(base + "_water.png"):
		mat.shader = preload("res://game/shaders/ground_water.gdshader")
		mat.set_shader_parameter("water_mask", load(base + "_water.png"))
	elif Packs.has(base + "_lava.png"):
		mat.shader = preload("res://game/shaders/ground_lava.gdshader")
		mat.set_shader_parameter("lava_mask", load(base + "_lava.png"))
		mat.set_shader_parameter("glow", 1.3)
	else:
		mat.shader = preload("res://game/shaders/ground.gdshader")
	mat.set_shader_parameter("ground", load(base + ".png"))
	mat.set_shader_parameter("paint_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	mat.set_shader_parameter("field_rect", Vector4(FIELD.position.x, FIELD.position.y, FIELD.size.x, FIELD.size.y))
	mat.set_shader_parameter("ground_grade", Color(pal[0]))
	mat.set_shader_parameter("road_pigment", Color(pal[1]))
	mat.set_shader_parameter("engineered", pal[5] != WILD)
	mat.set_shader_parameter("electric", pal[5] == CIRCUIT)
	mat.set_shader_parameter("frozen", ground_map.get("theme") == "snow")
	mat.set_shader_parameter("earthen", Progress.gfx_level() != 2 and ground_map.get("theme") in DIRT_THEMES)
	_pixels.resize(WIDTH * HEIGHT * 3)
	var span := float(ground_map.get("path_width", 1.7))
	for route in paths:
		# The simulation has already removed tunnel interiors and jumps between rifts.
		for leg in route.legs:
			for i in range(1, leg.size()):
				_road(leg[i - 1], leg[i], span)
	var ray := -sun.basis.z
	_light_dir = Vector2(ray.x, ray.z) / maxf(0.1, -ray.y)
	for root in roots:
		if not marks.has(root):
			_trace(root, Transform3D.IDENTITY)
	apron = Rim.new().make(map_id, str(ground_map.get("theme", "meadow")), pal, Progress.gfx_level(), bank_gap, _pool, ground_map, _distance)
	paint_landmarks(marks)
	mat.set_shader_parameter("footprints", _footprints)
	return mat

# Project the landmark's bounds back onto the ground along the game camera.
# The orthographic angle is constant across zoom and viewport changes.
static func landmark(node: Node3D, center: Vector2, reach: float, pitch: float) -> Dictionary:
	var projected := Rect2(center, Vector2.ZERO)
	var slope := 1.0 / tan(deg_to_rad(pitch))
	for part in node.get_children():
		if part is MeshInstance3D and part.mesh != null and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			var box: AABB = node.transform * part.transform * part.mesh.get_aabb()
			projected = projected.expand(Vector2(box.position.x, box.position.z - slope * box.end.y))
			projected = projected.expand(Vector2(box.end.x, box.end.z - slope * box.position.y))
	return {"center": center, "reach": reach, "projected": projected}


static func covers_unit(mark: Dictionary, p: Vector2, radius: float) -> bool:
	var bounds: Rect2 = mark.projected
	var nearest := p.clamp(bounds.position, bounds.end)
	return p.distance_squared_to(nearest) < radius * radius or p.distance_to(mark.center) < float(mark.reach) + radius


# Retain the original road and static shadows only on maps with removable
# scenery. One texture update per placement batch keeps nearby shadows intact.
func paint_landmarks(marks: Dictionary) -> void:
	var fixed := _pixels
	if not marks.is_empty():
		_pixels = fixed.duplicate()
		for node in marks:
			_trace(node, Transform3D.IDENTITY)
	var field := Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGB8, _pixels)
	_pixels = fixed
	if _footprints == null:
		_footprints = ImageTexture.create_from_image(field)
	else:
		_footprints.update(field)


func _texel(p: Vector2) -> Vector2:
	return (p - FIELD.position) * DENSITY - Vector2(0.5, 0.5)

# Read back the CPU distance ramp for decorative details. The ramp ends
# outside the verge, where the exact distance no longer matters.
func _distance(p: Vector2) -> float:
	var t := _texel(p).round()
	var ix := (clampi(int(t.y), 0, HEIGHT - 1) * WIDTH + clampi(int(t.x), 0, WIDTH - 1)) * 3
	return 1.0 - _pixels[ix] / 255.0

# Each segment contributes a short distance ramp. Max gives a clean join at forks.
func _road(a: Vector2, b: Vector2, width: float) -> void:
	a = _texel(a)
	b = _texel(b)
	var radius := width * DENSITY
	var lo := (a.min(b) - Vector2.ONE * radius).floor().max(Vector2.ZERO)
	var hi := (a.max(b) + Vector2.ONE * radius).ceil().min(Vector2(WIDTH, HEIGHT))
	var step := b - a
	var inv := 1.0 / maxf(0.0001, step.length_squared())
	for y in range(int(lo.y), int(hi.y)):
		var j := (y * WIDTH + int(lo.x)) * 3
		for x in range(int(lo.x), int(hi.x)):
			var p := Vector2(x, y) - a
			var d := (p - step * clampf(p.dot(step) * inv, 0.0, 1.0)).length()
			_pixels[j] = maxi(_pixels[j], roundi(255.0 * (1.0 - d / radius)))
			j += 3

func _trace(node: Node, parent: Transform3D) -> void:
	if not node is Node3D or not node.visible:
		return
	var tr: Transform3D = parent * node.transform
	if node is GeometryInstance3D and node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		if node is MultiMeshInstance3D and node.multimesh != null:
			var mm: MultiMesh = node.multimesh
			var box := mm.mesh.get_aabb()
			for i in mm.instance_count:
				_contact(tr * mm.get_instance_transform(i) * box)
		elif node is MeshInstance3D and node.mesh != null:
			_contact(tr * node.mesh.get_aabb())
	for child in node.get_children():
		_trace(child, tr)

func _contact(box: AABB) -> void:
	if box.position.y > 0.45 or box.end.y < 0.18 or box.size.y < 0.16:
		return
	var pos := box.get_center()
	var p := Vector2(pos.x, pos.z)
	var r := clampf((box.size.x + box.size.z) * 0.28, 0.18, 2.1)
	var h := clampf(box.end.y, 0.0, 3.5)
	_pool(p, r + 0.30, 1, minf(1.0, h))
	if h > 0.65:
		_pool(p + _light_dir * (h * 0.38), r * 1.15 + 0.46, 2, minf(1.0, h * 0.62))

func _pool(p: Vector2, radius: float, channel: int, weight: float) -> void:
	p = _texel(p)
	radius *= DENSITY
	var inv := 1.0 / (radius * radius)
	var x0 := maxi(0, floori(p.x - radius))
	var x1 := mini(WIDTH, ceili(p.x + radius))
	for y in range(maxi(0, floori(p.y - radius)), mini(HEIGHT, ceili(p.y + radius))):
		var j := (y * WIDTH + x0) * 3 + channel
		var dy := (p.y - y) * (p.y - y)
		for x in range(x0, x1):
			var d := maxf(0.0, 1.0 - (dy + (p.x - x) * (p.x - x)) * inv)
			_pixels[j] = maxi(_pixels[j], roundi(255.0 * d * d * weight))
			j += 3
