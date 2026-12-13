## Settings > Controls for keyboard, controller and touch, and everything they drive:
## - the rebindable actions (Godot InputMap actions "aotd_*", built from the saved settings at every scene start),
## - which device was used last (keys on a computer, the controller, or touch), so hints and on-screen buttons follow it,
## - the controller's on-screen cursor: the left stick or D-pad moves it, A clicks, B goes back, the right stick and
##   triggers scroll lists. It sends ordinary mouse events, so every menu and the battlefield work unchanged,
## - the battle HUD's left-handed mirror and the Edit layout screen (free-floating HUD pieces dragged anywhere).
## One instance lives under the game scene (game.gd `controls`, `g` points back at it).
extends Node

const PREFIX := "aotd_"
const SYNTH_DEVICE := 7071          # mouse events this node makes for the controller cursor
const MENU_ZONE := 170.0            # the Homebrew menu's corner, kept free (UI units)

## [id, label, default key (KEY_NONE = none), default controller button (-1 = none), key can be changed]
const ACTIONS := [
	["start_wave", "Start wave", KEY_SPACE, JOY_BUTTON_X, true],
	["hero", "Hero: place / ability", KEY_Q, JOY_BUTTON_Y, true],
	["tower_1", "Tower 1", KEY_1, -1, true],
	["tower_2", "Tower 2", KEY_2, -1, true],
	["tower_3", "Tower 3", KEY_3, -1, true],
	["tower_4", "Tower 4", KEY_4, -1, true],
	["tower_prev", "Previous tower", KEY_Z, JOY_BUTTON_LEFT_SHOULDER, true],
	["tower_next", "Next tower", KEY_X, JOY_BUTTON_RIGHT_SHOULDER, true],
	["upgrade", "Upgrade selected tower", KEY_E, JOY_BUTTON_RIGHT_STICK, true],
	["sell", "Sell selected tower", KEY_DELETE, -1, true],
	["target", "Change targeting", KEY_T, -1, true],
	["speed", "Game speed", KEY_F, JOY_BUTTON_BACK, true],
	["auto", "Auto-start waves", KEY_R, JOY_BUTTON_LEFT_STICK, true],
	["pause", "Pause", KEY_P, JOY_BUTTON_START, true],
	["cancel", "Cancel / back", KEY_ESCAPE, JOY_BUTTON_B, true],
	["confirm", "Select (controller cursor)", KEY_NONE, JOY_BUTTON_A, false],
]
const PAD_NAMES := ["A", "B", "X", "Y", "Back", "Guide", "Start", "L3", "R3", "LB", "RB",
	"D-pad Up", "D-pad Down", "D-pad Left", "D-pad Right", "Misc", "Paddle 1", "Paddle 2", "Paddle 3", "Paddle 4", "Touchpad"]
const DPAD := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
## Free-floating battle HUD pieces the player can move (Edit layout): [id, name]
const MOVABLE := [["pause", "PAUSE"], ["stats", "GOLD  LIVES  WAVE"]]
const RESET_KEYS := {"keys": {}, "pad": {}, "stick_sens": 1.0, "deadzone": 0.15, "drag_sens": 1.0, "left_handed": false,
	"layout": {}, "ui_scale": 1.15}

var g: Node                          # the game scene (game.gd)
var mode := "key"                    # "key" (keyboard and mouse), "pad" (controller) or "touch"
var cursor := Vector2(-1, -1)        # the controller cursor, in UI units
var capture := {}                    # waiting for a key or button: {"kind": "keys"/"pad", "id": action id}
var editor: Control = null           # the Edit layout screen while open
var _layer: CanvasLayer
var _arrow: Control
var _a_down := false
var _dpad_t := 0.0
var _panel: Control = null
var _hidden: Array = []              # dialogs hidden while Edit layout is open
var _side_left = null                # which side the sidebar was last put on


# ---------------------------------------------------------------- bindings (static: the tests use them too)
## The bindings in force: {"keys": {id: keycode}, "pad": {id: button}}. Saved choices first; an action the save
## doesn't name gets its default, unless that key is already taken (then it starts unbound).
static func bindings(settings: Dictionary) -> Dictionary:
	var out := {"keys": {}, "pad": {}}
	for kind in ["keys", "pad"]:
		var none := KEY_NONE if kind == "keys" else -1
		var saved = settings.get(kind, {})
		if not saved is Dictionary:
			saved = {}
		var used := {}
		var map: Dictionary = out[kind]
		for a in ACTIONS:
			if saved.has(a[0]) and (kind == "pad" or a[4]):
				var v := int(saved[a[0]])
				map[a[0]] = v
				if v != none:
					used[v] = true
		for a in ACTIONS:
			if not map.has(a[0]):
				var d: int = int(a[2]) if kind == "keys" else int(a[3])
				if used.has(d):
					d = none
				map[a[0]] = d
				if d != none:
					used[d] = true
	return out


static func apply_bindings(settings: Dictionary) -> void:
	var b := bindings(settings)
	for a in ACTIONS:
		var action: String = PREFIX + a[0]
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.5)
		var k: int = b.keys[a[0]]
		if k != KEY_NONE:
			var ev := InputEventKey.new()
			ev.keycode = k
			InputMap.action_add_event(action, ev)
		var j: int = b.pad[a[0]]
		if j >= 0:
			var jb := InputEventJoypadButton.new()
			jb.button_index = j
			jb.device = -1
			InputMap.action_add_event(action, jb)


## Gives action `id` the key / button `value`. If another action had it, the two swap.
static func rebind(settings: Dictionary, kind: String, id: String, value: int) -> void:
	var cur: Dictionary = bindings(settings)[kind].duplicate()
	var old: int = cur[id]
	for other in cur:
		if other != id and int(cur[other]) == value:
			cur[other] = old
	cur[id] = value
	settings[kind] = cur
	apply_bindings(settings)


static func key_name(k: int) -> String:
	match k:
		KEY_NONE:
			return "-"
		KEY_ESCAPE:
			return "Esc"
		KEY_SPACE:
			return "Space"
		KEY_DELETE:
			return "Delete"
		KEY_BACKSPACE:
			return "Backspace"
		KEY_ENTER, KEY_KP_ENTER:
			return "Enter"
	return OS.get_keycode_string(k)


static func pad_name(j: int) -> String:
	return PAD_NAMES[j] if j >= 0 and j < PAD_NAMES.size() else "-"


## The current key (or controller button, after controller input) for an action, for hints.
func hint(id: String) -> String:
	var b := bindings(Progress.data.settings)
	if mode == "pad":
		return pad_name(int(b.pad.get(id, -1)))
	return key_name(int(b.keys.get(id, KEY_NONE)))


## "Tap" on a phone, "Click" on a computer, "Press A on" with a controller: the start of a hint like "%s the map".
func tap_word() -> String:
	if mode == "pad":
		return "Press %s on" % hint("confirm")
	return "Tap" if mode == "touch" else "Click"


## Touch-only buttons (the floating pause button) show on phones and after a touch, and hide on a computer.
func touch_ui() -> bool:
	return mode == "touch"


# ---------------------------------------------------------------- lifetime and devices
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_bindings(Progress.data.settings)
	var arc := get_node_or_null("/root/Arcade")
	if (arc != null and bool(arc.get("coarse_pointer"))) or OS.has_feature("mobile"):
		mode = "touch"
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.visible = false
	_arrow.draw.connect(_draw_arrow)
	_layer.add_child(_arrow)


func _set_mode(m: String) -> void:
	if m == mode:
		return
	mode = m
	_arrow.visible = m == "pad"
	if m == "pad":
		var vp := get_viewport().get_visible_rect()
		if not vp.has_point(cursor):
			cursor = vp.get_center()
		_arrow.position = cursor
	elif _a_down:
		_click(false)
	if g != null:
		g._on_input_mode()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		_set_mode("key")
		if not capture.is_empty():
			_capture_key(k)
			get_viewport().set_input_as_handled()
			return
		if editor != null:
			if k.is_action_pressed(PREFIX + "cancel") or k.keycode == KEY_ESCAPE:
				close_editor()
			get_viewport().set_input_as_handled()
			return
		if _panel != null and is_instance_valid(_panel) and _panel.visible and (k.is_action_pressed(PREFIX + "cancel") or k.keycode == KEY_ESCAPE):
			_close_panel()
			get_viewport().set_input_as_handled()
			return
		for a in ACTIONS:
			if k.is_action_pressed(PREFIX + a[0]):
				if g != null and g._do_action(a[0]):
					get_viewport().set_input_as_handled()
				return
		if k.keycode == KEY_ESCAPE and g != null and g._do_action("cancel"):     # Esc always goes back
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		get_viewport().set_input_as_handled()       # the cursor drives the GUI; no focus hopping from the pad
		_set_mode("pad")
		if not capture.is_empty():
			if jb.pressed:
				_capture_pad(jb)
			return
		if jb.is_action(PREFIX + "confirm"):
			_click(jb.pressed)
			return
		if not jb.pressed:
			return
		if editor != null:
			if jb.is_action_pressed(PREFIX + "cancel"):
				close_editor()
			return
		if _panel != null and is_instance_valid(_panel) and _panel.visible and jb.is_action_pressed(PREFIX + "cancel"):
			_close_panel()
			return
		for a in ACTIONS:
			if jb.is_action_pressed(PREFIX + a[0]):
				if g != null and g._do_action(a[0], true):
					_motion(Vector2.ZERO)          # a tower picked up from the pad appears under the cursor
				return
	elif event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		if absf((event as InputEventJoypadMotion).axis_value) > maxf(0.3, float(Progress.setting("deadzone"))):
			_set_mode("pad")
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		_set_mode("touch")
	elif event is InputEventMouse:
		# a real mouse moves the computer back from the controller (a touch's emulated mouse doesn't count)
		if event.device == SYNTH_DEVICE or event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mode == "pad" and (event is InputEventMouseButton or (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 6.0)):
			_set_mode("key")


func _process(delta: float) -> void:
	if mode != "pad":
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	var dev: int = pads[0]
	var dz := clampf(float(Progress.setting("deadzone")), 0.0, 0.9)
	var v := dead_zone(Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)), dz)
	var dp := Vector2(float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT)),
		float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)))
	if dp != Vector2.ZERO:
		_dpad_t += delta
		v = dp.normalized() * minf(1.0, 0.3 + _dpad_t * 0.8)       # the D-pad starts slow for fine aim, then speeds up
	else:
		_dpad_t = 0.0
	if v != Vector2.ZERO:
		var vp := get_viewport().get_visible_rect()
		var before := cursor
		cursor = (cursor + v * 1300.0 * float(Progress.setting("stick_sens")) * delta).clamp(vp.position, vp.end - Vector2.ONE)
		_motion(cursor - before)
	var sc := dead_zone(Vector2(0.0, Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)), dz).y
	sc += maxf(0.0, Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) - dz) - maxf(0.0, Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) - dz)
	if absf(sc) > 0.01 and g != null:
		var scroll: ScrollContainer = g._scroll_under(cursor)
		if scroll != null:
			scroll.scroll_vertical = int(scroll.scroll_vertical + sc * 1400.0 * float(Progress.setting("stick_sens")) * delta)


## A stick reading with the dead zone cut out and the rest rescaled to 0..1 (gentle near the centre).
static func dead_zone(v: Vector2, dz: float) -> Vector2:
	var l := v.length()
	if l <= dz:
		return Vector2.ZERO
	var m := clampf((l - dz) / maxf(1.0 - dz, 0.01), 0.0, 1.0)
	return v / l * pow(m, 1.6)


func _to_window(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _motion(rel: Vector2) -> void:
	if cursor.x < 0.0:
		return
	_arrow.position = cursor
	var e := InputEventMouseMotion.new()
	e.device = SYNTH_DEVICE
	e.position = _to_window(cursor)
	e.global_position = e.position
	e.relative = get_viewport().get_final_transform().basis_xform(rel)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if _a_down else 0
	Input.parse_input_event(e)


func _click(pressed: bool) -> void:
	if cursor.x < 0.0:
		return
	if pressed:
		_motion(Vector2.ZERO)
	_a_down = pressed
	var e := InputEventMouseButton.new()
	e.device = SYNTH_DEVICE
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = _to_window(cursor)
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)
	_arrow.scale = Vector2.ONE * (0.85 if pressed else 1.0)


func _draw_arrow() -> void:
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 46), Vector2(12, 35), Vector2(21, 55), Vector2(30, 51), Vector2(21, 32), Vector2(36, 32)])
	_arrow.draw_colored_polygon(pts, Color(1, 0.97, 0.88))
	var ring := pts.duplicate()
	ring.append(pts[0])
	_arrow.draw_polyline(ring, Color(0.05, 0.06, 0.12), 4.0, true)


# ---------------------------------------------------------------- rebinding
func _capture_key(k: InputEventKey) -> void:
	var code := k.keycode if k.keycode != KEY_NONE else k.physical_keycode
	if code == KEY_ESCAPE or capture.kind != "keys":
		capture = {}
		_fill_panel()
		return
	rebind(Progress.data.settings, "keys", capture.id, code)
	_bound()


func _capture_pad(jb: InputEventJoypadButton) -> void:
	if jb.button_index in DPAD:
		return                                   # the D-pad moves the cursor
	if jb.button_index == JOY_BUTTON_B or capture.kind != "pad":
		capture = {}
		_fill_panel()
		return
	rebind(Progress.data.settings, "pad", capture.id, jb.button_index)
	_bound()


func _bound() -> void:
	capture = {}
	Progress.save()
	_fill_panel()
	if g != null:
		g._sfx("click", -6.0)
		refresh_hints()


func start_capture(kind: String, id: String, b: Button) -> void:
	capture = {"kind": kind, "id": id}
	b.text = "PRESS A KEY (ESC CANCELS)" if kind == "keys" else "PRESS A BUTTON (B CANCELS)"


# ---------------------------------------------------------------- Settings > Controls
func open_panel() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = g._modal(g.ui_root, 0.6)
	g._on_close(_panel, _close_panel)
	_fill_panel()


func _close_panel() -> void:
	capture = {}
	Progress.save()
	if _panel != null and is_instance_valid(_panel):
		g.modals.erase(_panel)
		_panel.queue_free()
	_panel = null
	g._sfx("click")


func _fill_panel() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var box: VBoxContainer = _panel.get_meta("box")
	var scroll: ScrollContainer = _panel.get_meta("scroll")
	var keep := scroll.scroll_vertical
	g._clear_box(box)
	box.set_meta("want_w", 1060.0)
	box.add_theme_constant_override("separation", 10)
	box.add_child(g._title_bar("CONTROLS"))
	box.add_child(_heading("KEYBOARD AND CONTROLLER  -  tap a key to change it; a key already in use swaps"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	for h in ["ACTION", "KEYBOARD", "CONTROLLER"]:
		var hl: Label = g._label(h, 18, Color(1.0, 0.84, 0.42), 5)
		grid.add_child(hl)
	var b := bindings(Progress.data.settings)
	for a in ACTIONS:
		var id: String = a[0]
		var l: Label = g._label(str(a[1]), 22, Color(0.96, 0.95, 0.9), 5)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
		for kind in ["keys", "pad"]:
			var txt := key_name(int(b.keys[id])) if kind == "keys" else pad_name(int(b.pad[id]))
			if kind == "keys" and not a[4]:
				txt = "Mouse click"
			var cb: Button = g._button(txt.to_upper(), Color(0.24, 0.36, 0.58), 19)
			cb.custom_minimum_size = Vector2(250, 50)
			cb.autowrap_mode = TextServer.AUTOWRAP_OFF
			cb.clip_text = true
			cb.name = "bind_%s_%s" % [kind, id]
			if kind == "keys" and not a[4]:
				cb.disabled = true
			elif capture.get("kind", "") == kind and capture.get("id", "") == id:
				start_capture(kind, id, cb)
			var kk: String = kind
			cb.pressed.connect(func():
				g._sfx("click", -6.0)
				_fill_panel()
				var nb: Button = _panel.find_child("bind_%s_%s" % [kk, id], true, false)
				if nb != null:
					start_capture(kk, id, nb))
			grid.add_child(cb)
	box.add_child(_heading("CONTROLLER: the left stick or D-pad moves the cursor, %s selects, %s goes back, the right stick scrolls" % [pad_name(int(b.pad.confirm)), pad_name(int(b.pad.cancel))]))
	box.add_child(_card("Stick sensitivity", _range_slider("stick_sens", 0.3, 2.5, 0.05)))
	box.add_child(_card("Stick dead zone (raise it if the cursor drifts)", _range_slider("deadzone", 0.05, 0.5, 0.01)))
	box.add_child(_heading("TOUCH SCREEN"))
	box.add_child(_card("Drag sensitivity (scrolling lists)", _range_slider("drag_sens", 0.5, 2.0, 0.05)))
	box.add_child(_card("Button size", g._scale_picker()))
	box.add_child(_card("Left-handed (sidebar and buttons swap sides)", g._toggle_button("left_handed")))
	var edit: Button = g._button("EDIT LAYOUT", Color(0.36, 0.32, 0.4), 22)
	edit.custom_minimum_size = Vector2(250, 60)
	edit.pressed.connect(func():
		g._sfx("click")
		open_editor())
	box.add_child(_card("On-screen buttons (drag them anywhere)", edit))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var reset: Button = g._button("RESET TO DEFAULTS", Color(0.55, 0.26, 0.18), 26)
	reset.custom_minimum_size = Vector2(380, 80)
	reset.pressed.connect(func():
		g._sfx("click")
		reset_defaults())
	row.add_child(reset)
	var done: Button = g._button("DONE", Color(0.2, 0.58, 0.18), 30)
	done.custom_minimum_size = Vector2(300, 80)
	done.pressed.connect(_close_panel)
	row.add_child(done)
	scroll.set_deferred("scroll_vertical", keep)


func reset_defaults() -> void:
	capture = {}
	for k in RESET_KEYS:
		var v = RESET_KEYS[k]
		Progress.data.settings[k] = v.duplicate() if v is Dictionary else v
	apply_bindings(Progress.data.settings)
	Progress.save()
	g._apply_settings()
	refresh_hints()
	_fill_panel()


func _heading(text: String) -> Label:
	var l: Label = g._label(text, 20, Color(1.0, 0.84, 0.42), 5)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 400
	return l


func _card(text: String, ctl: Control) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", g._kit_sb("ui_card", 30, Vector4(16, 8, 14, 8)))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	card.add_child(hb)
	var hint_txt := ""
	if text.contains(" ("):
		hint_txt = text.substr(text.find(" (") + 2).trim_suffix(")")
		text = text.substr(0, text.find(" ("))
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_theme_constant_override("separation", 0)
	hb.add_child(lv)
	var l: Label = g._label(text, 26, Color(0.96, 0.95, 0.9), 7)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(l)
	if hint_txt != "":
		var hl: Label = g._label(hint_txt[0].to_upper() + hint_txt.substr(1), 18, Color(0.7, 0.76, 0.86), 4)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(hl)
	ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ctl)
	return card


func _range_slider(key: String, lo: float, hi: float, step: float) -> HSlider:
	var sl: HSlider = g._slider(key)
	var v := float(Progress.setting(key))
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.set_value_no_signal(v)
	return sl


# ---------------------------------------------------------------- battle HUD: left-handed mirror and the player's layout
func left_handed() -> bool:
	return bool(Progress.setting("left_handed"))


## The Homebrew menu's corner: bottom left, or bottom right when the sidebar sits on the left.
func menu_corner() -> String:
	return "bottom-right" if left_handed() else "bottom-left"


func menu_rect(vp: Vector2) -> Rect2:
	var x := vp.x - MENU_ZONE if left_handed() else 0.0
	return Rect2(x, vp.y - MENU_ZONE, MENU_ZONE, MENU_ZONE)


func _movable(id: String) -> Control:
	return g.btn_pause if id == "pause" else g.hud_top


func _size_of(id: String) -> Vector2:
	if id == "pause":
		return Vector2(88, 84)
	var c: Control = _movable(id)
	if c != null and is_instance_valid(c):
		var s := c.get_combined_minimum_size().max(c.size)
		return Vector2(maxf(s.x, 420.0), maxf(s.y, 60.0))
	return Vector2(560, 80)


func _default_spot(id: String, vp: Vector2, size: Vector2) -> Vector2:
	var w: float = g.SIDEBAR_W
	if id == "pause":
		return Vector2(w + 20.0, 16.0) if left_handed() else Vector2(vp.x - w - 108.0, 16.0)
	return Vector2(vp.x - 20.0 - size.x, 16.0) if left_handed() else Vector2(20.0, 16.0)


## Where a movable HUD piece goes: the saved spot (fractions of the screen) or its default, kept on screen and out of
## the Homebrew menu's corner.
func spot(id: String, vp: Vector2) -> Vector2:
	var size := _size_of(id)
	var lay = Progress.setting("layout")
	var p := _default_spot(id, vp, size)
	if lay is Dictionary and lay.get(id) is Array and (lay[id] as Array).size() == 2:
		p = Vector2(float(lay[id][0]) * vp.x, float(lay[id][1]) * vp.y)
	return clamp_spot(p, size, vp)


func clamp_spot(p: Vector2, size: Vector2, vp: Vector2) -> Vector2:
	p = p.clamp(Vector2.ZERO, (vp - size).max(Vector2.ZERO))
	var k := menu_rect(vp)
	if Rect2(p, size).intersects(k):
		var dx := (k.end.x - p.x) if k.position.x <= 0.0 else (k.position.x - size.x - p.x)
		var dy := k.position.y - size.y - p.y
		if absf(dx) < absf(dy):
			p.x += dx
		else:
			p.y += dy
		p = p.clamp(Vector2.ZERO, (vp - size).max(Vector2.ZERO))
	return p


## Puts the sidebar on its side and every movable piece in its spot. Runs at start, on resize and on any change.
func layout_hud() -> void:
	var arc := get_node_or_null("/root/Arcade")
	if arc != null:
		arc.set_menu_corner(menu_corner())
	if g == null or g.hud_side == null or not is_instance_valid(g.hud_side):
		return
	var left := left_handed()
	var w: float = g.SIDEBAR_W
	var side: Control = g.hud_side
	side.anchor_left = 0.0 if left else 1.0
	side.anchor_right = 0.0 if left else 1.0
	side.offset_left = 0.0 if left else -w
	side.offset_right = w if left else 0.0
	var shade: Control = g.ui_root.get_meta("shade", null)
	for c in [shade, g.toast, g.banner]:
		if c != null and is_instance_valid(c):
			c.offset_left = w if left else 0.0
			c.offset_right = 0.0 if left else -w
	var vp: Vector2 = g.ui_root.size
	for m in MOVABLE:
		var c: Control = _movable(m[0])
		if c == null or not is_instance_valid(c):
			continue
		var p := spot(m[0], vp)
		c.anchor_left = 0.0
		c.anchor_right = 0.0
		c.anchor_top = 0.0
		c.anchor_bottom = 0.0
		if m[0] == "pause":
			c.offset_left = p.x
			c.offset_top = p.y
			c.offset_right = p.x + 88.0
			c.offset_bottom = p.y + 84.0
		else:
			c.position = p
	if not g.hud_top.resized.is_connected(layout_hud):
		g.hud_top.resized.connect(layout_hud)          # the gold or wave text grew: keep it on screen
	if _side_left != left:
		_side_left = left
		if g.cam != null:
			g._frame_camera()


## Tooltips name the player's current keys (or controller buttons after controller input).
func refresh_hints() -> void:
	if g == null or g.btn_start == null or not is_instance_valid(g.btn_start):
		return
	g.btn_start.tooltip_text = "Start the next wave  [%s]" % hint("start_wave")
	g.btn_speed.tooltip_text = "Game speed  [%s]" % hint("speed")
	g.btn_auto.tooltip_text = "Auto-start: after you start wave 1, the next waves start on their own.  [%s]" % hint("auto")
	g.btn_pause.tooltip_text = "Pause  [%s]" % hint("pause")
	g.btn_hero.tooltip_text = "Place your hero, then use its ability  [%s]" % hint("hero")
	g.btn_sell.tooltip_text = "Sell  [%s]" % hint("sell")
	g.btn_target.tooltip_text = "First: closest to your base. Strong: toughest robot (use for bosses). Close: nearest. Last: furthest back.  [%s]" % hint("target")
	var types: Array = g.sim.tower_types()
	for i in types.size():
		var type: String = types[i]
		if not g.shop_buttons.has(type):
			continue
		var def: Dictionary = g.defs.towers[type]
		var k := hint("tower_%d" % (i + 1)) if i < 4 else "-"
		g.shop_buttons[type].tooltip_text = "%s  [%s]\n%s" % [def.lineage, k, def.desc]


# ---------------------------------------------------------------- Edit layout
func open_editor() -> void:
	if editor != null:
		return
	_hidden = []
	for m in g.modals:
		if is_instance_valid(m) and (m as Control).visible:
			_hidden.append(m)
			(m as Control).visible = false
	for m in MOVABLE:
		var c: Control = _movable(m[0])
		if c != null and is_instance_valid(c):
			c.modulate.a = 0.0
	var root: Control = g.ui_root
	editor = Control.new()
	editor.set_anchors_preset(Control.PRESET_FULL_RECT)
	editor.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(editor)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	editor.add_child(dim)
	var vp: Vector2 = root.size
	var zone := ColorRect.new()
	zone.name = "MenuZone"
	zone.color = Color(0.85, 0.25, 0.2, 0.35)
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	editor.add_child(zone)
	var zl: Label = g._label("HOMEBREW\nMENU", 18, Color.WHITE, 5)
	zl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	zl.set_anchors_preset(Control.PRESET_FULL_RECT)
	zone.add_child(zl)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 14)
	info.set_anchors_preset(Control.PRESET_CENTER)
	editor.add_child(info)
	var t: Label = g._label("EDIT LAYOUT", 44, Color(1.0, 0.84, 0.42), 9)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(t)
	var s: Label = g._label("Drag the buttons anywhere. The red corner stays free for the Homebrew menu.", 22, Color(0.96, 0.95, 0.9), 5)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(s)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	info.add_child(row)
	var reset: Button = g._button("RESET LAYOUT", Color(0.55, 0.26, 0.18), 24)
	reset.custom_minimum_size = Vector2(300, 74)
	reset.pressed.connect(func():
		g._sfx("click")
		Progress.data.settings.layout = {}
		_place_proxies())
	row.add_child(reset)
	var done: Button = g._button("DONE", Color(0.2, 0.58, 0.18), 28)
	done.custom_minimum_size = Vector2(240, 74)
	done.pressed.connect(close_editor)
	row.add_child(done)
	info.resized.connect(func(): info.position = (editor.size - info.size) * 0.5)
	for m in MOVABLE:
		var p := Button.new()
		p.name = "proxy_" + m[0]
		p.text = m[1]
		p.add_theme_font_size_override("font_size", 22)
		p.add_theme_stylebox_override("normal", _proxy_box(false))
		p.add_theme_stylebox_override("hover", _proxy_box(false))
		p.add_theme_stylebox_override("pressed", _proxy_box(true))
		p.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		p.mouse_default_cursor_shape = Control.CURSOR_DRAG
		p.set_meta("id", m[0])
		p.gui_input.connect(_proxy_input.bind(p))
		editor.add_child(p)
	editor.resized.connect(_place_proxies)
	_place_proxies()
	info.position = (vp - info.get_combined_minimum_size()) * 0.5


func _proxy_box(on: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.42, 0.75, 0.85) if on else Color(0.1, 0.18, 0.34, 0.85)
	sb.border_color = Color(1.0, 0.84, 0.42)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(14)
	return sb


func _place_proxies() -> void:
	if editor == null:
		return
	var vp := editor.size
	var zone: ColorRect = editor.get_node("MenuZone")
	var k := menu_rect(vp)
	zone.position = k.position
	zone.size = k.size
	for m in MOVABLE:
		var p: Button = editor.get_node("proxy_" + m[0])
		p.size = _size_of(m[0])
		p.position = spot(m[0], vp)


func _proxy_input(ev: InputEvent, p: Button) -> void:
	if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var vp := editor.size
		p.position = clamp_spot(p.position + (ev as InputEventMouseMotion).relative, p.size, vp)
		var lay = Progress.setting("layout")
		var nl: Dictionary = (lay as Dictionary).duplicate() if lay is Dictionary else {}
		nl[str(p.get_meta("id"))] = [p.position.x / maxf(vp.x, 1.0), p.position.y / maxf(vp.y, 1.0)]
		Progress.data.settings.layout = nl
		p.accept_event()


func close_editor() -> void:
	if editor == null:
		return
	editor.queue_free()
	editor = null
	for m in _hidden:
		if is_instance_valid(m):
			(m as Control).visible = true
	_hidden = []
	for m in MOVABLE:
		var c: Control = _movable(m[0])
		if c != null and is_instance_valid(c):
			c.modulate.a = 1.0
	Progress.save()
	layout_hud()
	if g != null:
		g._sfx("click")
