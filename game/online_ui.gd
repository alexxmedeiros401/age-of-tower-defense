## Online screens, drawn with the game's own UI kit (g is the game node): the ONLINE button on Home, the mode menu,
## the lobby (public and friends), the in-battle team bar / Portal Duel send bar, and the online results.
extends RefCounted

var g                      # game.gd
var menu_shade: Control = null
var lobby_shade: Control = null
var lobby_box: VBoxContainer = null
var countdown_lbl: Label = null
var counts := {}
var hud: Control = null
var team_box: HBoxContainer = null
var team_labels := {}
var wait_lbl: Label = null
var rival_lbl: Label = null
var send_bar: HBoxContainer = null
var send_buttons := {}
var income_lbl: Label = null
var _wait_t := 0.0
var _desync_shown := false
var results_shade: Control = null
var _hero_pick_sent := false
var _last_sig := ""

const C_DIM := Color(0.72, 0.78, 0.88)
const C_OK := Color(0.5, 1.0, 0.55)
const KH := Color(1.0, 0.84, 0.42)
const KT := Color(0.96, 0.95, 0.9)
const COIN := Color(1.0, 0.82, 0.22)
const SIDEBAR := 420.0


func _init(game) -> void:
	g = game
	Net.changed.connect(_on_net_changed)


# ---------------------------------------------------------------- Home
func entry(parent: Control) -> void:
	var box := VBoxContainer.new()
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = 22
	box.offset_top = -120
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var m: Control = g._medallion(g._res("res://assets/ui/menu_portal.png"), "ONLINE", Color(0.35, 0.8, 1.0), Color(0.06, 0.22, 0.42), 124,
		func(): open_menu(), {"icon_frac": 0.7, "label_size": 24, "phase": 0.45})
	box.add_child(m)


## Called from Home's _ready: a friends' invite skips the menu; a Play again comes back to the lobby.
func on_home() -> void:
	if Arcade.mp_party and not Net.in_room() and not Net.get_meta("party_done", false):
		Net.set_meta("party_done", true)
		Net.join_party()
		open_lobby()
	elif Net.state in ["joining", "lobby"]:
		open_lobby()


func open_menu() -> void:
	g._sfx("click")
	if menu_shade != null and is_instance_valid(menu_shade):
		return
	var shade: Control = g._modal(g.ui_root)
	menu_shade = shade
	var box: VBoxContainer = shade.get_meta("box")
	box.set_meta("want_w", 1180.0)
	g._on_close(shade, func(): _close(shade))
	box.add_child(g._title_bar("PLAY ONLINE"))
	if not Net.available():
		var l: Label = g._label("Online play works inside the Homebrew Arcade app when you're signed in. Your campaign plays offline as usual.", 26, C_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(900, 0)
		box.add_child(l)
		var ok: Button = g._button("PLAY SOLO", Color(0.2, 0.58, 0.18), 30)
		ok.custom_minimum_size = Vector2(320, 80)
		ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ok.pressed.connect(func(): _close(shade))
		box.add_child(ok)
		return
	if Net.reason != "":
		var why: Label = g._label(Net.reason_text(Net.reason), 24, Color(1.0, 0.7, 0.5))
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(why)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	var count_labels := {}
	for k in ["coop", "duel", "duos"]:
		var md: Dictionary = Match.MODES[k]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", g._card_sb())
		card.custom_minimum_size = Vector2(340, 0)
		row.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		card.add_child(v)
		var t: Label = g._label(str(md.name).to_upper(), 34, KH)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var sub: Label = g._label("%d players" % int(md.size) if k == "coop" else ("1 v 1" if k == "duel" else "2 v 2"), 22, C_DIM)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sub)
		var d: Label = g._label(str(md.desc), 21, KT)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(300, 120)
		v.add_child(d)
		var c: Label = g._label("", 20, C_OK)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c)
		count_labels[k] = c
		var b: Button = g._button("PLAY", Color(0.2, 0.58, 0.18), 30)
		b.custom_minimum_size = Vector2(0, 76)
		b.pressed.connect(func():
			_close(shade)
			Net.join(k)
			open_lobby())
		v.add_child(b)
	var tip: Label = g._label("Everyone plays with the same towers and hero strength online. Bots fill any empty seats. Chat and voice are in the Homebrew menu.", 19, C_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tip)
	Arcade.mp_counts(func(ok, _why, data):
		if not ok or not (data is Dictionary) or not is_instance_valid(shade):
			return
		var modes: Dictionary = data.get("modes", {}) if data.get("modes", {}) is Dictionary else {}
		for k2 in count_labels:
			var mm: Dictionary = modes.get(str(Match.MODES[k2].mode), {})
			var n := int(mm.get("playing", 0)) + int(mm.get("looking", 0))
			(count_labels[k2] as Label).text = "%d online now" % n if n > 0 else "")


func _close(shade: Control) -> void:
	if shade == null or not is_instance_valid(shade):
		return
	g.modals.erase(shade)
	shade.queue_free()


# ---------------------------------------------------------------- lobby
func open_lobby() -> void:
	if lobby_shade != null and is_instance_valid(lobby_shade):
		_fill_lobby()
		return
	_hero_pick_sent = false
	var shade: Control = g._modal(g.ui_root, 0.6)
	lobby_shade = shade
	lobby_box = shade.get_meta("box")
	lobby_box.set_meta("want_w", 1250.0)
	g._on_close(shade, func(): _leave_lobby())
	_fill_lobby()


func _leave_lobby() -> void:
	Net.leave()
	_close(lobby_shade)
	lobby_shade = null


func _on_net_changed() -> void:
	if lobby_shade != null and is_instance_valid(lobby_shade):
		if Net.state == "idle":
			_close(lobby_shade)
			lobby_shade = null
			if Net.reason != "":
				open_menu()
			return
		if Net.state in ["joining", "lobby"]:
			var sig := JSON.stringify([Net.state, Net.lobby.get("players", []), Net.lobby.get("ready", []), Net.lobby.get("settings", {}),
				Net.lobby.get("picks", {}), Net.lobby.get("lead", -2), Net.waiting_invite, Net.kind])
			if sig != _last_sig:
				_fill_lobby()


func _fill_lobby() -> void:
	var box := lobby_box
	if box == null or not is_instance_valid(box):
		return
	_last_sig = JSON.stringify([Net.state, Net.lobby.get("players", []), Net.lobby.get("ready", []), Net.lobby.get("settings", {}),
		Net.lobby.get("picks", {}), Net.lobby.get("lead", -2), Net.waiting_invite, Net.kind])
	g._clear_box(box)
	var md: Dictionary = Match.MODES[Net.kind]
	var friends := Net.friends_lobby()
	var settings := Net.lobby_settings()
	var shown_kind := str(settings.get("kind", Net.kind)) if friends and Match.MODES.has(str(settings.get("kind", ""))) else Net.kind
	box.add_child(g._title_bar(("FRIENDS LOBBY  -  " if friends else "") + str(Match.MODES[shown_kind].name).to_upper(), 44))
	if Net.state == "joining":
		var l: Label = g._label("Finding a room...", 30, C_DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		box.add_child(_leave_button())
		return
	if Net.waiting_invite:
		var wl: Label = g._label(Net.reason_text("started"), 26, Color(1.0, 0.86, 0.5))
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(wl)
		box.add_child(_leave_button())
		return
	# every seat, filling as players arrive
	var size := int(Net.lobby.get("size", md.size))
	var by_slot := {}
	for p in Net.lobby_players():
		if p is Dictionary:
			by_slot[int(p.get("slot", p.get("s", -1)))] = p
	var ready := Net.ready_seats()
	var lead := int(Net.lobby.get("lead", -1))
	var seats := HBoxContainer.new()
	seats.alignment = BoxContainer.ALIGNMENT_CENTER
	seats.add_theme_constant_override("separation", 14)
	box.add_child(seats)
	for s in size:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", g._card_sb())
		card.custom_minimum_size = Vector2(250, 190)
		seats.add_child(card)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(v)
		if by_slot.has(s):
			var p: Dictionary = by_slot[s]
			var col := Color.html(str(p.get("color", "#66bbff"))) if str(p.get("color", "")).begins_with("#") else Color(0.4, 0.75, 1.0)
			var sw := ColorRect.new()
			sw.color = col
			sw.custom_minimum_size = Vector2(0, 8)
			v.add_child(sw)
			var nm: Label = g._label(str(p.get("name", "Player")) + ("  (you)" if s == Net.you else ""), 24, Color.WHITE)
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nm.clip_text = true
			v.add_child(nm)
			var hid := Net.pick_of(s)
			var heroes: Dictionary = g.defs.heroes.heroes
			if heroes.has(hid):
				var hl: Label = g._label(g._short_name(str(heroes[hid].name)), 20, KH)
				hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(hl)
			var tag := ""
			if bool(p.get("bot", false)):
				tag = "BOT"
			elif friends:
				tag = "HOST" if s == lead else ("READY" if s in ready else "NOT READY")
			if Net.kind != "coop" or shown_kind != "coop":
				tag += ("  -  " if tag != "" else "") + ("TEAM A" if s < size / 2 else "TEAM B")
			if tag != "":
				var tl: Label = g._label(tag, 18, C_OK if ("READY" in tag and not "NOT" in tag) or "HOST" in tag else C_DIM)
				tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(tl)
		else:
			var e: Label = g._label("Open seat", 22, C_DIM)
			e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(e)
	# wait / start line
	countdown_lbl = g._label("", 26, Color(1.0, 0.9, 0.6))
	countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(countdown_lbl)
	_update_countdown()
	# your hero
	box.add_child(g._section_head("YOUR HERO", KH, 26))
	box.add_child(_hero_row())
	# friends lobby: the host's room settings and Start; everyone else Ready
	if friends:
		if Net.is_lead():
			box.add_child(_host_settings(settings, size))
			var waiting: Array = []
			for s2 in by_slot:
				var p2: Dictionary = by_slot[s2]
				if int(s2) != Net.you and not bool(p2.get("bot", false)) and not (int(s2) in ready):
					waiting.append(str(p2.get("name", "Player")))
			var st: Button = g._button("START" if waiting.is_empty() else "Waiting for " + ", ".join(waiting), Color(0.2, 0.58, 0.18), 30)
			st.disabled = not waiting.is_empty()
			st.custom_minimum_size = Vector2(420, 80)
			st.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			st.pressed.connect(func(): Arcade.mp_start())
			box.add_child(st)
		else:
			var host_name := ""
			if by_slot.has(lead):
				host_name = str(by_slot[lead].get("name", "the host"))
			var kname := str(Match.MODES[shown_kind].name)
			var mname := str(g._map_entry(str(settings.get("map", ""))).get("name", "a map"))
			var info: Label = g._label("%s picked %s  -  %s.  Waiting for %s to start." % [host_name if host_name != "" else "The host", kname, mname, host_name if host_name != "" else "the host"], 22, C_DIM)
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(info)
			var am_ready := Net.you in ready
			var rb: Button = g._button("I'M READY" if not am_ready else "READY  -  TAP TO UNDO", Color(0.2, 0.58, 0.18) if not am_ready else Color(0.3, 0.36, 0.5), 28)
			rb.custom_minimum_size = Vector2(420, 76)
			rb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			rb.pressed.connect(func(): Arcade.mp_ready(not am_ready))
			box.add_child(rb)
	box.add_child(_leave_button())
	if not _hero_pick_sent:
		_hero_pick_sent = true
		Net.pick_hero(_my_hero())


func _leave_button() -> Button:
	var b: Button = g._button("LEAVE", Color(0.55, 0.26, 0.18), 24)
	b.custom_minimum_size = Vector2(240, 64)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): _leave_lobby())
	return b


func _my_hero() -> String:
	var hid := Net.pick_of(Net.you)
	if hid == "":
		hid = Progress.hero()
	var heroes: Dictionary = g.defs.heroes.heroes
	if not heroes.has(hid) or not Progress.hero_unlocked(heroes[hid]):
		hid = "ugo"
	return hid


func _hero_row() -> Control:
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 132)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	sc.add_child(row)
	var mine := _my_hero()
	var heroes: Dictionary = g.defs.heroes.heroes
	for hid in heroes:
		if not Progress.hero_unlocked(heroes[hid]):
			continue
		var b := Button.new()
		b.icon = g._face_tex(hid)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(112, 112)
		b.tooltip_text = str(heroes[hid].name)
		g._skin_card_button(b, "card_hi" if hid == mine else "card")
		b.pressed.connect(func():
			g._sfx("click")
			Net.pick_hero(hid)
			Progress.set_hero(hid))
		row.add_child(b)
	return sc


func _host_settings(settings: Dictionary, size: int) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(g._section_head("ROOM (YOU'RE THE HOST)", KH, 26))
	var cur_kind := str(settings.get("kind", Net.kind))
	var cur_map := str(settings.get("map", ""))
	if size == 4:
		var kr := HBoxContainer.new()
		kr.alignment = BoxContainer.ALIGNMENT_CENTER
		kr.add_theme_constant_override("separation", 12)
		v.add_child(kr)
		for k in ["coop", "duos"]:
			var kb: Button = g._button(str(Match.MODES[k].name).to_upper(), Color(0.2, 0.5, 0.75) if k == cur_kind else Color(0.3, 0.32, 0.4), 24)
			kb.custom_minimum_size = Vector2(260, 64)
			kb.pressed.connect(func():
				var ns := settings.duplicate()
				ns.kind = k
				Net.set_room(ns))
			kr.add_child(kb)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 84)
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 8)
	sc.add_child(mr)
	v.add_child(sc)
	for m in Defs.map_list():
		var mid := str(m.id)
		if not Progress.is_unlocked(mid):
			continue
		var mb: Button = g._button(str(m.name), Color(0.2, 0.5, 0.75) if mid == cur_map else Color(0.3, 0.32, 0.4), 20)
		mb.custom_minimum_size = Vector2(200, 64)
		mb.pressed.connect(func():
			var ns2 := settings.duplicate()
			ns2.map = mid
			if not ns2.has("kind"):
				ns2.kind = Net.kind
			Net.set_room(ns2))
		mr.add_child(mb)
	return v


func _update_countdown() -> void:
	if countdown_lbl == null or not is_instance_valid(countdown_lbl):
		return
	var here := Net.lobby_players().size()
	var size := int(Net.lobby.get("size", Match.MODES[Net.kind].size))
	var line := "%d of %d here" % [here, size]
	var playing := int(Net.lobby.get("playing", 0))
	if playing > 0:
		line += "  -  %d playing now" % playing
	if not Net.friends_lobby():
		var ms := Net.starts_in_ms()
		if ms >= 0:
			var sec := int(ceil(ms / 1000.0))
			line = ("Starting in %d..." % sec if sec <= 5 else "Bots fill empty seats in %ds" % sec) + "    " + line
	countdown_lbl.text = line


# ---------------------------------------------------------------- battle
func build_hud(root: Control) -> void:
	var m: Match = Net.current
	hud = VBoxContainer.new()
	hud.anchor_left = 0.5
	hud.anchor_right = 0.5
	hud.offset_left = -520
	hud.offset_right = 520 - SIDEBAR
	hud.offset_top = 112
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	team_box = HBoxContainer.new()
	team_box.alignment = BoxContainer.ALIGNMENT_CENTER
	team_box.add_theme_constant_override("separation", 10)
	team_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(team_box)
	var my_board := int(m.seat_board[m.my_seat])
	for s in m.board_seats[my_board]:
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", g._style(Color(0.05, 0.07, 0.12, 0.82), 14, m.seat_color(s), 3))
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		team_box.add_child(pill)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		pill.add_child(row)
		var nm: Label = g._label(m.seat_name(s) + (" (BOT)" if bool(m.players[s].get("bot", false)) else ""), 20, Color.WHITE)
		row.add_child(nm)
		var gl: Label = g._label("", 20, COIN)
		row.add_child(gl)
		team_labels[s] = [nm, gl]
		if s != m.my_seat and m.kind == "coop":
			var gift: Button = g._button("+50", Color(0.62, 0.5, 0.15), 16)
			gift.tooltip_text = "Give %s 50 gold" % m.seat_name(s)
			gift.custom_minimum_size = Vector2(70, 40)
			gift.pressed.connect(func():
				if g.sim.gold >= 50:
					Net.queue(["g", s, 50])
					g._sfx("coin", -6.0)
				else:
					g._toast("Not enough gold", Color(1, 0.45, 0.4)))
			row.add_child(gift)
	wait_lbl = g._label("", 22, Color(1.0, 0.85, 0.5))
	wait_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(wait_lbl)
	if m.kind != "coop":
		rival_lbl = g._label("", 22, Color(1.0, 0.6, 0.55))
		rival_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hud.add_child(rival_lbl)
		_build_send_bar(root)


func _build_send_bar(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", g._style(Color(0.05, 0.06, 0.1, 0.88), 18, Color(0.85, 0.35, 0.3), 3))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -560 - SIDEBAR * 0.5
	panel.offset_right = 560 - SIDEBAR * 0.5
	panel.offset_top = -132
	panel.offset_bottom = -12
	root.add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	income_lbl = g._label("", 18, C_DIM)
	income_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(income_lbl)
	send_bar = HBoxContainer.new()
	send_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	send_bar.add_theme_constant_override("separation", 8)
	v.add_child(send_bar)
	for d in Match.SENDS:
		var b: Button = g._button("%s\n%d gold  %s%d income" % [d.name, d.cost, "+" if int(d.income) >= 0 else "", d.income], Color(0.6, 0.22, 0.18), 16)
		b.custom_minimum_size = Vector2(200, 70)
		b.tooltip_text = "Send through your rival's portal"
		var id: String = d.id
		b.pressed.connect(func():
			var why := Net.current.can_send(Net.current.my_seat, id)
			if why == "":
				Net.queue(["v", id])
				g._sfx("portal_warp", -6.0)
			else:
				g._toast(why, Color(1, 0.6, 0.5)))
		send_bar.add_child(b)
		send_buttons[id] = b


## Each frame during an online battle.
func tick_battle(dt: float) -> void:
	var m: Match = Net.current
	if m == null or hud == null:
		return
	var b: Sim = m.my_board()
	for s in team_labels:
		var ls: int = m.seat_local[s]
		(team_labels[s][1] as Label).text = "%d" % b.seat_gold(ls)
		if m.departed.has(s) and not ("BOT" in (team_labels[s][0] as Label).text):
			(team_labels[s][0] as Label).text = m.seat_name(s) + " (BOT)"
	var w := m.waiting_on()
	if not w.is_empty() and Net.state == "playing":
		_wait_t += dt
	else:
		_wait_t = 0.0
	if _wait_t > 0.7:
		var names: Array = []
		for s2 in w:
			names.append(m.seat_name(s2))
		wait_lbl.text = ("Waiting for %s..." % ", ".join(names)) if m.turn > 0 or _wait_t < 4.0 else "Waiting for %s to load..." % ", ".join(names)
	else:
		wait_lbl.text = ""
	if m.desync and not _desync_shown:
		_desync_shown = true
		g._toast("Connection hiccup: your board may differ a little from the others.", Color(1, 0.75, 0.4))
		Arcade.log_line("online desync at turn %d" % m.turn)
	while not Net.notes.is_empty():
		g._toast(str(Net.notes.pop_front()), Color(1, 0.85, 0.55))
	if rival_lbl != null:
		var r := m.rival_board()
		var rs: Array = m.board_seats[1 - int(m.seat_board[m.my_seat])]
		var rn: Array = []
		for s3 in rs:
			rn.append(m.seat_name(s3))
		var left := maxi(0, Match.DUEL_HARD_TICKS - b.tick) / 30
		var line := "%s:  %d lives  -  wave %d  -  %d towers" % [" & ".join(rn), r.lives, r.wave, r.towers.size()]
		line += "     |     %d:%02d left" % [left / 60, left % 60]
		if b.tick >= Match.DUEL_LIMIT_TICKS:
			line += "  (OVERTIME)"
		rival_lbl.text = line
		var ls2: int = m.seat_local[m.my_seat]
		var inc := b.income_base + int(b.seat_income[ls2])
		var setup_left := maxi(0, Match.DUEL_SETUP_TICKS - b.tick) / 30
		income_lbl.text = ("Income +%d gold every 6 s" % inc) + ("     Sends open in %ds" % setup_left if setup_left > 0 else "")
		for id in send_buttons:
			(send_buttons[id] as Button).disabled = m.can_send(m.my_seat, id) != ""


## Board events that only matter online (called from the game's event loop).
func on_event(ev: Dictionary) -> void:
	match str(ev.get("e", "")):
		"convoy_warn":
			g._banner("INCOMING: %d %s!" % [int(ev.count), str(g.defs.enemies.get(str(ev.type), {}).get("name", ev.type)).to_upper()], Color(1, 0.5, 0.4))
			g._sfx("portal_warp", -2.0)
		"gift":
			var m: Match = Net.current
			var to := m.global_seat(int(m.seat_board[m.my_seat]), int(ev.to))
			var from := m.global_seat(int(m.seat_board[m.my_seat]), int(ev.from))
			if to == m.my_seat:
				g._toast("%s sent you %d gold!" % [m.seat_name(from), int(ev.amount)], COIN)
				g._sfx("coin", -4.0)


func show_results(rewards: Array) -> void:
	var m: Match = Net.current
	if results_shade != null and is_instance_valid(results_shade):
		return
	var shade: Control = g._modal(g.ui_root, 0.6)
	results_shade = shade
	var box: VBoxContainer = shade.get_meta("box")
	box.set_meta("want_w", 1000.0)
	var title := "VICTORY!" if m.result == "won" else ("DRAW" if m.result == "draw" else "DEFEAT")
	box.add_child(g._title_bar(title, 60))
	var b: Sim = m.my_board()
	var lines := ""
	if m.kind == "coop":
		lines = "The team reached wave %d of %d with %d lives left." % [b.wave, b.total_waves, b.lives]
	else:
		var r := m.rival_board()
		lines = "Your lives: %d   -   Rival lives: %d   -   Wave %d" % [b.lives, r.lives, b.wave]
	var l: Label = g._label(lines, 26, KT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	for r2 in rewards:
		var rl: Label = g._label("%s   %s" % [str(r2.get("title", "")), str(r2.get("amount", ""))], 24, r2.get("col", Color.WHITE))
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(rl)
	var waiting := Label.new()
	box.add_child(waiting)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	var again: Button = g._button("PLAY AGAIN", Color(0.2, 0.58, 0.18), 30)
	again.custom_minimum_size = Vector2(330, 84)
	again.pressed.connect(func():
		Net.play_again()
		Progress.current_map = ""
		Packs.travel())
	row.add_child(again)
	var home: Button = g._button("QUIT TO HOME", Color(0.55, 0.26, 0.18), 28)
	home.custom_minimum_size = Vector2(330, 84)
	home.pressed.connect(func():
		Net.leave()
		Progress.current_map = ""
		Packs.travel())
	row.add_child(home)
	g._close_with(shade, home)


func tick(dt: float) -> void:
	if lobby_shade != null and is_instance_valid(lobby_shade):
		_update_countdown()
	if Net.online():
		tick_battle(dt)
