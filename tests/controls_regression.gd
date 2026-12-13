## godot --headless --path . --script res://tests/controls_regression.gd
## Settings > Controls, Graphics and the app hooks: every keyboard action and the controller's buttons fire on a real
## battle, rebinding swaps and survives a save and reload, old saves load, Auto graphics steps down, left-handed and
## Edit layout keep the HUD on screen and out of the Homebrew menu's corner. Never writes the player's save.
## With a display and -- --shots it also saves screenshots of the HUD and the Controls screens to user://.
extends SceneTree

var Controls: GDScript               # loaded once the autoloads exist (it names Progress)
const TEMP := "user://controls_regression.json"

var failures := 0
var checks := 0
var saves_blocked := false


func _init() -> void:
	node_added.connect(_on_added)
	call_deferred("_run")


func _on_added(node: Node) -> void:
	if node.name == &"Progress" and node.get_parent() == root:
		node.set("_save_blocked", true)
		saves_blocked = true
		node_added.disconnect(_on_added)


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e)
	var up := e.duplicate()
	up.pressed = false
	root.push_input(up)


func pad(button: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	root.push_input(e)
	var up := e.duplicate()
	up.pressed = false
	root.push_input(up)


func _run() -> void:
	var progress := root.get_node("Progress")
	if not saves_blocked or not progress.get("_save_blocked"):
		push_error("Player save guard missing")
		quit(2)
		return
	Controls = load("res://game/controls.gd")
	_static_checks()
	_save_checks()
	await _game_checks(progress)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
	print("CONTROLS %s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- bindings without the game
func _static_checks() -> void:
	var st := {}
	var b: Dictionary = Controls.bindings(st)
	check(b.keys.start_wave == KEY_SPACE and b.keys.hero == KEY_Q and b.keys.tower_1 == KEY_1 and b.keys.pause == KEY_P, "default keys")
	check(b.pad.start_wave == JOY_BUTTON_X and b.pad.cancel == JOY_BUTTON_B and b.pad.confirm == JOY_BUTTON_A and b.pad.pause == JOY_BUTTON_START, "default buttons")
	var seen := {}
	for id in b.keys:
		var k: int = b.keys[id]
		check(k == KEY_NONE or not seen.has(k), "default key %s used twice" % Controls.key_name(k))
		seen[k] = true
	Controls.rebind(st, "keys", "start_wave", KEY_Q)
	b = Controls.bindings(st)
	check(b.keys.start_wave == KEY_Q and b.keys.hero == KEY_SPACE, "taken key swaps")
	Controls.rebind(st, "pad", "hero", JOY_BUTTON_X)
	b = Controls.bindings(st)
	check(b.pad.hero == JOY_BUTTON_X and b.pad.start_wave == JOY_BUTTON_Y, "taken button swaps")
	var e := InputEventKey.new()
	e.keycode = KEY_Q
	e.pressed = true
	check(e.is_action_pressed("aotd_start_wave") and not e.is_action_pressed("aotd_hero"), "InputMap follows the rebinding")
	# a saved key that clashes with a newer action's default leaves the newer one unbound
	b = Controls.bindings({"keys": {"start_wave": KEY_T}})
	check(b.keys.start_wave == KEY_T and b.keys.target == KEY_NONE, "no duplicate after a partial save")
	check(Controls.dead_zone(Vector2(0.1, 0.0), 0.15) == Vector2.ZERO and Controls.dead_zone(Vector2(1, 0), 0.15).x > 0.99, "dead zone")
	Controls.apply_bindings({})


# ---------------------------------------------------------------- save and reload, old saves
func _fresh():
	var p = load("res://game/progress.gd").new()
	p._save_blocked = true
	return p


func _save_checks() -> void:
	var p = _fresh()
	Controls.rebind(p.data.settings, "keys", "pause", KEY_SPACE)
	Controls.rebind(p.data.settings, "pad", "confirm", JOY_BUTTON_Y)
	p.data.settings.left_handed = true
	p.data.settings.layout = {"pause": [0.5, 0.5]}
	p.data.settings.gfx = 2
	p.data.stars = {"mammoth_valley": 3}
	var f := FileAccess.open(TEMP, FileAccess.WRITE)
	f.store_string(JSON.stringify(p.data))
	f.close()
	var q = _fresh()
	q.data.merge(q._read_profile(TEMP), true)
	q._fix_settings()
	var b: Dictionary = Controls.bindings(q.data.settings)
	check(b.keys.pause == KEY_SPACE and b.keys.start_wave == KEY_P, "rebinding survives save and reload")
	check(b.pad.confirm == JOY_BUTTON_Y and b.pad.hero == JOY_BUTTON_A, "button rebinding survives save and reload")
	check(q.data.settings.left_handed == true and q.data.settings.layout.pause[0] == 0.5 and q.gfx_level() == 2, "touch and graphics settings reload")
	# a save from before Controls existed, and one with damaged settings
	var old = _fresh()
	old.data.settings = {"music": 0.5, "gfx": 1, "keys": "broken", "left_handed": 3}
	old._fix_settings()
	check(old.data.settings.music == 0.5 and old.data.settings.gfx == 1, "old settings kept")
	check(old.data.settings.keys is Dictionary and old.data.settings.pad is Dictionary and old.data.settings.left_handed == false, "new settings filled in")
	check(old.data.settings.deadzone == 0.15 and old.data.settings.stick_sens == 1.0, "dead zone default 0.15")
	old.data.settings.keys["hero"] = KEY_H                     # filled-in settings are writable copies
	check(Controls.bindings(old.data.settings).keys.hero == KEY_H, "writable defaults")
	# Graphics: Auto is the default; it steps down for the session only, never below Low; a choice wins
	var a = _fresh()
	check(int(a.setting("gfx")) == -1, "graphics start on Auto")
	a._auto_gfx = 0
	check(a.gfx_level() == 0 and a.gfx_step_down() and a.gfx_level() == 1 and a.gfx_step_down() and a.gfx_level() == 2, "Auto steps down")
	check(not a.gfx_step_down() and a.gfx_level() == 2, "never below Low")
	a.data.settings.gfx = 0
	check(not a.gfx_step_down(), "an explicit choice is never stepped down")
	a.gfx_session_drop = 0
	a.gfx_session_min = 2
	check(a.gfx_level() == 2, "graphics context restored: Low")
	for x in [p, q, old, a]:
		x.free()


# ---------------------------------------------------------------- the real battle scene
func _game_checks(progress) -> void:
	var mid := "mammoth_valley"
	progress.data.new_age = ""
	progress.data.seen_maps = [mid]
	progress.data.seen_robots = []
	progress.data.settings.gfx = -1
	progress.data.settings.ui_scale = 1.0
	progress.data.settings.auto_start = false
	progress.data.settings.left_handed = false
	progress.data.settings.layout = {}
	progress.current_map = mid
	var game = load("res://main.tscn").instantiate()
	game.muted = true
	root.add_child(game)
	await process_frame
	await process_frame
	var c = game.controls
	check(c != null and game.started, "battle started")
	game.sim.gold = 99999
	var types: Array = game.sim.tower_types()
	progress.data.towers = types.duplicate()          # every tower of the age open (in memory only)
	# keyboard
	key(KEY_1)
	check(game.placing == types[0], "1 picks tower 1")
	key(KEY_X)
	check(game.placing == types[1], "X: next tower")
	key(KEY_Z)
	check(game.placing == types[0], "Z: previous tower")
	key(KEY_ESCAPE)
	check(game.placing == "", "Esc cancels placing")
	key(KEY_Q)
	check(game.placing == game.HERO_PLACING, "Q picks up the hero")
	key(KEY_ESCAPE)
	key(KEY_F)
	check(game.speed == 2, "F: game speed")
	var auto_was := bool(progress.setting("auto_start"))
	key(KEY_R)
	check(bool(progress.setting("auto_start")) != auto_was, "R: auto-start")
	key(KEY_P)
	check(game.paused and game.pause_menu.visible, "P pauses")
	key(KEY_SPACE)
	check(game.sim.wave == 0, "no wave starts while paused")
	key(KEY_P)
	check(not game.paused, "P resumes")
	key(KEY_ESCAPE)
	check(game.paused, "Esc with nothing to cancel pauses")
	key(KEY_ESCAPE)
	check(not game.paused, "Esc closes the pause menu")
	var tt: String = types[0]
	game._begin_placing(tt)
	check(game._commit_place(game._demo_spot(tt)), "tower placed")
	var tid: int = game.selected
	var tw = game.sim.get_tower(tid)
	var tgt := str(tw.target)
	key(KEY_T)
	check(str(tw.target) != tgt, "T: targeting")
	var lvl := int(tw.level)
	key(KEY_E)
	check(int(tw.level) == lvl + 1, "E: upgrade")
	key(KEY_DELETE)
	check(game.sim.get_tower(tid) == null, "Delete: sell")
	key(KEY_SPACE)
	check(game.sim.wave == 1, "Space starts the wave")
	check(c.mode == "key" and not game.btn_pause.visible, "computer: the touch pause button hides")
	check(game.btn_pause.tooltip_text.contains("[P]") and game.shop_buttons[types[0]].tooltip_text.contains("[1]"), "hints show the keys")
	# controller
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(c.mode == "pad" and game.placing == types[0], "RB picks the first tower")
	check(game.shop_buttons[types[0]].tooltip_text.contains("[-]") and game.btn_pause.tooltip_text.contains("[Start]"), "hints show controller buttons")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.placing == types[1], "RB: next tower")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(game.placing == types[0], "LB: previous tower")
	pad(JOY_BUTTON_B)
	check(game.placing == "", "B cancels")
	pad(JOY_BUTTON_Y)
	check(game.placing == game.HERO_PLACING, "Y: hero")
	pad(JOY_BUTTON_B)
	pad(JOY_BUTTON_BACK)
	check(game.speed == 3, "Back: game speed")
	pad(JOY_BUTTON_START)
	check(game.paused, "Start pauses")
	pad(JOY_BUTTON_B)
	check(not game.paused, "B closes the pause menu")
	# the controller cursor clicks real buttons (A)
	game.speed = 1
	game.btn_speed.text = "1x"
	await process_frame
	c.cursor = game.btn_speed.get_global_rect().get_center()
	c._click(true)
	await process_frame
	c._click(false)
	await process_frame
	await process_frame
	check(game.speed == 2, "A clicks the button under the cursor")
	# touch shows the floating pause button again; a key hides it
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(300, 300)
	root.push_input(touch)
	game._update_hud(0.0)
	check(c.mode == "touch" and game.btn_pause.visible, "touch shows the pause button")
	key(KEY_SHIFT)
	game._update_hud(0.0)
	check(c.mode == "key" and not game.btn_pause.visible, "a key hides it again")
	# rebinding from the Controls screen: tap the action, press a key; Esc cancels; a used key swaps
	game._set_paused(true)
	game._open_settings()
	if "--shots" in OS.get_cmdline_user_args():
		await _shot("settings_top.png")
		(game.settings_panel.get_meta("scroll") as ScrollContainer).scroll_vertical = 5000
		await _shot("settings_bottom.png")
	c.open_panel()
	await process_frame
	var cell: Button = c._panel.find_child("bind_keys_start_wave", true, false)
	check(cell != null, "Controls lists the actions")
	cell.pressed.emit()
	check(c.capture.get("id", "") == "start_wave", "waiting for a key")
	key(KEY_ESCAPE)
	check(c.capture.is_empty() and c._panel != null and Controls.bindings(progress.data.settings).keys.start_wave == KEY_SPACE, "Esc cancels rebinding")
	(c._panel.find_child("bind_keys_start_wave", true, false) as Button).pressed.emit()
	key(KEY_Q)
	var b: Dictionary = Controls.bindings(progress.data.settings)
	check(b.keys.start_wave == KEY_Q and b.keys.hero == KEY_SPACE, "rebinding swaps")
	(c._panel.find_child("bind_pad_pause", true, false) as Button).pressed.emit()
	pad(JOY_BUTTON_B)
	check(Controls.bindings(progress.data.settings).pad.pause == JOY_BUTTON_START, "B cancels button rebinding")
	(c._panel.find_child("bind_pad_pause", true, false) as Button).pressed.emit()
	pad(JOY_BUTTON_Y)
	b = Controls.bindings(progress.data.settings)
	check(b.pad.pause == JOY_BUTTON_Y and b.pad.hero == JOY_BUTTON_START, "button rebinding swaps")
	c.reset_defaults()
	b = Controls.bindings(progress.data.settings)
	check(b.keys.start_wave == KEY_SPACE and b.pad.pause == JOY_BUTTON_START and progress.data.settings.keys.is_empty(), "Reset to defaults")
	if "--shots" in OS.get_cmdline_user_args():
		await _shot("controls_panel.png")
		(c._panel.get_meta("scroll") as ScrollContainer).scroll_vertical = 5000
		await _shot("controls_panel_bottom.png")
	key(KEY_ESCAPE)
	check(c._panel == null and game.settings_panel.visible, "Esc closes Controls")
	key(KEY_ESCAPE)
	check(not game.settings_panel.visible and game.paused, "Esc closes Settings")
	key(KEY_ESCAPE)
	check(not game.paused, "Esc resumes")
	# left-handed: the sidebar swaps sides, the Homebrew menu corner follows; layouts stay on screen and clear of it
	var vp: Vector2 = game.ui_root.size
	check(c.menu_corner() == "bottom-left", "menu corner bottom left")
	var menu: Rect2 = c.menu_rect(vp)
	for r in [game.hud_side.get_global_rect(), game.hud_top.get_global_rect(), game.btn_pause.get_global_rect()]:
		check(not r.intersects(menu), "HUD clear of the menu corner")
	if "--shots" in OS.get_cmdline_user_args():
		c._set_mode("touch")
		game._update_hud(0.0)
		await _shot("hud_right.png")
	progress.data.settings.left_handed = true
	game._apply_settings()
	await process_frame
	check(game.hud_side.get_global_rect().position.x < 1.0 and game.btn_pause.get_global_rect().position.x >= game.SIDEBAR_W, "left-handed mirrors the sidebar")
	check(c.menu_corner() == "bottom-right", "menu corner follows the sidebar")
	menu = c.menu_rect(vp)
	for r in [game.hud_side.get_global_rect(), game.hud_top.get_global_rect(), game.btn_pause.get_global_rect()]:
		check(not r.intersects(menu) and Rect2(Vector2.ZERO, vp).encloses(r), "left-handed HUD on screen and clear of the menu")
	if "--shots" in OS.get_cmdline_user_args():
		await _shot("hud_left.png")
	progress.data.settings.left_handed = false
	progress.data.settings.layout = {"pause": [0.0, 1.0], "stats": [2.0, -1.0]}     # the menu corner, and off screen
	game._apply_settings()
	await process_frame
	menu = c.menu_rect(vp)
	for r in [game.hud_top.get_global_rect(), game.btn_pause.get_global_rect()]:
		check(not r.intersects(menu) and Rect2(Vector2.ZERO, vp).encloses(r), "moved buttons stay on screen and clear of the menu")
	c.open_editor()
	await process_frame
	check(c.editor != null and game.btn_pause.modulate.a == 0.0, "Edit layout opens")
	var proxy: Button = c.editor.get_node("proxy_pause")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(400, -300)
	c._proxy_input(drag, proxy)
	check(progress.data.settings.layout.pause is Array, "a drag saves the spot as screen fractions")
	if "--shots" in OS.get_cmdline_user_args():
		await _shot("edit_layout.png")
	key(KEY_ESCAPE)
	check(c.editor == null and game.btn_pause.modulate.a == 1.0, "Esc closes Edit layout")
	progress.data.settings.layout = {}
	game._apply_settings()
	# graphics: Auto measures play and steps down under 45 fps, once per slow window, never up; a lost context -> Low
	game.set_process(false)                 # only the frames below count
	game._fps_t = 0.0
	game._fps_n = 0
	progress._auto_gfx = 0
	progress.gfx_session_drop = 0
	progress.gfx_auto_settled = false
	for i in 60:
		game._gfx_watch(0.1)            # 10 fps for 6 seconds
	check(progress.gfx_level() == 1, "slow start steps Auto down")
	for i in 400:
		game._gfx_watch(1.0 / 60.0)
	check(progress.gfx_level() == 1 and progress.gfx_auto_settled, "fast enough: stays, stops measuring")
	root.get_node("Arcade").webgl_restored.emit()
	check(progress.gfx_level() == 2 and game.get_viewport().scaling_3d_scale < 1.0, "graphics restored on Low, lower 3D resolution")
	progress.gfx_session_min = 0
	progress.gfx_session_drop = 0
	game._apply_settings()
	# the app's pause: pauses a running battle and mutes; resume unmutes, the battle waits for the player
	check(game._can_local_pause(), "local pause allowed in solo")
	root.get_node("Arcade").app_pause.emit()
	check(game.paused and AudioServer.is_bus_mute(0), "app pause pauses and mutes")
	root.get_node("Arcade").app_resume.emit()
	check(game.paused and not AudioServer.is_bus_mute(0), "app resume unmutes, battle stays paused")
	game._set_paused(false)
	# naming: Home, never Title / Main Menu
	var quit_home := false
	for n in game.pause_menu.find_children("*", "Button", true, false):
		var t := str((n as Button).text).to_upper()
		check(not t.contains("MAIN MENU") and not t.contains("TITLE"), "pause menu wording")
		quit_home = quit_home or t == "QUIT TO HOME"
	check(quit_home, "Quit to Home")
	game.queue_free()
	await process_frame


func _shot(name: String) -> void:
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("user://" + name)
	print("SHOT ", ProjectSettings.globalize_path("user://" + name))
