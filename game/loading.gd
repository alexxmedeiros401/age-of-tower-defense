## The screen between maps on builds that ship their art as packs (see game/packs.gd): drops the packs the
## next map doesn't need, fetches the ones it does with a progress bar, then opens the game scene.
## When everything is already here it draws nothing and hands straight over.
extends Control

const GAME_SCENE := "res://main.tscn"
const FONT := preload("res://assets/fonts/LilitaOne.woff2")
const C_BG := Color(0.035, 0.05, 0.1)
const C_TEXT := Color(0.94, 0.97, 1.0)
const C_ACCENT := Color(0.45, 0.9, 1.0)

var _need: Array = []
var _bar: ProgressBar
var _pct: Label
var _note: Label
var _retry: Button
var _home: Button
var _busy := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	await get_tree().process_frame            # the scene we came from is gone now: its art can be dropped
	_run()


func _run() -> void:
	if _busy:
		return
	_busy = true
	_need.clear()
	if _bar != null:
		_bar.value = 0
		_pct.text = "Checking files..."
		_note.visible = false
		_retry.visible = false
		_home.visible = false
	if not Packs.booted:
		_build(Packs.target_map())
		_pct.text = "Checking files..."
	if not await Packs.boot():
		_fail()
		return
	var map_id := Packs.target_map()
	if Packs.home_only():
		# Home has no battle dependencies. The music can arrive after the menu.
		Packs.release_except([])
		get_tree().change_scene_to_file(GAME_SCENE)
		return
	var hero_id := Packs.target_hero()
	if Packs.split and (not Packs.index.maps.has(map_id) or not Packs.index.packs.has("hero_" + hero_id)):
		Packs.error = "This map or hero is missing from the build. Reopen the game in the Arcade."
		_fail()
		return
	var required := Packs.for_map(map_id, hero_id)
	Packs.release_except(required)
	_need = Packs.missing(required)
	if not _need.is_empty():
		print("Packs: %s needs %d pack(s), fetching %d (%.1f MB)" % [map_id, required.size(), _need.size(), float(Packs.progress(_need)[1]) / 1048576.0])
		_build(map_id)
	if not await Packs.ensure(required):
		_fail()
		return
	_busy = false
	get_tree().change_scene_to_file(GAME_SCENE)


func _process(_dt: float) -> void:
	if _bar == null or not _busy or _need.is_empty():
		return
	var p := Packs.progress(_need)
	var frac := minf(0.99, float(p[0]) / maxf(1.0, float(p[1])))
	_bar.value = frac * 100.0
	_pct.text = "%d%%   -   %.0f of %.0f MB" % [int(frac * 100.0), float(p[0]) / 1048576.0, float(p[1]) / 1048576.0]


func _build(map_id: String) -> void:
	if _bar != null:
		return
	var era := "Stone Age"
	var name := ""
	for m in Defs.map_list():
		if str(m.id) == map_id:
			era = str(m.era)
			name = str(m.name)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	add_child(box)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/mm_logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(700, 280)
	box.add_child(logo)
	box.add_child(_label("LOADING %s" % (era if era.begins_with("The ") else "the " + era).to_upper(), 46, C_ACCENT))
	if name != "":
		box.add_child(_label(name, 28, C_TEXT))
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(760, 30)
	_bar.show_percentage = false
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.1, 0.14, 0.24)
	track.set_corner_radius_all(15)
	track.set_border_width_all(3)
	track.border_color = Color(0.25, 0.52, 0.8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = C_ACCENT
	fill.set_corner_radius_all(15)
	fill.set_border_width_all(3)
	fill.border_color = Color(0, 0, 0, 0)
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
	_pct = _label("", 24, C_TEXT)
	box.add_child(_pct)
	_note = _label("", 24, Color(1.0, 0.62, 0.45))
	_note.visible = false
	box.add_child(_note)
	_retry = Button.new()
	_retry.text = "TRY AGAIN"
	_retry.add_theme_font_override("font", FONT)
	_retry.add_theme_font_size_override("font_size", 30)
	_retry.custom_minimum_size = Vector2(280, 70)
	_retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_retry.visible = false
	_retry.pressed.connect(_run)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 18)
	box.add_child(actions)
	actions.add_child(_retry)
	_home = Button.new()
	_home.text = "HOME"
	_home.add_theme_font_override("font", FONT)
	_home.add_theme_font_size_override("font_size", 30)
	_home.custom_minimum_size = _retry.custom_minimum_size
	_home.visible = false
	_home.pressed.connect(func():
		if _busy:
			return
		_busy = true
		Progress.current_map = ""
		Progress.open_map_select = false
		Progress.open_legacy = false
		Packs.travel())
	actions.add_child(_home)


func _fail() -> void:
	_busy = false
	_build(Packs.target_map())
	_note.text = Packs.error if Packs.error != "" else "Something went wrong loading the game."
	_note.visible = true
	_home.visible = not Progress.current_map.is_empty()
	_retry.visible = true
	_retry.grab_focus()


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
