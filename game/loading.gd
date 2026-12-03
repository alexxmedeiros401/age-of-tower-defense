## The loading screen on builds that ship their art as packs (see game/packs.gd). It is on screen every time the
## game changes map or goes Home: it drops the packs the next scene doesn't need, fetches the ones it does with a
## progress bar, then opens the game scene.
##
## Two looks, one layout (logo or map card on top; step, bar, numbers and a tip at the bottom):
##   Home    the key art of the time portal with the logo. The very first time it also says "STEP 2 OF 2",
##           because it carries on from the web page's own loading screen (tools/web/shell.html), which looks the same.
##   A map   that map's picture, its age, name and briefing line.
## Tips come from data/tips.json (the web page shows the same ones).
##
## Test captures:  godot --path . res://game/loading.tscn -- --shoot-loading[=<map id>] [--loading-first]
extends Control

const GAME_SCENE := "res://main.tscn"
const FONT := preload("res://assets/fonts/LilitaOne.woff2")
const KEYART := "res://assets/ui/loading_keyart.jpg"
const LOGO := "res://assets/ui/mm_logo.png"
const C_BG := Color(0.035, 0.05, 0.1)
const C_TEXT := Color(0.94, 0.97, 1.0)
const C_ACCENT := Color(0.45, 0.9, 1.0)
const C_GOLD := Color(0.85, 0.65, 0.19)
const C_TIP := Color(1.0, 0.91, 0.66)
const TIP_SECONDS := 6.0

## A soft blur for the map picture behind everything (it is a small picture stretched over the whole screen).
const BLUR := "shader_type canvas_item;
uniform float spread = 3.0;
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * spread;
	vec4 c = vec4(0.0);
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			c += texture(TEXTURE, UV + vec2(float(x), float(y)) * px);
		}
	}
	COLOR = c / 25.0;
}"

static var _seen := false          # this screen has been up before in this run (so it isn't step 2 of the first launch)

var _need: Array = []
var _bar: ProgressBar
var _step: Label
var _pct: Label
var _tip: RichTextLabel
var _note: Label
var _retry: Button
var _tips: Array = []
var _tip_at := 0
var _busy := false
var _fetching := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--shoot-loading"):
			_shoot(str(a).trim_prefix("--shoot-loading").trim_prefix("="))
			return
	await get_tree().process_frame            # the scene we came from is gone now: its art can be dropped
	_run()


func _run() -> void:
	_busy = true
	if not await Packs.boot():
		_fail()
		return
	var map_id := Packs.target_map()
	_need = Packs.for_map(map_id, Packs.target_hero())
	Packs.release_except(_need)
	var todo := Packs.missing(_need)
	_fetching = not todo.is_empty()
	_build(map_id)
	if _fetching:
		print("Packs: %s needs %d pack(s), fetching %d (%.1f MB)" % [map_id, _need.size(), todo.size(), float(Packs.progress(todo)[1]) / 1048576.0])
	# two frames so this screen is on the glass before the web page lets go of its own, and before a scene load
	# with nothing to download holds the frame
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.aotdLoadingShown) window.aotdLoadingShown();", true)
	if not await Packs.ensure(_need):
		_fail()
		return
	_busy = false
	_seen = true
	if _bar != null:
		_bar.value = 100.0
	get_tree().change_scene_to_file(GAME_SCENE)


func _process(_dt: float) -> void:
	if _bar == null or not _busy or not _fetching or _need.is_empty():
		return
	var p := Packs.progress(_need)
	var frac := float(p[0]) / maxf(1.0, float(p[1]))
	_bar.value = lerpf(_bar.value, frac * 100.0, 0.25)
	_pct.text = "%d%%   -   %.0f of %.0f MB" % [int(frac * 100.0), float(p[0]) / 1048576.0, float(p[1]) / 1048576.0]


## Builds the screen for a trip to `map_id` (the map about to be played, or the one behind the Home screen).
func _build(map_id: String) -> void:
	if _bar != null:
		return
	var maps: Array = Defs.map_list()
	var meta := {}
	var nth := 0                               # this map's place in its age, from 1
	var in_age := 0                            # how many maps its age has
	for m in maps:
		if str(m.id) == map_id:
			meta = m
	for m in maps:
		if str(m.era) == str(meta.get("era", "")):
			in_age += 1
			if str(m.id) == map_id:
				nth = in_age
	var era := str(meta.get("era", "Stone Age"))
	var the_era := (era if era.begins_with("The ") else "the " + era).to_upper()
	var to_map := Progress.current_map != "" or _arg("--map=") != ""
	var thumb := "res://assets/ui/thumb_%s.jpg" % map_id

	# the picture behind everything
	var art := TextureRect.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if to_map and ResourceLoader.exists(thumb):
		art.texture = load(thumb)
		var sh := Shader.new()
		sh.code = BLUR
		var mat := ShaderMaterial.new()
		mat.shader = sh
		art.material = mat
	elif ResourceLoader.exists(KEYART):
		art.texture = load(KEYART)
	add_child(art)
	var shade := TextureRect.new()               # dark at the top and bottom, where the words go
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	var grad := Gradient.new()
	var dark := Color(0.024, 0.04, 0.094)
	grad.offsets = PackedFloat32Array([0.0, 0.34, 0.5, 0.78, 1.0])
	var mid := 0.5 if to_map else 0.15
	grad.colors = PackedColorArray([Color(dark, 0.86), Color(dark, mid + 0.04), Color(dark, mid), Color(dark, 0.82), Color(dark, 0.96)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	shade.texture = gt
	add_child(shade)

	# top: the logo (Home), or the map's card with its age above it
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 24
	top.alignment = BoxContainer.ALIGNMENT_BEGIN
	top.add_theme_constant_override("separation", 14)
	add_child(top)
	if to_map:
		top.add_child(_label("%s   -   MAP %d OF %d" % [era.to_upper(), maxi(1, nth), maxi(1, in_age)], 40, C_GOLD))
		if ResourceLoader.exists(thumb):
			var frame := PanelContainer.new()
			var fs := StyleBoxFlat.new()
			fs.bg_color = Color(0.06, 0.09, 0.18)
			fs.set_corner_radius_all(22)
			fs.set_border_width_all(6)
			fs.border_color = C_GOLD
			fs.set_content_margin_all(8)
			fs.shadow_color = Color(0, 0, 0, 0.55)
			fs.shadow_size = 18
			frame.add_theme_stylebox_override("panel", fs)
			frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var pic := TextureRect.new()
			pic.texture = load(thumb)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.custom_minimum_size = Vector2(660, 430)
			frame.add_child(pic)
			top.add_child(frame)
	else:
		var logo := TextureRect.new()
		logo.texture = load(LOGO)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(820, 300)
		top.add_child(logo)

	# bottom: what is happening, the bar, the numbers, a tip
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -40
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	if to_map:
		box.add_child(_label(str(meta.get("name", "")), 76, C_TEXT))
		var blurb := _label(str(meta.get("blurb", "")), 28, Color(0.78, 0.88, 1.0))
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		blurb.custom_minimum_size = Vector2(1300, 0)
		box.add_child(blurb)
	var what := "LOADING %s" % the_era
	if not _fetching:
		what = "GET READY" if to_map else "HEADING HOME"
	elif not _seen and not to_map:
		what = "STEP 2 OF 2   -   LOADING %s" % the_era
	_step = _label(what, 44, C_ACCENT)
	box.add_child(_step)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(820, 34)
	_bar.show_percentage = false
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.value = 0.0 if _fetching else 100.0
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.063, 0.1, 0.2)
	track.set_corner_radius_all(17)
	track.set_border_width_all(4)
	track.border_color = C_GOLD
	track.shadow_color = Color(0, 0, 0, 0.6)
	track.shadow_size = 4
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.27, 0.82, 0.96)
	fill.set_corner_radius_all(17)
	fill.set_border_width_all(4)
	fill.border_color = Color(0, 0, 0, 0)
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
	_pct = _label("", 26, C_TEXT)
	_pct.custom_minimum_size = Vector2(0, 34)
	box.add_child(_pct)
	_tip = RichTextLabel.new()
	_tip.bbcode_enabled = true
	_tip.fit_content = true
	_tip.scroll_active = false
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.custom_minimum_size = Vector2(1400, 76)
	_tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tip.add_theme_font_override("normal_font", FONT)
	_tip.add_theme_font_size_override("normal_font_size", 30)
	_tip.add_theme_color_override("default_color", C_TIP)
	_tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_tip.add_theme_constant_override("outline_size", 8)
	box.add_child(_tip)
	_note = _label("", 26, Color(1.0, 0.62, 0.45))
	_note.visible = false
	box.add_child(_note)
	_retry = Button.new()
	_retry.text = "TRY AGAIN"
	_retry.add_theme_font_override("font", FONT)
	_retry.add_theme_font_size_override("font_size", 30)
	_retry.custom_minimum_size = Vector2(280, 70)
	_retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_retry.visible = false
	_retry.pressed.connect(func():
		_retry.visible = false
		_note.visible = false
		_run())
	box.add_child(_retry)

	_tips = _load_tips()
	if not _tips.is_empty():
		_tip_at = randi() % _tips.size()
		_show_tip()
		var t := Timer.new()
		t.wait_time = TIP_SECONDS
		t.autostart = true
		t.timeout.connect(_show_tip)
		add_child(t)


func _load_tips() -> Array:
	var f := FileAccess.open("res://data/tips.json", FileAccess.READ)
	if f == null:
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed.get("tips", []) if parsed is Dictionary else []


func _show_tip() -> void:
	if _tips.is_empty() or _tip == null:
		return
	_tip.text = "[center][color=#ffb62e]TIP[/color]   %s[/center]" % str(_tips[_tip_at % _tips.size()])
	_tip_at += 1


func _fail() -> void:
	_busy = false
	_build(Packs.target_map())
	_note.text = Packs.error if Packs.error != "" else "Something went wrong loading the game."
	_note.visible = true
	_retry.visible = true
	_retry.grab_focus()
	if OS.has_feature("web"):                  # the web page's screen must not sit on top of the retry button
		JavaScriptBridge.eval("if (window.aotdLoadingShown) window.aotdLoadingShown();", true)


func _arg(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with(prefix):
			return str(a).trim_prefix(prefix)
	return ""


## A capture for looking at this screen without a web build: mid-download, on a map (--shoot-loading=<map id>) or
## Home (--shoot-loading), first launch with --loading-first.
func _shoot(map_id: String) -> void:
	_seen = not "--loading-first" in OS.get_cmdline_user_args()
	_fetching = not "--loading-ready" in OS.get_cmdline_user_args()
	Progress.current_map = map_id
	_build(map_id if map_id != "" else "mammoth_valley")
	if _fetching:
		_bar.value = 42.0
		_pct.text = "42%   -   16 of 38 MB"
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var name := "loading_%s%s.png" % [map_id if map_id != "" else "home", "" if _seen else "_first"]
	get_viewport().get_texture().get_image().save_png("user://" + name)
	print("SHOT ", ProjectSettings.globalize_path("user://" + name))
	get_tree().quit()


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	return l
