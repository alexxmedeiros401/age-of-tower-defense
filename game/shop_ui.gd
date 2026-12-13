## The store's screens and buttons, drawn with the game's own UI kit (game.gd's _button, _label, _modal, cards...).
## The Shop (Home > SHOP): Heroes, Towers, Maps, Ages, Looks, Power-ups. Direct Fizz offers on locked cards elsewhere,
## the in-battle POWER-UPS panel, the continue after a defeat and the one post-battle bonus. Looks are applied to models
## here too. game.gd only calls in through small hooks; all store rules live in store.gd and run_powers.gd.
##
## Arcade rules kept here: the Fizz flask in a dark pill (#17151F, cream amount) before every Fizz price; a Watch ad
## button only right next to a 150 Fizz button for the same thing, only when ads are available, never in active combat,
## with Arcade.ad_shown() when it appears; rewards only on ok; one pending purchase per item and never an automatic retry;
## no paid offer off the Arcade or online.
extends RefCounted

const Store := preload("res://game/store.gd")
const RunPowers := preload("res://game/run_powers.gd")
const FONT := preload("res://assets/fonts/LilitaOne.woff2")
const FIZZ_BG := Color("#17151F")
const FIZZ_TEXT := Color("#F4F2EA")
const FIZZ_GREEN := Color("#B8F53C")
const SIDEBAR_W := 420.0
const C_OK := Color(0.6, 1.0, 0.6)
const C_DIM := Color(0.7, 0.76, 0.86)
const C_HEAD := Color(1.0, 0.84, 0.42)
const TABS := [["heroes", "HEROES"], ["towers", "TOWERS"], ["maps", "MAPS"], ["ages", "AGES"], ["looks", "LOOKS"], ["powers", "POWER-UPS"]]

var g                              # the game scene (game.gd)
var run: RunPowers                 # this battle's power-ups, checkpoint and continue
var pending := {}                  # key -> true while the app's purchase sheet or an ad is open
var shop_dlg: Control = null
var shop_tab := "heroes"
var shop_era := ""
var power_dlg: Control = null
var power_btn: Button = null
var earned := {}                   # what the last result paid (for the post-battle bonus)
var score_sent := 0                # the highest wave already posted this run
var _last_owned: Array = []
static var _flask: Texture2D = null


func _init(game) -> void:
	g = game
	run = RunPowers.new(g.defs if g.defs is Dictionary else {})
	var a = _arc()
	_last_owned = (a.owned as Array).duplicate() if a != null and "owned" in a else []


func _arc():
	return Store._arcade()


## Paid offers show only in the Arcade, never online (game.gd's _is_online), never in scripted demo runs.
func offers_on() -> bool:
	return Store.available() and not g._is_online() and not g.demo and not g.attract


func ads_on() -> bool:
	return offers_on() and Store.ads_available()


# =================================================================== the Fizz price pill and buttons
static func fizz_icon() -> Texture2D:
	if _flask != null:
		return _flask
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16' width='64' height='64'><path d='M6 1h4v4l4 8a2 2 0 0 1-2 3H4a2 2 0 0 1-2-3l4-8z' fill='#B8F53C'/><path d='M5.2 1h5.6' stroke='#E8FFB0' stroke-width='1.2' stroke-linecap='round'/><circle cx='7' cy='12' r='1' fill='#E8FFB0'/><circle cx='9.6' cy='10.4' r='0.7' fill='#E8FFB0'/></svg>"
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) != OK or img.is_empty():
		img = Image.create(64, 64, false, Image.FORMAT_RGBA8)    # no SVG module: draw the flask by hand
		for y in 64:
			for x in 64:
				var fx := (float(x) + 0.5) / 4.0
				var fy := (float(y) + 0.5) / 4.0
				var inside := (fy >= 1.0 and fy <= 5.0 and fx >= 6.0 and fx <= 10.0) or (fy > 5.0 and fy <= 15.0 and absf(fx - 8.0) <= 2.0 + (fy - 5.0) * 0.5 - (maxf(0.0, fy - 14.0) * 1.5))
				img.set_pixel(x, y, FIZZ_GREEN if inside else Color(0, 0, 0, 0))
	_flask = ImageTexture.create_from_image(img)
	return _flask


static func fizz_text(amount: int) -> String:
	var s := str(absi(amount))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


## The required price pill: the Fizz flask, then the amount in cream, on a dark pill.
func fizz_pill(amount: int, font := 22) -> Control:
	var fs: int = g._fs(font)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = FIZZ_BG
	sb.set_corner_radius_all(999)
	sb.content_margin_left = maxf(6.0, fs * 0.3)
	sb.content_margin_right = maxf(10.0, fs * 0.5)
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	sb.set_border_width_all(2)
	sb.border_color = Color(0.72, 0.96, 0.24, 0.35)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", maxi(3, fs / 6))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	var ic := TextureRect.new()
	ic.texture = fizz_icon()
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(fs * 1.05, fs * 1.05)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var l := Label.new()
	l.text = fizz_text(amount)
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", FIZZ_TEXT)
	l.add_theme_constant_override("outline_size", 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return p


func _pill_w(amount: int, fs: int) -> float:
	return fs * 1.05 + maxf(6.0, fs * 0.3) + maxf(10.0, fs * 0.5) + maxf(3.0, fs / 6.0) + FONT.get_string_size(fizz_text(amount), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 4.0


## A kit button that shows [flask pill] CAPTION. Never says "or watch an ad".
func fizz_button(amount: int, caption: String, font := 24, min_size := Vector2(0, 60), col := Color(0.2, 0.58, 0.18)) -> Button:
	var b: Button = g._button("", col, font)
	var fs: int = g._fs(font)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_bottom = -3
	b.add_child(row)
	row.add_child(fizz_pill(amount, font - 2))
	var w := _pill_w(amount, g._fs(font - 2)) + 34.0
	if caption != "":
		var l: Label = g._label(caption, font, Color.WHITE, 6)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
		w += 10.0 + FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	b.custom_minimum_size = Vector2(maxf(min_size.x, w), maxf(min_size.y, fs * 2.0))
	b.set_meta("fizz", amount)
	return b


## The Watch ad button for exactly the same benefit as the 150 Fizz button beside it. Reports the view (adShown).
func ad_button(item_name: String, font := 24, min_size := Vector2(0, 60)) -> Button:
	var b: Button = g._button("WATCH AD", Color(0.22, 0.42, 0.78), font)
	b.icon = load("res://assets/ui/icon_play.png")
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", int(g._fs(font) * 1.1))
	var fs: int = g._fs(font)
	b.custom_minimum_size = Vector2(maxf(min_size.x, FONT.get_string_size("WATCH AD", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + fs * 2.6), maxf(min_size.y, fs * 2.0))
	b.tooltip_text = "Watch a short ad to get %s" % item_name
	_arc().ad_shown(item_name)
	return b


func _busy(b: Control, on: bool) -> void:
	if b == null or not is_instance_valid(b):
		return
	if b is BaseButton:
		(b as BaseButton).disabled = on
	b.modulate.a = 0.55 if on else 1.0


# =================================================================== purchases
## A permanent item (hero, tower, map, bundle, look). The app asks the player to confirm. One request per item at a
## time; on "owned" the purchases are asked for again; nothing is ever retried by itself.
func buy_permanent(pid: String, price: int, item_name: String, btn: Control = null, done := Callable()) -> void:
	if pending.has(pid) or not offers_on():
		return
	pending[pid] = true
	_busy(btn, true)
	g._sfx("click")
	_arc().spend_fizz(price, item_name, pid, func(ok: bool, reason: String, _data) -> void:
		pending.erase(pid)
		if not is_instance_valid(g):
			return
		var why := reason.split(":")[0]
		if ok:
			_granted(pid, item_name)
		elif why == "owned":
			_arc().refresh_purchases()
			g._toast("You already own %s. Restoring it now." % item_name, C_OK)
		elif why == "error" or why == "unavailable":
			g._toast("The purchase didn't go through. No Fizz was spent.", Color(1, 0.6, 0.45))
		_busy(btn, false)
		if done.is_valid():
			done.call(ok))


func _granted(pid: String, item_name: String) -> void:
	g._sfx("level_up")
	var a = _arc()
	if pid.begins_with("hero_"):
		a.track("hero_unlock")
		var hid := pid.trim_prefix("hero_")
		if not g.started:
			_set_hero(hid)
		g._toast("%s joins you!" % item_name, C_HEAD)
	elif pid.begins_with("tower_"):
		a.track("tower_unlock")
		g._toast("%s blueprint unlocked!" % item_name, C_HEAD)
	elif pid.begins_with("map_"):
		a.track("map_unlock")
		g._toast("%s is open. Good luck!" % item_name, C_HEAD)
	elif pid.begins_with("age_"):
		a.track("bundle_buy")
		g._toast("The whole %s is yours!" % str(Store.BUNDLES[pid].era), C_HEAD)
	elif Store.LOOKS.has(pid):
		a.track("look_buy")
		Store.select(Store.slot_of(pid), pid)
		g._toast("%s equipped!" % item_name, C_HEAD)
	g.toast_t = 3.0


func _set_hero(hid: String) -> void:
	var prog = Store._progress()
	if prog != null:
		prog.set_hero(hid)


## A one-time power-up for this battle (no id: it's spent, never stored). via_ad: the reward ad pays its 150 Fizz.
## The grant runs only on ok, and only if it's still the same battle.
func buy_power(id: String, btn: Control, grant: Callable, via_ad := false) -> void:
	var key := "power_" + id
	if pending.has(key) or not offers_on():
		return
	var p: Dictionary = Store.POWERS[id]
	pending[key] = true
	_busy(btn, true)
	g._sfx("click")
	var hold: bool = g.started
	if hold:
		g.detail_open += 1             # the battle waits while the app's sheet (or the ad) is up
	var sim_ref = g.sim
	var cb := func(ok: bool, reason: String, _data) -> void:
		pending.erase(key)
		if not is_instance_valid(g):
			return
		if hold:
			g.detail_open = maxi(0, g.detail_open - 1)
		if g.sim != sim_ref:
			return                     # a different battle now: nothing to give
		_busy(btn, false)
		if ok:
			_arc().track("powerup_buy")
			grant.call()
		else:
			var why := reason.split(":")[0]
			if why == "error" or (why == "unavailable" and not via_ad):
				g._toast("That didn't go through. No Fizz was spent.", Color(1, 0.6, 0.45))
			elif why == "unavailable":
				g._toast("No ad available right now.", Color(1, 0.75, 0.5))
	if via_ad:
		_arc().watch_ad(str(p.name), "", cb)
	else:
		_arc().spend_fizz(int(p.price), str(p.name), "", cb)


## The app's owned list changed (start-up answer, a purchase, a restore): redraw what shows ownership.
func on_purchases_changed() -> void:
	var a = _arc()
	var now: Array = (a.owned as Array).duplicate() if a != null else []
	now.sort()
	var before := _last_owned.duplicate()
	before.sort()
	if now == before:
		return
	_last_owned = now
	call_deferred("_refresh_open", true)


func _refresh_open(menus := false) -> void:
	if not is_instance_valid(g):
		return
	if shop_dlg != null and is_instance_valid(shop_dlg):
		_build_shop()
	if g.started:
		if g.shop_buttons is Dictionary and not g.shop_buttons.is_empty():
			g._refresh_shop()
	elif menus:
		g._refresh_menus()


# =================================================================== Home: the SHOP button
func menu_button() -> Control:
	var b: Button = g._button("SHOP", Color(0.85, 0.62, 0.12), 26)
	b.icon = fizz_icon()
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 40)
	b.custom_minimum_size = Vector2(0, 62)
	b.tooltip_text = "Heroes, towers, maps, whole ages, looks and power-ups"
	b.pressed.connect(func():
		g._sfx("click")
		open_shop())
	return b


# =================================================================== the Shop
func open_shop(tab := "", era := "") -> void:
	if not offers_on():
		return
	if tab != "":
		shop_tab = tab
	if era != "":
		shop_era = era
	if shop_era == "" or not shop_era in Store.eras():
		shop_era = str(g._era()) if g.started else str(g._map_entry(g._menu_map()).get("era", "Stone Age"))
	if shop_dlg == null or not is_instance_valid(shop_dlg):
		shop_dlg = g._modal(g.ui_root, 0.62)
		shop_dlg.set_meta("full_h", true)
		if g.started:
			g.detail_open += 1
			shop_dlg.tree_exiting.connect(func(): g.detail_open = maxi(0, g.detail_open - 1))
		_arc().track("shop_open")
		_arc().refresh_purchases()          # ownership is asked again whenever the shop opens
	_build_shop()


func _close_shop() -> void:
	if shop_dlg != null and is_instance_valid(shop_dlg):
		shop_dlg.queue_free()
	shop_dlg = null
	if not g.started:
		g._refresh_menus()
	else:
		g._refresh_shop()


func _build_shop() -> void:
	var box: VBoxContainer = shop_dlg.get_meta("box")
	g._clear_box(box)
	box.set_meta("want_w", 1500.0)
	box.add_theme_constant_override("separation", 12)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	box.add_child(head)
	var ttl := HBoxContainer.new()
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_child(g._plaque("SHOP", g._fs(44)))
	head.add_child(ttl)
	var done: Button = g._button("DONE", Color(0.2, 0.58, 0.18), 30)
	done.custom_minimum_size = Vector2(200, 64)
	done.pressed.connect(func():
		g._sfx("click")
		_close_shop())
	head.add_child(done)
	g._close_with(shop_dlg, done)
	var tabs := HFlowContainer.new()
	tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 8)
	box.add_child(tabs)
	for t in TABS:
		var tb: Button = g._button(str(t[1]), Color(0.2, 0.36, 0.6), 20)
		g._skin_button(tb, "tab_on" if t[0] == shop_tab else "tab_off")
		tb.custom_minimum_size = Vector2(212, 54)
		var key := str(t[0])
		tb.pressed.connect(func():
			if key == shop_tab:
				return
			g._sfx("click")
			shop_tab = key
			_build_shop())
		tabs.add_child(tb)
	match shop_tab:
		"heroes", "towers", "maps":
			_era_tabs(box)
			var cards := HFlowContainer.new()
			cards.alignment = FlowContainer.ALIGNMENT_CENTER
			cards.add_theme_constant_override("h_separation", 16)
			cards.add_theme_constant_override("v_separation", 16)
			box.add_child(cards)
			if shop_tab == "heroes":
				_hero_cards(cards)
			elif shop_tab == "towers":
				_tower_cards(cards)
			else:
				_map_cards(cards)
		"ages":
			_ages_page(box)
		"looks":
			_looks_page(box)
		"powers":
			_powers_page(box)
	var foot: Label = g._label("Everything here (except Looks and power-ups) can also be earned by playing. Purchases stay with your Homebrew account.", 17, C_DIM, 4)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(foot)
	shop_dlg.get_parent().move_child(shop_dlg, -1)


func _era_tabs(box: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	for era in Store.eras():
		var b: Button = g._button(era.to_upper(), Color(0.2, 0.36, 0.6), 16)
		g._skin_button(b, "tab_on" if era == shop_era else "tab_off")
		b.custom_minimum_size = Vector2(236, 44)
		b.clip_text = true
		var e := str(era)
		b.pressed.connect(func():
			if e == shop_era:
				return
			g._sfx("click")
			shop_era = e
			_build_shop())
		grid.add_child(b)


func _card(w := 300.0, hi := false) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", g._card_sb("card_hi" if hi else "card", 16))
	card.custom_minimum_size = Vector2(w, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	v.set_meta("card", card)
	return v


func _centered(text: String, size: int, col: Color, outline := 5) -> Label:
	var l: Label = g._label(text, size, col, outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _owned_tag(text := "OWNED") -> Control:
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(0, 60)
	c.add_child(g._label(text, 26, C_OK, 6))
	return c


# ---------------------------------------------------------------- heroes
func _hero_cards(cards: HFlowContainer) -> void:
	var hs: Dictionary = g.defs.heroes.heroes
	var prog = Store._progress()
	for hid in hs:
		var hd: Dictionary = hs[hid]
		if str(hd.era) != shop_era:
			continue
		var has: bool = prog.hero_owned(hid)
		var v := _card(320, has)
		cards.add_child(v.get_meta("card"))
		var face: TextureRect = g._icon(g._face_tex(hid), 150)
		face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if not has:
			face.modulate = Color(0.62, 0.62, 0.68)
		v.add_child(face)
		v.add_child(_centered(str(hd.name), 26, Color.WHITE, 7))
		v.add_child(_centered("%s  -  %s" % [str(hd.title), str(hd.ability.name)], 18, C_HEAD, 4))
		var bl := _centered(str(hd.get("blurb", "")), 16, C_DIM, 4)
		bl.custom_minimum_size = Vector2(290, 66)
		bl.max_lines_visible = 3
		bl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(bl)
		var det: Button = g._button("DETAILS", Color(0.3, 0.36, 0.5), 20)
		det.custom_minimum_size = Vector2(0, 50)
		det.pressed.connect(func():
			g._sfx("click")
			g._hero_detail(hid, VBoxContainer.new()))
		v.add_child(det)
		if Store.hero_price(hid) == 0:
			v.add_child(_owned_tag("FREE"))
			continue
		if has:
			v.add_child(_owned_tag())
			continue
		var b := fizz_button(Store.hero_price(hid), "UNLOCK", 24, Vector2(290, 62))
		b.pressed.connect(func(): buy_permanent(Store.hero_pid(hid), Store.hero_price(hid), str(hd.name), b))
		v.add_child(b)
		var shards: int = prog.hero_cost(hd, hs)
		v.add_child(_centered("or %d Time Shards%s" % [shards, "" if prog.hero_available(hd) else " once %s is open" % g._the_era(str(hd.era))], 16, Color(0.82, 0.74, 1.0), 4))


# ---------------------------------------------------------------- towers
func _tower_cards(cards: HFlowContainer) -> void:
	var prog = Store._progress()
	for tid in prog.era_towers(shop_era):
		var d: Dictionary = g.defs.towers[tid]
		var has: bool = prog.tower_access(tid)
		var v := _card(320, has)
		cards.add_child(v.get_meta("card"))
		var ic: TextureRect = g._icon(g._icon_tex(tid), 120)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if not has:
			ic.modulate = Color(0.62, 0.62, 0.68)
		v.add_child(ic)
		v.add_child(_centered(str(d.name), 26, Color.WHITE, 7))
		v.add_child(_centered("%s  -  %d gold to build" % [str(d.lineage), int(d.cost)], 18, Color(1, 0.8, 0.5), 4))
		v.add_child(_centered("Works on %s maps" % shop_era, 16, C_DIM, 4))
		var det: Button = g._button("DETAILS", Color(0.3, 0.36, 0.5), 20)
		det.custom_minimum_size = Vector2(0, 50)
		det.pressed.connect(func():
			g._sfx("click")
			g._tower_detail(tid))
		v.add_child(det)
		if Store.tower_price(tid) == 0:
			v.add_child(_owned_tag("FREE STARTER"))
			continue
		if has:
			v.add_child(_owned_tag("UNLOCKED"))
			if not prog.tower_unlocked(tid):
				v.add_child(_centered("Unlock it with Scrap too for this age's tech bonus.", 15, Color(0.6, 0.9, 1.0), 4))
			continue
		var b := fizz_button(Store.tower_price(tid), "GET BLUEPRINT", 22, Vector2(290, 62))
		b.pressed.connect(func(): buy_permanent(Store.tower_pid(tid), Store.tower_price(tid), str(d.name), b))
		v.add_child(b)
		v.add_child(_centered("or %d %s Scrap" % [prog.tower_scrap_cost(tid), shop_era], 16, Color(0.75, 0.85, 0.95), 4))


# ---------------------------------------------------------------- maps
func _map_cards(cards: HFlowContainer) -> void:
	var prog = Store._progress()
	for m in Store.maps():
		if str(m.era) != shop_era:
			continue
		var mid := str(m.id)
		var has: bool = prog.can_play(mid)
		var v := _card(380, has)
		cards.add_child(v.get_meta("card"))
		var th := TextureRect.new()
		th.texture = g._menu_ground(mid)
		th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		th.custom_minimum_size = Vector2(350, 170)
		if not has:
			th.modulate = Color(0.5, 0.5, 0.55)
		v.add_child(th)
		v.add_child(_centered(str(m.name), 28, Color.WHITE, 7))
		v.add_child(_centered("%s  -  map %d of %d" % [str(m.difficulty).to_upper(), g.map_order.find(mid) + 1, g.map_order.size()], 18, C_HEAD, 4))
		var bl := _centered(str(m.blurb), 16, C_DIM, 4)
		bl.custom_minimum_size = Vector2(350, 60)
		bl.max_lines_visible = 3
		bl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(bl)
		if Store.map_price(mid) == 0:
			v.add_child(_owned_tag("FREE"))
		elif has:
			v.add_child(_owned_tag("PLAYABLE"))
		else:
			var b := fizz_button(Store.map_price(mid), "PLAY IT NOW", 22, Vector2(350, 62))
			b.pressed.connect(func(): buy_permanent(Store.map_pid(mid), Store.map_price(mid), str(m.name), b))
			v.add_child(b)
			v.add_child(_centered("or win the map before it. Stars and the next map still come from winning.", 15, C_DIM, 4))
		if has and not g.started:
			var go: Button = g._button("PLAY", Color(0.2, 0.58, 0.18), 24)
			go.custom_minimum_size = Vector2(0, 56)
			go.pressed.connect(func():
				g._sfx("click")
				prog.save()
				_travel(mid))
			v.add_child(go)


func _travel(mid: String) -> void:
	var prog = Store._progress()
	prog.current_map = mid
	var packs = g.get_node_or_null("/root/Packs")
	if packs != null:
		packs.travel()


# ---------------------------------------------------------------- ages (bundles)
func _ages_page(box: VBoxContainer) -> void:
	var intro := _centered("Complete an age: every hero, tower blueprint and map of that age in one go. Items you already have are taken off the price.", 19, C_DIM)
	box.add_child(intro)
	var prog = Store._progress()
	for era in Store.eras():
		var bid := Store.bundle_for(era)
		if bid == "":
			continue
		var offer := Store.bundle_offer(bid)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", g._card_sb("card_hi" if offer.state != "complete" and era == shop_era else "card", 14))
		box.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		row.add_child(h)
		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_theme_constant_override("separation", 4)
		h.add_child(left)
		var t: Label = g._label("%d.  %s" % [Store.eras().find(era) + 1, era.to_upper()], 28, C_HEAD, 7)
		left.add_child(t)
		var icons := HFlowContainer.new()
		icons.add_theme_constant_override("h_separation", 6)
		icons.add_theme_constant_override("v_separation", 6)
		left.add_child(icons)
		for pid in Store.BUNDLES[bid].items:
			icons.add_child(_item_chip(pid, Store.has_item(pid, prog)))
		var right := VBoxContainer.new()
		right.alignment = BoxContainer.ALIGNMENT_CENTER
		right.custom_minimum_size = Vector2(380, 0)
		right.add_theme_constant_override("separation", 4)
		h.add_child(right)
		match str(offer.state):
			"complete":
				right.add_child(_owned_tag("COLLECTION COMPLETE"))
			"single":
				var it := Store.item(str(offer.pid))
				right.add_child(_centered("One item left: %s" % str(it.get("name", "")), 18, C_DIM, 4))
				var b1 := fizz_button(int(offer.price), "GET IT", 24, Vector2(360, 64))
				b1.pressed.connect(func(): buy_permanent(str(offer.pid), int(offer.price), str(it.get("name", "")), b1))
				right.add_child(b1)
			_:
				right.add_child(_centered("%d items  -  worth %s Fizz separately" % [(offer.missing as Array).size(), fizz_text(int(offer.value))], 17, C_DIM, 4))
				var b2 := fizz_button(int(offer.price), "COMPLETE THIS AGE", 22, Vector2(360, 64), Color(0.85, 0.62, 0.12))
				b2.pressed.connect(func(): buy_permanent(bid, int(offer.price), "Complete the %s" % era, b2))
				right.add_child(b2)


## A small picture of a bundle item, with a green tick when the player already has it.
func _item_chip(pid: String, has: bool) -> Control:
	var it := Store.item(pid)
	var c := Control.new()
	c.custom_minimum_size = Vector2(76, 76)
	c.tooltip_text = str(it.get("name", pid)) + ("  (yours)" if has else "")
	var tex: Texture2D
	match str(it.get("kind", "")):
		"hero":
			tex = g._face_tex(str(it.id))
		"tower":
			tex = g._icon_tex(str(it.id))
		_:
			tex = g._menu_ground(str(it.get("id", "")))
	var bg := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.9)
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.4, 0.9, 0.4) if has else Color(0.55, 0.45, 0.25)
	bg.add_theme_stylebox_override("panel", sb)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if str(it.get("kind", "")) == "map" else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = 5
	tr.offset_top = 5
	tr.offset_right = -5
	tr.offset_bottom = -5
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate = Color(1, 1, 1, 0.55) if has else Color.WHITE
	c.add_child(tr)
	if has:
		var tick: Label = g._label("✓", 28, C_OK, 8)
		tick.position = Vector2(48, 36)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tick)
	return c


# ---------------------------------------------------------------- looks
func _looks_page(box: VBoxContainer) -> void:
	box.add_child(_centered("Looks change how things appear, never how they fight. Equip the ones you own here.", 19, C_DIM))
	for sec in [["skin", "HERO SKINS"], ["towers", "TOWER SETS"], ["portal", "PORTAL EFFECTS"], ["banner", "BANNERS"]]:
		box.add_child(g._section_head(str(sec[1])))
		var cards := HFlowContainer.new()
		cards.alignment = FlowContainer.ALIGNMENT_CENTER
		cards.add_theme_constant_override("h_separation", 16)
		cards.add_theme_constant_override("v_separation", 16)
		box.add_child(cards)
		for lid in Store.looks_of(str(sec[0])):
			_look_card(cards, lid)


func _look_card(cards: HFlowContainer, lid: String) -> void:
	var d: Dictionary = Store.LOOKS[lid]
	var owned := Store.owns_look(lid)
	var slot := Store.slot_of(lid)
	var on := Store.selected(slot) == lid
	var v := _card(300, on)
	cards.add_child(v.get_meta("card"))
	v.add_child(_look_swatch(lid, Vector2(270, 130)))
	var title := str(d.name)
	match str(d.kind):
		"skin":
			title = "%s  -  %s" % [g._short_name(str(g.defs.heroes.heroes[str(d.hero)].name)), title]
	v.add_child(_centered(title, 22, Color.WHITE, 6))
	var sub := {"skin": "New colours for this hero", "towers": "Every %s tower in new colours" % str(d.get("era", "")),
		"portal": "Recolours the time portal's vortex", "banner": "Gold wave and victory banners"}
	v.add_child(_centered(str(sub.get(str(d.kind), "")), 16, C_DIM, 4))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var pv: Button = g._button("PREVIEW", Color(0.3, 0.36, 0.5), 18)
	pv.custom_minimum_size = Vector2(120, 56)
	pv.pressed.connect(func():
		g._sfx("click")
		_preview_look(lid))
	row.add_child(pv)
	if owned:
		var eq: Button = g._button("EQUIPPED" if on else "EQUIP", Color(0.85, 0.62, 0.12) if on else Color(0.2, 0.58, 0.18), 20)
		eq.custom_minimum_size = Vector2(150, 56)
		eq.tooltip_text = "Tap again to take it off" if on else ""
		eq.pressed.connect(func():
			g._sfx("click")
			Store.select(slot, "" if on else lid)
			_build_shop())
		row.add_child(eq)
	else:
		var b := fizz_button(int(d.price), "BUY", 20, Vector2(150, 56))
		b.pressed.connect(func(): buy_permanent(lid, int(d.price), str(d.name), b))
		row.add_child(b)


## A cheap 2D picture of a look (the hero's face or the age's towers tinted, the portal's colours, the gold banner).
func _look_swatch(lid: String, size: Vector2) -> Control:
	var d: Dictionary = Store.LOOKS[lid]
	var holder := Control.new()
	holder.custom_minimum_size = size
	holder.clip_contents = true
	var bg := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16)
	sb.set_corner_radius_all(14)
	bg.add_theme_stylebox_override("panel", sb)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(bg)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 4)
	holder.add_child(row)
	match str(d.kind):
		"skin":
			var plain: TextureRect = g._icon(g._face_tex(str(d.hero)), int(size.y) - 14)
			plain.modulate = Color(1, 1, 1, 0.5)
			row.add_child(plain)
			row.add_child(g._label("→", 30, C_HEAD, 6))
			var tinted: TextureRect = g._icon(g._face_tex(str(d.hero)), int(size.y) - 14)
			tinted.modulate = _mul(d)
			row.add_child(tinted)
		"towers":
			var prog = Store._progress()
			for tid in prog.era_towers(str(d.era)):
				var ic: TextureRect = g._icon(g._icon_tex(tid), int(minf(size.y - 20, (size.x - 20) / 4.0)))
				ic.modulate = _mul(d)
				row.add_child(ic)
		"portal":
			var cc := CenterContainer.new()
			cc.set_anchors_preset(Control.PRESET_FULL_RECT)
			holder.add_child(cc)
			cc.add_child(_portal_disc(d, size.y - 12))
		"banner":
			var c: Array = d.col
			var l: Label = g._label("WAVE 7", 54, Color(c[0], c[1], c[2]), 14)
			var o: Array = d.outline
			l.add_theme_color_override("font_outline_color", Color(o[0], o[1], o[2]))
			row.add_child(l)
	return holder


func _mul(d: Dictionary) -> Color:
	var m: Array = d.get("mul", [1, 1, 1])
	var a: Array = d.get("add", [0, 0, 0])
	return Color(minf(1.0, m[0] + a[0] * 2.0), minf(1.0, m[1] + a[1] * 2.0), minf(1.0, m[2] + a[2] * 2.0))


## The portal's swirl in the look's colours, turning (the same swirl texture the battle's vortex uses).
func _portal_disc(d: Dictionary, s: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(s, s)
	var cols: Array = d.cols
	for i in cols.size():
		var tr := TextureRect.new()
		tr.texture = g._swirl_tex()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		var k := 1.0 - 0.12 * i
		tr.size = Vector2(s, s) * k
		tr.position = Vector2(s, s) * (1.0 - k) * 0.5
		tr.pivot_offset = tr.size * 0.5
		var cv: Array = cols[i]
		tr.modulate = Color(cv[0], cv[1], cv[2], cv[3])
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		tr.material = mat
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tr)
		var tw := tr.create_tween().set_loops()
		tw.tween_property(tr, "rotation", TAU * (1.0 if i % 2 == 0 else -1.0), 4.0 + i).from(0.0)
	return c


func _preview_look(lid: String) -> void:
	var d: Dictionary = Store.LOOKS[lid]
	var dlg: Control = g._modal(g.ui_root, 0.7)
	var box: VBoxContainer = dlg.get_meta("box")
	box.set_meta("want_w", 900.0)
	box.add_theme_constant_override("separation", 12)
	if g.started:
		g.detail_open += 1
		dlg.tree_exiting.connect(func(): g.detail_open = maxi(0, g.detail_open - 1))
	g._on_close(dlg, func():
		g._sfx("click")
		dlg.queue_free())
	box.add_child(g._title_bar(str(d.name).to_upper(), 44))
	var stage := HBoxContainer.new()
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_theme_constant_override("separation", 24)
	box.add_child(stage)
	match str(d.kind):
		"skin", "towers":
			var path := ""
			if str(d.kind) == "skin":
				path = "res://assets/heroes/%s.glb" % str(d.hero)
			else:
				var ts: Array = Store._progress().era_towers(str(d.era))
				path = "res://assets/towers/%s.glb" % str(ts[ts.size() - 1])
			for with_look in [false, true]:
				var col := VBoxContainer.new()
				col.add_child(_centered("NOW" if not with_look else "WITH THIS LOOK", 20, C_HEAD, 5))
				var svc: SubViewportContainer = g._model_viewer(path, Vector2(360, 420))
				if with_look:
					tint_viewer(svc, lid)
				col.add_child(svc)
				stage.add_child(col)
		_:
			stage.add_child(_look_swatch(lid, Vector2(640, 300)))
	var close: Button = g._button("CLOSE", Color(0.18, 0.27, 0.43), 26)
	close.custom_minimum_size = Vector2(240, 72)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func():
		g._sfx("click")
		dlg.queue_free())
	box.add_child(close)


# ---------------------------------------------------------------- power-ups (information; they're used in battle)
func _powers_page(box: VBoxContainer) -> void:
	box.add_child(_centered("Power-ups are for solo battles. Use them from the POWER-UPS button during a battle: they work right away, for that battle only, and are never stored. A battle that uses one doesn't post a leaderboard score.", 19, C_DIM))
	var cards := HFlowContainer.new()
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("h_separation", 14)
	cards.add_theme_constant_override("v_separation", 14)
	box.add_child(cards)
	var when := {"pre": "Before wave 1", "combat": "While robots attack", "break": "Between waves", "any": "Any time in battle",
		"defeat": "After a defeat", "results": "After a battle"}
	for id in Store.POWERS:
		var p: Dictionary = Store.POWERS[id]
		var v := _card(340)
		cards.add_child(v.get_meta("card"))
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		v.add_child(top)
		var nm: Label = g._label(str(p.name), 24, Color.WHITE, 6)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nm)
		top.add_child(fizz_pill(int(p.price), 20))
		v.add_child(g._label(str(when.get(str(p.when), "")).to_upper(), 16, C_HEAD, 4))
		var ds: Label = g._label(str(p.desc), 17, C_DIM, 4)
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.custom_minimum_size = Vector2(300, 0)
		v.add_child(ds)


# =================================================================== offers on cards elsewhere
## Under a locked hero in the hero picker: the direct Fizz offer, next to the Time Shard price.
func hero_tile_offer(tile: Control, hid: String, picker_box: Control, size := Vector2(150, 52)) -> void:
	if not offers_on() or Store._progress().hero_owned(hid) or Store.hero_price(hid) == 0:
		return
	var b := fizz_button(Store.hero_price(hid), "", 18, size)
	b.tooltip_text = "Unlock now with Fizz"
	var name := str(g.defs.heroes.heroes[hid].name)
	b.pressed.connect(func(): buy_permanent(Store.hero_pid(hid), Store.hero_price(hid), name, b, func(ok):
		if ok and is_instance_valid(picker_box):
			g._refresh_hero_pickers(picker_box)))
	tile.add_child(b)


## On a locked hero's detail card: UNLOCK NOW for Fizz beside the Time Shard button.
func hero_detail_offer(row: Control, hid: String, picker_box: Control, dlg: Control) -> void:
	if not offers_on() or Store._progress().hero_owned(hid) or Store.hero_price(hid) == 0:
		return
	var name := str(g.defs.heroes.heroes[hid].name)
	var b := fizz_button(Store.hero_price(hid), "UNLOCK NOW", 28, Vector2(380, 92))
	b.pressed.connect(func(): buy_permanent(Store.hero_pid(hid), Store.hero_price(hid), name, b, func(ok):
		if ok:
			if is_instance_valid(dlg):
				dlg.queue_free()
			if is_instance_valid(picker_box):
				g._refresh_hero_pickers(picker_box)))
	row.add_child(b)
	row.move_child(b, 1)


## Under a locked tower in the Towers (Workshop) screen.
func workshop_offer(v: Control, tid: String, reopen: Callable) -> void:
	var prog = Store._progress()
	if not offers_on() or Store.tower_price(tid) == 0:
		return
	if prog.tower_access(tid):
		if not prog.tower_unlocked(tid):
			v.add_child(_centered("Blueprint owned. Unlock with Scrap for the tech bonus.", 15, Color(0.6, 0.9, 1.0), 4))
		return
	var b := fizz_button(Store.tower_price(tid), "GET NOW", 20, Vector2(270, 54))
	var name := str(g.defs.towers[tid].name)
	b.pressed.connect(func(): buy_permanent(Store.tower_pid(tid), Store.tower_price(tid), name, b, func(ok):
		if ok:
			reopen.call()))
	v.add_child(b)


## On a tower's detail card when the player can't build it yet.
func tower_detail_offer(box: Control, tid: String) -> void:
	var prog = Store._progress()
	if not offers_on() or Store.tower_price(tid) == 0 or prog.tower_access(tid):
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var era := str(g.defs.towers[tid].era)
	var b := fizz_button(Store.tower_price(tid), "GET BLUEPRINT", 24, Vector2(340, 66))
	var name := str(g.defs.towers[tid].name)
	b.pressed.connect(func(): buy_permanent(Store.tower_pid(tid), Store.tower_price(tid), name, b, func(ok):
		if ok and is_instance_valid(row):
			row.queue_free()))
	row.add_child(b)
	row.add_child(g._label("or %d %s Scrap. Built with battle gold as usual." % [prog.tower_scrap_cost(tid), era], 19, C_DIM, 4))


## Under a locked map card in map select.
func map_card_offer(v: Control, mid: String) -> void:
	if not offers_on() or Store.map_price(mid) == 0 or Store._progress().can_play(mid):
		return
	# The buy button takes the place of the card's greyed LOCKED button, so it stays in view.
	var last: Node = v.get_child(v.get_child_count() - 1) if v.get_child_count() > 0 else null
	if last is Button and (last as Button).disabled:
		(last as Button).visible = false
	var b := fizz_button(Store.map_price(mid), "PLAY IT NOW", 24, Vector2(0, 66))
	var name := str(g._map_entry(mid).get("name", mid))
	b.pressed.connect(func(): buy_permanent(Store.map_pid(mid), Store.map_price(mid), name, b))
	v.add_child(b)


## A locked tower tapped in battle, without the Scrap to unlock it: offer the blueprint (permanent, no ad).
func battle_tower_offer(tid: String) -> void:
	var prog = Store._progress()
	if not offers_on() or Store.tower_price(tid) == 0 or prog.tower_access(tid):
		return
	var d: Dictionary = g.defs.towers[tid]
	var dlg: Control = g._modal(g.ui_root, 0.6)
	var box: VBoxContainer = dlg.get_meta("box")
	box.set_meta("want_w", 900.0)
	box.add_theme_constant_override("separation", 14)
	g.detail_open += 1
	dlg.tree_exiting.connect(func(): g.detail_open = maxi(0, g.detail_open - 1))
	g._on_close(dlg, func():
		g._sfx("click")
		dlg.queue_free())
	box.add_child(g._title_bar(str(d.name).to_upper(), 44))
	var ic: TextureRect = g._icon(g._icon_tex(tid), 140)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(ic)
	box.add_child(_centered("Get the %s blueprint now and build it for %d gold, in this battle and every %s map. Or unlock it with %d %s Scrap." % [str(d.name), int(d.cost), str(d.era), prog.tower_scrap_cost(tid), str(d.era)], 22, Color(0.85, 0.9, 0.97)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var b := fizz_button(Store.tower_price(tid), "GET BLUEPRINT", 26, Vector2(380, 80))
	b.pressed.connect(func(): buy_permanent(Store.tower_pid(tid), Store.tower_price(tid), str(d.name), b, func(ok):
		if ok and is_instance_valid(dlg):
			dlg.queue_free()))
	row.add_child(b)
	var back: Button = g._button("NOT NOW", Color(0.2, 0.28, 0.43), 26)
	back.custom_minimum_size = Vector2(220, 80)
	back.pressed.connect(func():
		g._sfx("click")
		dlg.queue_free())
	row.add_child(back)


# =================================================================== battle: the POWER-UPS button and panel
func build_hud(root: Control) -> void:
	power_btn = g._button("POWER-UPS", Color(0.85, 0.62, 0.12), 24)
	power_btn.icon = fizz_icon()
	power_btn.expand_icon = true
	power_btn.add_theme_constant_override("icon_max_width", 36)
	power_btn.anchor_left = 1.0
	power_btn.anchor_right = 1.0
	power_btn.offset_left = -SIDEBAR_W - 380
	power_btn.offset_right = -SIDEBAR_W - 124
	power_btn.offset_top = 16
	power_btn.offset_bottom = 100
	power_btn.tooltip_text = "Solo power-ups for this battle"
	power_btn.visible = false
	power_btn.pressed.connect(func():
		g._sfx("click")
		open_powers())
	root.add_child(power_btn)


func tick_hud() -> void:
	if power_btn == null:
		return
	var show: bool = offers_on() and g.started and not g.paused and not g.overlay.visible and g.detail_open == 0 and not g.sim.match_over()
	power_btn.visible = show
	if show:
		var fresh: bool = run.why_not("salvage", g.sim) == ""        # before wave 1: the Salvage Drop is waiting
		power_btn.modulate = Color.WHITE.lerp(Color(1.3, 1.25, 0.9), (0.5 + 0.5 * sin(g.time_s * 4.0)) if fresh else 0.0)


func open_powers() -> void:
	if not offers_on():
		return
	if power_dlg != null and is_instance_valid(power_dlg):
		power_dlg.queue_free()
	power_dlg = g._modal(g.ui_root, 0.55)
	g.detail_open += 1
	var dlg := power_dlg
	dlg.tree_exiting.connect(func(): g.detail_open = maxi(0, g.detail_open - 1))
	g._on_close(dlg, func():
		g._sfx("click")
		dlg.queue_free())
	_build_powers()


func _build_powers() -> void:
	var box: VBoxContainer = power_dlg.get_meta("box")
	g._clear_box(box)
	box.set_meta("want_w", 1320.0)
	box.add_theme_constant_override("separation", 12)
	box.add_child(g._title_bar("POWER-UPS", 46))
	var sub := _centered("Boosts for this battle only, used the moment you get them. The battle is paused while this is open. A battle that uses a power-up won't post a leaderboard score.", 19, C_DIM)
	box.add_child(sub)
	var cards := HFlowContainer.new()
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("h_separation", 14)
	cards.add_theme_constant_override("v_separation", 14)
	box.add_child(cards)
	for id in Store.BATTLE_POWERS:
		var p: Dictionary = Store.POWERS[id]
		if bool(p.get("cloak_only", false)) and not run.cloaked_map:
			continue
		var why := run.why_not(id, g.sim)
		var v := _card(400, why == "")
		cards.add_child(v.get_meta("card"))
		v.add_child(g._label(str(p.name).to_upper(), 26, C_HEAD if why == "" else Color(0.75, 0.75, 0.8), 7))
		var ds: Label = g._label(str(p.desc), 18, Color(0.86, 0.9, 0.96), 4)
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.custom_minimum_size = Vector2(360, 52)
		ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(ds)
		var st: Label = g._label("READY" if why == "" else why.to_upper(), 16, C_OK if why == "" else Color(1, 0.7, 0.5), 4)
		v.add_child(st)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		var b := fizz_button(int(p.price), "USE", 22, Vector2(170, 58))
		b.disabled = why != ""
		if why != "":
			b.modulate.a = 0.55
		var pid := str(id)
		b.pressed.connect(func(): buy_power(pid, b, func(): _use_power(pid)))
		row.add_child(b)
		if why == "" and ads_on() and run.ad_ok(pid, g.sim):
			var ab := ad_button(str(p.name), 22, Vector2(170, 58))
			ab.pressed.connect(func(): buy_power(pid, ab, func(): _use_power(pid), true))
			row.add_child(ab)
	var back: Button = g._button("BACK TO THE FIGHT", Color(0.2, 0.58, 0.18), 28)
	back.custom_minimum_size = Vector2(420, 80)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func():
		g._sfx("click")
		power_dlg.queue_free())
	box.add_child(back)


## The purchase came back ok: apply it now and show it.
func _use_power(id: String) -> void:
	var s = g.sim
	if not run.apply(id, s):
		g._toast("Couldn't use that right now. Contact Homebrew support if Fizz was spent.", Color(1, 0.6, 0.45))
		return
	if power_dlg != null and is_instance_valid(power_dlg):
		power_dlg.queue_free()
	var p: Dictionary = Store.POWERS[id]
	g._sfx("upgrade")
	g._banner(str(p.name).to_upper(), C_HEAD)
	match id:
		"salvage":
			g._toast("+%d gold!" % Store.SALVAGE_GOLD, Color(1.0, 0.82, 0.22))
		"time_brake":
			for e in s.enemies:
				if e.alive:
					g._ring_fx(g._v3(e.pos, 0.3), 0.9, Color(0.5, 0.8, 1.0), 0.5)
			g._toast("Robots slowed for %d seconds" % int(Store.BRAKE_SECS), Color(0.6, 0.85, 1.0))
		"rift_beacon":
			g._toast("Cloaked robots revealed for %d seconds" % int(Store.BEACON_SECS), Color(0.85, 0.6, 1.0))
		"forge_spark":
			for t in s.towers:
				g._ring_fx(g._v3(t.pos, 0.3), 1.2, Color(1.0, 0.6, 0.2), 0.5)
			g._toast("Towers +%d%% attack speed for %d seconds" % [int(Store.SPARK_SPEED * 100), int(Store.SPARK_SECS)], Color(1.0, 0.7, 0.35))
		"field_engineer":
			g._toast("Your next upgrade costs up to %d gold less" % Store.ENGINEER_CREDIT, C_OK)
			if g.selected != -1:
				g._show_tower_panel(g.selected)
		"gate_shield":
			g._toast("Gate Shield up: the next %d lives are covered" % Store.SHIELD_LIVES, Color(0.6, 0.9, 1.0))
		"recall":
			g._toast("Robots pulled back!", Color(0.85, 0.6, 1.0))
	g.toast_t = 3.0


## Power-up events from the sim (Gate Shield soaking a leak).
func on_event(ev: Dictionary) -> void:
	if str(ev.get("e", "")) == "shielded":
		g._toast("Gate Shield absorbed %d %s  (%d left)" % [int(ev.lives), "life" if int(ev.lives) == 1 else "lives", int(ev.left)], Color(0.6, 0.9, 1.0))


# =================================================================== the checkpoint and the continue after a defeat
func note_wave_start() -> void:
	if g.attract or g.demo:
		return
	run.note_wave_start(g.sim, {"waves_cleared": g.waves_cleared})


## The base fell: offer the one continue before the defeat is settled. False when there's nothing to offer.
func offer_continue() -> bool:
	if not offers_on() or g.test_mode or not run.can_continue():
		return false
	var dlg: Control = g._modal(g.ui_root, 0.72)
	var box: VBoxContainer = dlg.get_meta("box")
	box.set_meta("want_w", 1000.0)
	box.add_theme_constant_override("separation", 16)
	var give_up := func():
		g._sfx("click")
		dlg.queue_free()
		g._show_overlay(false)
	g._on_close(dlg, give_up)
	box.add_child(g._title_bar("THE BASE HAS FALLEN", 52))
	box.add_child(_centered("WAVE REWIND", 34, C_HEAD, 9))
	box.add_child(_centered("Go back to the start of wave %d, exactly as it was before it began: the same towers, gold and lives." % run.checkpoint_wave, 24, Color(0.88, 0.92, 0.98)))
	box.add_child(_centered("One continue per battle. A continued battle doesn't post a leaderboard score.", 18, C_DIM, 4))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var p: Dictionary = Store.POWERS.rewind
	var b := fizz_button(int(p.price), "CONTINUE", 28, Vector2(330, 88))
	var sim_ref = g.sim
	var grant := func():
		if g.sim != sim_ref or not g.sim.match_over() or not run.can_continue():
			return
		dlg.queue_free()
		_rewind()
	b.pressed.connect(func(): buy_power("rewind", b, grant))
	row.add_child(b)
	if ads_on():
		var ab := ad_button(str(p.name), 28, Vector2(300, 88))
		ab.pressed.connect(func(): buy_power("rewind", ab, grant, true))
		row.add_child(ab)
	var gu: Button = g._button("GIVE UP", Color(0.55, 0.26, 0.18), 26)
	gu.custom_minimum_size = Vector2(220, 74)
	gu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	gu.pressed.connect(give_up)
	box.add_child(gu)
	return true


func _rewind() -> void:
	var extra := run.rewind(g.sim)
	if extra.is_empty() and not run.continue_used:
		return
	_arc().track("rewind_used")
	reset_battle_visuals()
	g.waves_cleared = int(extra.get("waves_cleared", g.waves_cleared))
	g.auto_t = -1.0
	g._banner("REWIND", Color(0.6, 0.9, 1.0))
	g._toast("Back to the start of wave %d. Make it count!" % run.checkpoint_wave, Color(0.6, 0.9, 1.0))
	g.toast_t = 4.0
	g._sfx("level_up")


## The sim jumped back: rebuild the robots, towers and hero on the field from it.
func reset_battle_visuals() -> void:
	g._cancel_placing()
	g._deselect()
	for d in [g.enemy_nodes, g.proj_nodes, g.tower_nodes]:
		for id in d:
			if is_instance_valid(d[id]):
				(d[id] as Node).queue_free()
		d.clear()
	g._doomed.clear()
	g._atk_pending.clear()
	for t in g.sim.towers:
		g._spawn_tower_node(t)
	if g.sim.hero != null:
		g._spawn_hero_node()
	g._refresh_shop()
	g._refresh_wave_preview()


# =================================================================== results: the leaderboard and the one bonus
## One comparable score per finished solo run: the highest wave reached, only without power-ups or a continue.
func submit_score() -> void:
	if g.demo or g.test_mode or g.attract or g._is_online() or run.assisted:
		return
	var w: int = g.sim.wave
	if w <= score_sent:
		return
	score_sent = w
	_arc().submit_score(w)


## What _award just paid (combat shards exclude the first-clear bonus and hero level-up shards).
func note_award(scrap: int, combat_shards: int, hero_xp: int, legacy_xp := 0) -> void:
	earned = {"scrap": scrap, "shards": combat_shards, "hero_xp": hero_xp, "legacy_xp": legacy_xp}


func _hero_room(hid: String) -> int:
	var prog = Store._progress()
	var total := 0
	for n in prog.workshop.hero_levels.need:
		total += int(n)
	return maxi(0, total - prog.hero_xp(hid))


## On the results' last page: one opt-in bonus for this result, with the exact amount. Zero-value offers are hidden.
func results_bonus(box: VBoxContainer) -> void:
	if not offers_on() or g.test_mode or run.bonus_taken != "":
		return
	var offers := Store.bonus_offers(earned, _hero_room(str(g.sim.hero_id)))
	if offers.is_empty():
		return
	box.add_child(g._section_head("BONUS REWARD  -  PICK ONE"))
	var cards := HFlowContainer.new()
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("h_separation", 14)
	cards.add_theme_constant_override("v_separation", 14)
	box.add_child(cards)
	var unit := {"workshop_rush": "SCRAP", "shard_bonus": "TIME SHARDS", "hero_training": "HERO XP", "legacy_study": "LEGACY XP"}
	for o in offers:
		var id := str(o.id)
		var amount := int(o.amount)
		var p: Dictionary = Store.POWERS[id]
		var v := _card(380)
		cards.add_child(v.get_meta("card"))
		v.add_child(_centered(str(p.name).to_upper(), 24, C_HEAD, 6))
		v.add_child(_centered("+%d %s" % [amount, unit[id]], 36, Color.WHITE, 9))
		v.add_child(_centered(str(p.desc), 16, C_DIM, 4))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		var b := fizz_button(int(p.price), "CLAIM", 22, Vector2(170, 58))
		b.pressed.connect(func(): buy_power(id, b, func(): _claim_bonus(id, amount)))
		row.add_child(b)
		if ads_on() and run.ad_ok(id, g.sim):
			var ab := ad_button(str(p.name), 22, Vector2(170, 58))
			ab.pressed.connect(func(): buy_power(id, ab, func(): _claim_bonus(id, amount), true))
			row.add_child(ab)


func _claim_bonus(id: String, amount: int) -> void:
	if run.bonus_taken != "":
		return
	run.bonus_taken = id
	var prog = Store._progress()
	match id:
		"workshop_rush":
			prog.add_scrap(str(g._era()), amount)
			g._toast("+%d %s Scrap!" % [amount, g._era()], C_HEAD)
		"shard_bonus":
			prog.add_shards(amount)
			g._toast("+%d Time Shards!" % amount, Color(0.82, 0.74, 1.0))
		"hero_training":
			var lv: Array = prog.add_hero_xp(str(g.sim.hero_id), amount)
			g._toast("+%d hero XP!%s" % [amount, ("  Level %d!" % int(lv[1])) if int(lv[1]) > int(lv[0]) else ""], Color(0.6, 0.9, 1.0))
		"legacy_study":
			prog.add_xp(amount)
			g._toast("+%d Legacy XP!" % amount, C_HEAD)
	g.toast_t = 3.0
	g._sfx("level_up")
	g._show_results_page()


# =================================================================== looks on the models
var _overlays := {}

func _overlay(lid: String) -> Material:
	if _overlays.has(lid):
		return _overlays[lid]
	var d: Dictionary = Store.LOOKS[lid]
	var m: Array = d.get("mul", [1, 1, 1])
	var a: Array = d.get("add", [0, 0, 0])
	var mul := StandardMaterial3D.new()
	mul.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mul.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	mul.albedo_color = Color(m[0], m[1], m[2])
	mul.disable_receive_shadows = true
	var add := StandardMaterial3D.new()
	add.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	add.albedo_color = Color(a[0], a[1], a[2])
	add.disable_receive_shadows = true
	mul.next_pass = add
	_overlays[lid] = mul
	return mul


func tint_model(model: Node, lid: String) -> void:
	if lid == "" or not Store.LOOKS.has(lid):
		return
	var mat := _overlay(lid)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var n := str(mi.name)
		if n.ends_with("_Outline") or n.begins_with("Glow") or n.begins_with("Flicker") or n.begins_with("Bubble"):
			continue
		(mi as MeshInstance3D).material_overlay = mat


## A model viewer showing a look (applied now if the model is in, else when it's filled: game.gd hooks
## _fill_model_viewer -> tint_viewer_model).
func tint_viewer(svc: SubViewportContainer, lid: String) -> void:
	svc.set_meta("look", lid)
	tint_model(svc, lid)


func tint_viewer_model(svc: Node, model: Node) -> void:
	if svc.has_meta("look"):
		tint_model(model, str(svc.get_meta("look")))


func skin_hero(root: Node, hid: String) -> void:
	tint_model(root, Store.selected("skin:" + hid))


func skin_tower(root: Node, type: String) -> void:
	var d: Dictionary = g.defs.towers.get(type, {})
	tint_model(root, Store.selected("towers:" + str(d.get("era", ""))))


func skin_portal(n: Node3D) -> void:
	var lid := Store.selected("portal")
	if lid == "":
		return
	var d: Dictionary = Store.LOOKS[lid]
	var layers: Array = n.get_meta("layers", [])
	for i in layers.size():
		var mi := layers[i] as MeshInstance3D
		if mi == null:
			continue
		var src := mi.get_active_material(0) as StandardMaterial3D
		if src == null:
			continue
		var m := src.duplicate() as StandardMaterial3D
		var cv: Array = d.cols[(i % 4)]
		m.albedo_color = Color(cv[0], cv[1], cv[2], cv[3])
		mi.material_override = m
	var light := n.get_meta("light", null) as OmniLight3D
	if light != null:
		var lc: Array = d.light
		light.light_color = Color(lc[0], lc[1], lc[2])


## The banner colour: gold with Golden Banners equipped.
func banner_color(col: Color) -> Color:
	var lid := Store.selected("banner")
	if lid == "":
		return col
	var c: Array = Store.LOOKS[lid].col
	return Color(c[0], c[1], c[2])


func banner_outline() -> Color:
	var lid := Store.selected("banner")
	if lid == "":
		return Color(0.02, 0.04, 0.1, 1.0)
	var o: Array = Store.LOOKS[lid].outline
	return Color(o[0], o[1], o[2])


# =================================================================== previews and screenshots (debug builds only)
## A stand-in for the Arcade so the store can be seen off the app: godot -- --store-preview [--shoot-store].
class PreviewArcade extends RefCounted:
	signal purchases_changed
	var owned: Array = ["hero_tarek", "tower_tar_shaman", "skin_ugo_glacial", "map_glacier_pass"]
	var ads := true
	func store_available() -> bool: return true
	func ads_available() -> bool: return ads
	func owns(id: String) -> bool: return id in owned
	func refresh_purchases() -> void: pass
	func ad_shown(_n: String) -> void: pass
	func track(e: String) -> void: print("TRACK ", e)
	func submit_score(n: int) -> void: print("SCORE ", n)
	func spend_fizz(amount: int, item_name: String, id: String, cb: Callable) -> void:
		print("SPEND ", amount, " ", item_name, " ", id)
		if id != "" and not id in owned:
			owned.append(id)
			purchases_changed.emit()
		cb.call_deferred(true, "", null)
	func watch_ad(item_name: String, id: String, cb: Callable) -> void:
		print("AD ", item_name, " ", id)
		cb.call_deferred(true, "", null)


func boot() -> void:
	var args := OS.get_cmdline_user_args()
	if OS.is_debug_build() and "--store-preview" in args and Store.arcade_override == null:
		Store.arcade_override = PreviewArcade.new()
		Store.arcade_override.purchases_changed.connect(on_purchases_changed)
	if OS.is_debug_build() and "--shoot-store" in args:
		_shoot.call_deferred()


func _shoot() -> void:
	var tree: SceneTree = g.get_tree()
	for i in 30:
		await tree.process_frame
	if not g.started:
		await _snap("store_00_home.png")
		for t in ["heroes", "towers", "maps", "ages", "looks", "powers"]:
			open_shop(t, "Bronze Age")
			await tree.create_timer(0.7).timeout
			await _snap("store_%s.png" % t)
		_close_shop()
		g.title_screen.visible = false
		g.map_select.visible = true
		await tree.create_timer(0.7).timeout
		await _snap("store_map_select.png")
		g.map_select.visible = false
		g._open_workshop("Stone Age")
		await tree.create_timer(0.7).timeout
		await _snap("store_workshop.png")
		g._hero_detail("kira", VBoxContainer.new())
		await tree.create_timer(0.9).timeout
		await _snap("store_hero_detail.png")
		_preview_look("skin_tarek_molten")
		await tree.create_timer(1.5).timeout
		await _snap("store_look_preview.png")
	else:
		await tree.create_timer(1.0).timeout
		for m in g.modals.duplicate():
			if is_instance_valid(m) and m != g.map_select and m != g.overlay and m != g.settings_panel and m != g.legacy_panel and (m as Control).visible:
				m.queue_free()
		await tree.create_timer(0.3).timeout
		await _snap("store_battle_hud.png")
		open_powers()
		await tree.create_timer(0.7).timeout
		await _snap("store_powers.png")
		power_dlg.queue_free()
		note_wave_start()
		g.sim.lives = 0
		g.sim.state = "lost"
		offer_continue()
		await tree.create_timer(0.7).timeout
		await _snap("store_continue.png")
		for m in g.modals.duplicate():
			if is_instance_valid(m) and (m as Control).visible and m != g.overlay and m != g.map_select:
				m.queue_free()
		note_award(48, 9, 180)
		g._show_overlay(false)
		g.results_page = g.results_pages.size() - 1
		g._show_results_page()
		await tree.create_timer(0.8).timeout
		await _snap("store_results_bonus.png")
	print("STORE SHOTS DONE")
	tree.quit()


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = g.get_viewport().get_texture().get_image()
	img.save_png("user://" + name)
	print("SHOT ", ProjectSettings.globalize_path("user://" + name))
