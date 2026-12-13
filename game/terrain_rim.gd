## Low-relief scenery for the field and its outer edges. One vertex-painted surface
## for all terrain, vegetation and machinery, with no nodes to tick.
extends RefCounted

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _rng := RandomNumberGenerator.new()
var _rock: Color
var _cap: Color
var _trim: Color
var _quality: int
var _theme: String
var _leaf: Color

func make(map_id: String, theme: String, palette: Array, quality: int, bank_gap: Callable, shade: Callable, info: Dictionary, distance: Callable) -> ArrayMesh:
	_rock = Color(palette[2])
	_cap = Color(palette[3])
	_trim = Color(palette[4])
	_theme = theme
	_quality = quality
	_leaf = _cap.lerp(Color("507932"), 0.51)
	if theme in ["desert", "coast", "acropolis", "harbor"]:
		_leaf = Color("849d58")
	# Layout has its own sequence so dropping detail never relocates the large silhouettes.
	var scatter := RandomNumberGenerator.new()
	scatter.seed = ("shelf/" + map_id).hash()
	for side in [-1.0, 1.0]:
		var x := -20.0
		while x < 19.0:
			var w := scatter.randf_range(1.1, 2.45)
			var z: float = side * scatter.randf_range(12.92, 15.6)
			x += w
			var pos := Vector3(x, 0.0, z)
			x += w * scatter.randf_range(1.05, 2.85)
			if bank_gap.call(Vector2(pos.x, side * 11.1)) < w + 1.1:
				continue
			_rng.seed = hash(pos) ^ scatter.seed
			if palette[5] == 0:
				_bluff(pos, w, shade)
			else:
				_platform(pos, w, palette[5] == 2)
			shade.call(Vector2(pos.x, z), w * 1.36, 1, 0.94)
	if palette[5] == 0:
		_understory(info, ("ground/" + map_id).hash(), bank_gap, distance, shade)
	if _p.is_empty():
		return null
	var attrs := []
	attrs.resize(Mesh.ARRAY_MAX)
	attrs[Mesh.ARRAY_VERTEX] = _p
	attrs[Mesh.ARRAY_NORMAL] = _n
	attrs[Mesh.ARRAY_COLOR] = _c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, attrs)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.93
	m.surface_set_material(0, mat)
	return m

func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	_p.append(a)
	_p.append(b)
	_p.append(c)
	for i in 3:
		_n.append(normal)
		_c.append(col)

func _wall(lo: PackedVector3Array, hi: PackedVector3Array, col: Color) -> void:
	for i in lo.size():
		var j := (i + 1) % lo.size()
		var shade := col.darkened(_rng.randf_range(0.01, 0.16))
		_tri(lo[i], lo[j], hi[i], shade)
		_tri(hi[i], lo[j], hi[j], shade.lightened(0.035))

func _bluff(mid: Vector3, w: float, shade: Callable) -> void:
	var frost := _theme == "snow"
	var hot := _theme in ["volcano", "forge"]
	var dry := _theme in ["desert", "canyon", "satellite"]
	var crag := frost or hot or dry
	var h := w * _rng.randf_range(0.24, 0.53)
	var d := w * _rng.randf_range(0.48, 0.78)
	var drift := _rng.randf_range(-0.28, 0.28)
	var stone := _rock.lerp(_cap, _rng.randf_range(0, 0.26))
	var grass := _cap.lerp(_leaf, _rng.randf_range(0.0, 0.36) if not crag else 0.0)
	_shelf(mid, w, d, h, drift, stone, grass)
	# Stagger broken ledges in overlapping masses, with rubble at the foot.
	var count := _rng.randi_range(2, 4)
	for i in count:
		var a := 0.53 + 2.39 * i / float(count - 1) + _rng.randf_range(-0.4, 0.4)
		var q := mid + Vector3(cos(a) * w, 0, sin(a) * d * signf(-mid.z)) * 0.84
		var r := w * _rng.randf_range(0.19, 0.52)
		var surface := stone.lightened(0.18) if i % 2 == 0 and not frost else grass
		_shelf(q, r, r * 0.78, h * _rng.randf_range(0.3, 0.83), drift, stone, surface)
		shade.call(Vector2(q.x, q.z), r * 1.37, 1, 0.86)
	if not crag:
		_rosette(mid + Vector3(0.0, h * 0.86, 0.0), _leaf, 0.92, true)
	for j in (12 if _quality == 0 else 7):
		var a := _rng.randf_range(0.0, TAU)
		var pt := mid + Vector3(cos(a) * w, 0, sin(a) * d) * _rng.randf_range(0.95, 1.33)
		var s := _rng.randf_range(0.085, 0.27)
		if j % 3 == 0:
			var base := Vector2(pt.x, pt.z)
			shade.call(base, 0.72, 1, 0.67)
			if not crag or _theme == "desert":
				_rosette(pt, _leaf, _rng.randf_range(0.69, 1.36), j == 0)
			elif hot or frost:
				for k in 3:
					var c := _trim.lerp(grass, 0.24 * k)
					_chip(pt + Vector3(0.15 * k, 0.0, 0.07 * k), s * 0.64, c, 3.4 - 0.7 * k)
				continue
		_chip(pt, s, stone.lightened(_rng.randf_range(0.04, 0.28)), 0.72)
		if _quality < 2 and j % 2 == 0:
			_chip(pt + Vector3(s * 1.3, 0.0, 0.12), s * 0.52, grass, 0.79)

func _shelf(mid: Vector3, w: float, d: float, h: float, yaw: float, stone: Color, cap: Color) -> void:
	var foot := PackedVector3Array()
	var neck := PackedVector3Array()
	var lip := PackedVector3Array()
	var crown := PackedVector3Array()
	var count := 10 if w > 1.1 and _quality < 2 else 6
	var tilt := _rng.randf_range(-0.3, 0.3)
	var offset := Vector3(w * 0.15, 0, -d * 0.09)
	for k in count:
		var a := TAU * (k + _rng.randf_range(-0.27, 0.27)) / count
		var r := Vector3(cos(a) * w, 0, sin(a) * d).rotated(Vector3.UP, yaw)
		r *= _rng.randf_range(0.81, 1.08)
		var high := h * (_rng.randf_range(0.69, 0.94) + tilt * cos(a))
		foot.append(mid + r + Vector3.DOWN * 0.08)
		neck.append(mid + r * 0.83 + Vector3.UP * (high * 0.61))
		lip.append(mid + r * 0.86 + Vector3.UP * (high * 0.87))
		crown.append(mid + r * 0.72 + offset + Vector3.UP * high)
	_wall(foot, neck, stone.darkened(0.16))
	_wall(neck, lip, stone.lightened(0.09))
	_wall(lip, crown, stone.lerp(cap, 0.73))
	var top := mid + offset + Vector3.UP * h
	for i in count:
		_tri(top, crown[i], crown[(i + 1) % count], cap.darkened(_rng.randf_range(0.0, 0.09)))

func _rosette(pt: Vector3, leaf: Color, size: float, bloom: bool) -> void:
	var n := 9 if _quality == 0 else 5
	var length := size * (1.27 if _theme in ["jungle", "bog"] else 1.0)
	for k in n:
		var a := TAU * k / n + _rng.randf_range(-0.22, 0.22)
		var dir := Vector3(cos(a), 0, sin(a))
		var mid := pt + (dir * 0.17 + Vector3.UP * 0.33) * length
		var tip := pt + (dir * _rng.randf_range(0.33, 0.65) + Vector3.UP * _rng.randf_range(0.22, 0.66)) * length
		var edge := Vector3.UP.cross(dir) * size * _rng.randf_range(0.05, 0.12)
		var back := mid + Vector3.UP * 0.065 * size
		var shade := leaf.darkened(_rng.randf_range(0.0, 0.31))
		_tri(pt, mid + edge, back, shade.darkened(0.13))
		_tri(pt, back, mid - edge, shade)
		_tri(mid + edge, tip, back, shade)
		_tri(back, tip, mid - edge, shade.lightened(0.09))
	if bloom and _quality < 2:
		_chip(pt, 0.13 * length, leaf, 3.46)
		var flower := pt + Vector3(0.018, 0.42, 0.025) * length
		for k in 5:
			var a := 1.25664 * k
			_chip(flower + Vector3(cos(a), 0, sin(a)) * 0.073 * length, 0.095 * length, _trim, 1.2)
		_chip(flower, 0.078 * length, Color("ffeab5"), 1.96)

func _chip(center: Vector3, s: float, col: Color, height: float) -> void:
	var right := Vector3.RIGHT * s
	var back := Vector3.BACK * s * 0.69
	var peak := center + Vector3(0.14, height, 0.2) * s
	_tri(peak, center + right, center + back, col)
	_tri(peak, center + back, center - right, col)
	_tri(peak, center - right, center - back, col)
	_tri(peak, center - back, center + right, col)

func _panel(center: Vector3, width: float, depth: float, height: float, col: Color) -> void:
	var right := Vector3.RIGHT * width
	var back := Vector3.BACK * depth
	var lo := PackedVector3Array([center - right - back, center + right - back, center + right + back, center - right + back])
	var hi := lo.duplicate()
	for k in 4:
		hi[k] += Vector3.UP * height
	_wall(lo, hi, col.darkened(0.21))
	_tri(hi[0], hi[1], hi[2], col)
	_tri(hi[2], hi[3], hi[0], col)

func _platform(mid: Vector3, w: float, circuit: bool) -> void:
	var h := _rng.randf_range(0.22, 0.52)
	var d := _rng.randf_range(0.75, 1.17)
	var kind := _rng.randi_range(0, 3)
	var edge := _cap.lerp(_rock, 0.24)
	var signal_col := _trim.lightened(0.13) if circuit else _trim
	var well := _rock.darkened(0.41)
	_panel(mid, w, d, h, _rock)
	var lid := mid + Vector3.UP * h
	_panel(lid, w - 0.08, d - 0.08, 0.095, edge)
	lid.y += 0.095
	var spacing := w * 0.71
	_panel(lid, spacing, d * 0.65, 0.03, well)
	lid.y += 0.03
	match kind:
		0: # Bank of cooling fins
			var ribs := int(w * 4.0)
			for i in ribs:
				var dx := (float(i) / float(ribs - 1) - 0.5) * spacing * 1.73
				_panel(lid + Vector3(dx, 0, 0), 0.051, d * 0.63, 0.09, _cap)
		1: # Power couplers
			for row in [-1.0, 0.0, 1.0]:
				var line := lid + Vector3(0, 0.18, row * d * 0.42)
				_conduit(line, w * 0.96, 0.146, signal_col if row == 0 else _cap.lightened(0.19))
				for end in [-1.0, 1.0]:
					_conduit(line + Vector3(end * spacing, 0, 0), 0.092, 0.195, _rock)
			for end in [-1.0, 1.0]:
				_panel(lid + Vector3(end * spacing, -0.04, 0), 0.12, d * 0.64, 0.18, _rock)
		2: # Paired access panels
			for end in [-1.0, 1.0]:
				var plate := lid + Vector3(end * spacing * 0.49, 0, 0)
				_panel(plate, spacing * 0.46, d * 0.57, 0.051, _cap)
				_panel(plate + Vector3(-end * spacing * 0.26, 0.051, 0.0), 0.064, 0.22, 0.045, _rock)
				_panel(plate + Vector3(end * spacing * 0.3, 0.052, 0.0), 0.048, d * 0.51, 0.014, signal_col)
		_: # Exhaust turbines
			var n := 2 if w > 1.57 else 1
			for i in n:
				var pos := lid + Vector3(spacing * float(i * 2 - n + 1) * 0.53, 0, 0)
				_fan(pos, minf(spacing * 0.915 / n, d * 0.61), well)
	if kind != 1:
		for end in [-1.0, 1.0]:
			var bar := lid + Vector3(w * 0.826 * end, -0.03, 0)
			_panel(bar, 0.072, d * 0.64, 0.048, well)
			_panel(bar + Vector3.UP * 0.048, 0.046, d * 0.47, 0.03, signal_col)
	if _quality < 2:
		var foot := mid + Vector3(0, 0, -signf(mid.z) * (d + 0.18))
		_panel(foot, w * 0.9, 0.23, 0.1, well)
		for i in 5:
			_panel(foot + Vector3(0.35 * w * (i - 2), 0.1, 0), w * 0.148, 0.14, 0.06, _cap if i != 1 else signal_col)

func _conduit(pos: Vector3, extent: float, r: float, col: Color) -> void:
	var dx := Vector3.RIGHT * extent
	for i in 8:
		var ray := Vector3(0, cos(i * PI / 4), sin(i * PI / 4))
		var next := Vector3(0, cos((i + 1) * PI / 4), sin((i + 1) * PI / 4))
		var a := pos + r * ray
		var b := pos + r * next
		_tri(a - dx, a + dx, b - dx, col)
		_tri(b - dx, a + dx, b + dx, col)
		_tri(pos + dx, b + dx, a + dx, col.darkened(0.21))
		_tri(pos - dx, a - dx, b - dx, col.darkened(0.21))

func _fan(pt: Vector3, radius: float, well: Color) -> void:
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	var step := TAU / 16.0
	for i in 16:
		var dir := Vector3(cos(i * step), 0, sin(i * step))
		var a := pt + dir * radius
		var b := pt + dir * radius * 0.89 + Vector3.UP * 0.092
		outer.append(a)
		inner.append(b)
		if i % 2 == 0:
			var edge := pt + dir.rotated(Vector3.UP, -step * 1.31) * radius * 0.69
			_tri(pt + Vector3.UP * 0.069, pt + dir * radius * 0.87 + Vector3.UP * 0.03, edge + Vector3.UP * 0.076, _cap)
	_wall(outer, inner, _cap.lightened(0.15))
	_panel(pt, radius * 0.19, radius * 0.19, 0.108, well)
	_panel(pt + Vector3.UP * 0.108, radius * 0.12, radius * 0.12, 0.029, _trim)

# Tiny details share the rim's single material. They have no collision or node
# and are short enough for a platform to cover, even at the edge of a build.
func _understory(info: Dictionary, seed_id: int, gap: Callable, distance: Callable, shade: Callable) -> void:
	var flora := _theme in ["meadow", "delta", "highland", "olive", "castle", "darkwood", "farmland", "bog", "jungle", "fortress", "coast", "harbor", "suburb"]
	var ice := _theme == "snow"
	var cinder := _theme in ["volcano", "forge"]
	var verdant := _theme in ["meadow", "highland", "castle", "fortress"]
	var mixed := _theme in ["olive", "coast", "harbor", "suburb"]
	var bounds: Array = info.bounds
	var hw := float(info.get("path_width", 1.7)) * 0.5
	var thickets := 355 if verdant else (225 if flora else 218)
	var scatter := RandomNumberGenerator.new()
	scatter.seed = seed_id
	# Dry pigments for the low grass, separate from the much darker canopy.
	var leaf := Color("64a231") if verdant else _leaf
	var sunlit := Color("b6ca40") if verdant else leaf.lightened(0.27)
	if _theme in ["jungle", "delta", "bog"]:
		leaf = Color("399147")
		sunlit = Color("93c657")
	if _theme == "darkwood":
		leaf = Color("336a55")
		sunlit = Color("75a673")
	if mixed:
		leaf = Color("779456")
		sunlit = Color("bfbd71")
	if _quality > 0:
		thickets = roundi(thickets * (0.78 if _quality == 1 else 0.44))
	var flowers := [Color("fff3cd"), _trim.lightened(0.12), Color("ef9b42")]
	if _theme in ["highland", "darkwood"]:
		flowers = [Color("b3bdf4"), _trim, Color("efccd3")]
	for i in thickets:
		var pt := Vector2(scatter.randf_range(bounds[0] - 1.0, bounds[2] + 1.0),
				scatter.randf_range(bounds[1] - 0.8, bounds[3] + 0.8))
		var g: float = hw * (2.0 * float(distance.call(pt)) - 1.0)
		if g < 0.16 or gap.call(pt) < 0.25:
			continue
		var clear := true
		for bl in info.get("blockers", []):
			if pt.distance_squared_to(Vector2(bl[0], bl[1])) < pow(float(bl[2]) + 0.18, 2):
				clear = false
				break
		if not clear:
			continue
		_rng.seed = hash(pt) ^ scatter.seed
		var center := Vector3(pt.x, 0.007, pt.y)
		var s := _rng.randf_range(0.64, 1.31) * (0.7 if mixed else 1.0)
		var verge := g < 0.46
		# Warm exposed roots and pebbles along the wheel ruts. Fewer marks in
		# the middle of snowfields and deserts. Keep the lane itself untouched.
		if not flora or verge or _rng.randf() < 0.21:
			if not verge and not flora and _rng.randf() < 0.51:
				continue
			var sand := _rock.lerp(_cap, 0.33).lightened(0.11)
			if flora:
				sand = Color("b8aa7b") if verge else leaf.lerp(_rock, 0.59)
			if ice:
				sand = Color("b8d9f3")
			if cinder:
				sand = Color("87483e") if _rng.randf() < 0.13 else Color("483435")
			for k in 3:
				var size := (0.113 - 0.028 * k) * s
				var chip := center + Vector3(_rng.randf_range(-0.12, 0.13), 0, _rng.randf_range(-0.09, 0.08))
				_chip(chip, size, sand.lightened(0.079 * k), 0.47)
			shade.call(pt, 0.34 * s, 1, 0.65)
			continue
		var clump := _rng.randi_range(3, 6) if _quality < 2 else 2
		var bloom := _rng.randf() < (0.14 if mixed else 0.23)
		var petal: Color = flowers[_rng.randi() % 3]
		var tone := _rng.randf_range(0.04, 0.42)
		shade.call(pt, s * 0.43, 1, 0.83)
		for j in clump:
			var a := TAU * j / clump
			var origin := center + Vector3(cos(a), 0, sin(a)) * s * _rng.randf_range(0.015, minf(0.31, g * 0.55))
			for k in 3:
				var angle := a + _rng.randf_range(-1.83, 1.83)
				var dir := Vector3(cos(angle), 0, sin(angle))
				var wing := dir.cross(Vector3.UP) * (0.034 * s)
				var tip := origin + dir * s * _rng.randf_range(0.075, 0.177) + Vector3.UP * s * _rng.randf_range(0.036, 0.104)
				var ridge := origin.lerp(tip, 0.46) + Vector3.UP * (0.039 * s)
				var hue := leaf.lerp(sunlit, tone + 0.19 * k)
				_tri(origin - wing, tip, ridge, hue.lightened(0.07))
				_tri(origin + wing, ridge, tip, hue.darkened(0.12))
			if bloom and j < 3:
				var radius := s * _rng.randf_range(0.043, 0.079)
				_chip(origin, 0.031 * s, leaf, 3.1)
				var bud := origin + Vector3.UP * (0.082 * s)
				_chip(bud, radius, petal, 0.54)
				_chip(bud + Vector3.UP * (radius * 0.32), radius * 0.39, Color("ffcc36"), 0.57)
