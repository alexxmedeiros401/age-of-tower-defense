## Autoload: which map to play next and the player's saved progress
## (unlocks, best stars, chosen hero, settings and the persistent Legacy level + perk tree).
extends Node

const SAVE_PATH := "user://save.json"
const LS_SAVE_KEY := "aotd_save"
const LS_SETTINGS_KEY := "aotd_settings"
const DEFAULT_KEYBINDS := {
	"start_wave": KEY_SPACE,
	"hero_ability": KEY_Q,
	"speed": KEY_F,
	"tower_1": KEY_1,
	"tower_2": KEY_2,
	"tower_3": KEY_3,
	"tower_4": KEY_4,
	"pause": KEY_P,
}
const KEYBIND_ORDER := ["start_wave", "hero_ability", "speed", "tower_1", "tower_2", "tower_3", "tower_4", "pause"]
const KEYBIND_LABELS := {
	"start_wave": "Start wave",
	"hero_ability": "Hero ability",
	"speed": "Game speed (1x-3x)",
	"tower_1": "Tower 1",
	"tower_2": "Tower 2",
	"tower_3": "Tower 3",
	"tower_4": "Tower 4",
	"pause": "Pause",
}
const DEFAULT_SETTINGS := {
	"music": 0.7, "sfx": 1.0, "auto_start": true, "shake": true, "popups": true,
	"glow": true, "ui_scale": 1.15, "gfx": -1, "place_mode": 2, "left_handed": false,
}
const GFX_NAMES := ["HIGH", "MEDIUM", "LOW"]
const PLACE_MODES := ["TAP", "DRAG", "CONFIRM"]   # how towers are placed (Settings)
const UI_SCALES := [1.0, 1.15, 1.3]

var current_map := ""          # set before reloading the game scene; "" = show title
var open_map_select := false   # jump straight to map select on the next load
var open_legacy := false    # jump straight to the Legacy tree on the next load
var fx_cache := {}             # game.gd's attack-effect meshes, materials and textures, kept across scene reloads
var sound_cache := {}          # game.gd's sounds and music, loaded once per run (see game.gd _sound)
var data := {"unlocked": ["mammoth_valley"], "stars": {}, "hero": "ugo", "tab": "", "legacy_xp": 0, "perks": {},
	"settings": DEFAULT_SETTINGS.duplicate(true), "cleared": [], "timeline": 1}
var legacy: Dictionary = {}       # data/legacy.json
var workshop: Dictionary = {}     # data/workshop.json (Scrap + tower unlocks, per era)
var _towers: Dictionary = {}      # data/towers.json
var _perk_defs := {}           # perk id -> def


func _ready() -> void:
	legacy = JSON.parse_string(FileAccess.get_file_as_string("res://data/legacy.json"))
	workshop = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop.json"))
	_towers = JSON.parse_string(FileAccess.get_file_as_string("res://data/towers.json"))
	for br in legacy.branches:
		for p in br.perks:
			_perk_defs[p.id] = p
	var had_legacy := false
	var d = null
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		d = JSON.parse_string(f.get_as_text())
	d = _newer_of(d if d is Dictionary else null, _ls_load(LS_SAVE_KEY))
	d = _newer_of(d if d is Dictionary else null, _cloud_load())
	if d is Dictionary:
		if d.has("evo_xp") and not d.has("legacy_xp"):   # v0.5.0 called it Evolution
			d["legacy_xp"] = d["evo_xp"]
		d.erase("evo_xp")
		had_legacy = d.has("legacy_xp")
		data.merge(d, true)
	var st: Dictionary = data.settings
	# Device-local settings from localStorage win for gfx/controls/ui_scale (game-rules.md section 2)
	var ls_st = _ls_load(LS_SETTINGS_KEY)
	if ls_st is Dictionary:
		for k in ["gfx", "left_handed", "ui_scale", "place_mode", "place_mode_v2", "keybinds"]:
			if ls_st.has(k):
				st[k] = ls_st[k]
	for k in DEFAULT_SETTINGS:
		if not st.has(k):
			st[k] = DEFAULT_SETTINGS[k]
	if not bool(st.get("place_mode_v2", false)):
		st["place_mode"] = 2    # default tower placement to CONFIRM for new & existing profiles
		st["place_mode_v2"] = true
	if not (st.get("keybinds") is Dictionary):
		st["keybinds"] = DEFAULT_KEYBINDS.duplicate()
	else:
		var kb: Dictionary = st["keybinds"]
		for k in DEFAULT_KEYBINDS:
			if not kb.has(k):
				kb[k] = DEFAULT_KEYBINDS[k]
	if not had_legacy:
		_migrate_old_save()
	if not data.has("towers"):
		_migrate_towers()
	if not data.has("owned_heroes"):
		_migrate_heroes()
	_boot_guard()
	if points_spent() > points_total():
		data.perks = {}      # v0.8: points no longer come from levels, so refund perks bought that way
		save()


## Saves from before v0.5 have stars but no Legacy XP: credit those wins so testers keep their heroes.
func _migrate_old_save() -> void:
	var meta := _map_meta()
	for mid in data.stars:
		if meta.has(mid) and not mid in data.cleared:
			data.legacy_xp = int(data.get("legacy_xp", 0)) + match_xp(meta[mid], 20, true, true)
			data.cleared.append(mid)
	save()


## Saves from before v0.8 had every tower: keep the towers of every era the player has already played.
func _migrate_towers() -> void:
	data.towers = []
	data.scrap = {}
	var meta := _map_meta()
	var eras := []
	for mid in data.get("cleared", []):
		if meta.has(mid):
			eras.append(str(meta[mid].era))
	for tid in _towers:
		if str(_towers[tid].get("era", "Stone Age")) in eras:
			data.towers.append(tid)
	save()


func _map_meta() -> Dictionary:
	var out := {}
	for m in JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json")).maps:
		out[m.id] = m
	return out


func save() -> void:
	data.rev = int(data.get("rev", 0)) + 1       # counts saves: the newer of two copies is the one with more
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
	_ls_save(LS_SAVE_KEY, data)
	_ls_save(LS_SETTINGS_KEY, data.get("settings", {}))
	_cloud_save()


func _ls_load(key: String):
	if not OS.has_feature("web"):
		return null
	var s := str(JavaScriptBridge.eval("(function(){try{return window.localStorage.getItem(%s)||'';}catch(e){return '';}})()" % JSON.stringify(key), true))
	var d = JSON.parse_string(s) if s != "" else null
	return d if d is Dictionary else null


func _ls_save(key: String, payload: Dictionary) -> void:
	if not OS.has_feature("web"):
		return
	var copy: Dictionary = payload.duplicate(true)
	for k in DEVICE_ONLY:
		copy.erase(k)
	JavaScriptBridge.eval("(function(){try{window.localStorage.setItem(%s,%s);}catch(e){}})();" % [JSON.stringify(key), JSON.stringify(JSON.stringify(copy))], true)


# ---------------------------------------------------------------- the arcade's account save
## In Homebrew Arcade every player has one save slot on their account (window.homebrew.save / load). The game writes
## each save there as well as to this device, and at start takes whichever copy has been saved more often, so progress
## follows the player to another device and survives the browser's storage being cleared. Anywhere else these do nothing.
const DEVICE_ONLY := ["booting"]              # the crash guard is about this device, not the player

var _cloud := -1                              # -1 not asked yet, 0 no account save here, 1 there is one

func _has_cloud() -> bool:
	if _cloud < 0:
		_cloud = 1 if OS.has_feature("web") and bool(JavaScriptBridge.eval(
			"!!(window.homebrew && typeof window.homebrew.save === 'function' && typeof window.homebrew.load === 'function')", true)) else 0
	return _cloud == 1


func _cloud_load():
	if not _has_cloud():
		return null
	var s := str(JavaScriptBridge.eval("(function(){try{var v=window.homebrew.load();return v?JSON.stringify(v):'';}catch(e){return '';}})()", true))
	var d = JSON.parse_string(s) if s != "" else null
	return d if d is Dictionary else null


func _cloud_save() -> void:
	if not _has_cloud():
		return
	var copy: Dictionary = data.duplicate(true)
	for k in DEVICE_ONLY:
		copy.erase(k)
	JavaScriptBridge.eval("(function(){try{window.homebrew.save(JSON.parse(%s));}catch(e){}})()" % JSON.stringify(JSON.stringify(copy)), true)


## The save to start from: this device's, unless the account's has been saved more often. The graphics level and the
## crash guard always stay this device's own.
func _newer_of(local, cloud):
	if not (cloud is Dictionary) or (local is Dictionary and int(cloud.get("rev", 0)) <= int(local.get("rev", 0))):
		return local
	if local is Dictionary:
		for k in DEVICE_ONLY:
			if local.has(k):
				cloud[k] = local[k]
		if local.get("settings") is Dictionary and cloud.get("settings") is Dictionary and local.settings.has("gfx"):
			cloud.settings.gfx = local.settings.gfx
	return cloud


# ---------------------------------------------------------------- maps
func is_unlocked(map_id: String) -> bool:
	return map_id in data.unlocked


func stars(map_id: String) -> int:
	return int(data.stars.get(map_id, 0))


func unlock_all(map_order: Array) -> void:
	for m in map_order:
		if not is_unlocked(m):
			data.unlocked.append(m)
	save()


## 3 stars: lost 10 lives or fewer, 2 stars: lost 50 or fewer, 1 star: any win. Unlocks the next map.
## Returns [stars, newly unlocked map id or "", first time this map was cleared].
func record_win(map_id: String, lives_lost: int, map_order: Array) -> Array:
	var s := 3 if lives_lost <= 10 else (2 if lives_lost <= 50 else 1)
	data.stars[map_id] = maxi(stars(map_id), s)
	var first: bool = not map_id in data.cleared
	if first:
		data.cleared.append(map_id)
	var unlocked := ""
	var i := map_order.find(map_id)
	if i != -1 and i + 1 < map_order.size() and not is_unlocked(map_order[i + 1]):
		data.unlocked.append(map_order[i + 1])
		unlocked = map_order[i + 1]
	save()
	return [s, unlocked, first]


func next_map(map_id: String, map_order: Array) -> String:
	var i := map_order.find(map_id)
	return map_order[i + 1] if i != -1 and i + 1 < map_order.size() else ""


# ---------------------------------------------------------------- graphics safety
## If the last launch died before it had run for a while (e.g. the Pixel 10 PowerVR driver
## running out of memory), drop one graphics level automatically.
var crash_recovered := false

func _boot_guard() -> void:
	if bool(data.get("booting", false)):
		var lv := gfx_level()
		if lv < 2:
			data.settings.gfx = lv + 1
			crash_recovered = true
	data.booting = true
	save()
	get_tree().create_timer(25.0).timeout.connect(mark_boot_ok)


func mark_boot_ok() -> void:
	if bool(data.get("booting", false)):
		data.booting = false
		save()


func _notification(what: int) -> void:
	# leaving the app normally is not a crash. NOTIFICATION_EXIT_TREE covers get_tree().quit() (the in-game
	# Quit button and test runs), which sends no close request; a real crash never gets this far.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE]:
		mark_boot_ok()


## 0 = High, 1 = Medium (no MSAA / glow / shadows), 2 = Low (lighter effects & particles).
## -1 in the save means "Auto": reads homebrew.graphicsTier -> browser hints -> PowerVR check, and may step down if slow.
var _auto_gfx := -1                  # cached Auto tier (never steps up during a session)
func gfx_level() -> int:
	var g := int(data.settings.get("gfx", -1))
	if g >= 0:
		return clampi(g, 0, 2)
	if _auto_gfx < 0:
		var tier := Arcade.graphics_tier() if has_node("/root/Arcade") else ""
		if tier == "high":
			_auto_gfx = 0
		elif tier == "medium":
			_auto_gfx = 1
		elif tier == "low":
			_auto_gfx = 2
		else:
			var gpu := (RenderingServer.get_video_adapter_vendor() + " " + RenderingServer.get_video_adapter_name()).to_lower()
			_auto_gfx = 1 if ("powervr" in gpu or "imagination" in gpu or "img " in gpu) else 0
	return _auto_gfx


## Step Auto graphics down one level (High -> Medium -> Low), or straight to Low on webglcontextlost. Never steps up.
func step_down_auto_gfx(force_low := false) -> bool:
	var cur := gfx_level()
	var nxt := 2 if force_low else mini(2, cur + 1)
	if nxt <= cur:
		return false
	if int(data.settings.get("gfx", -1)) < 0:
		_auto_gfx = nxt
	else:
		data.settings.gfx = nxt
		save()
	return true


# ---------------------------------------------------------------- test reset
## Wipes all progress (maps, stars, XP, perks, Scrap, towers, heros, Time Shards, timeline)
## but keeps settings, so the tester starts over as a brand-new player.
func reset_progress() -> void:
	var keep: Dictionary = data.settings.duplicate(true)
	var rev := int(data.get("rev", 0))            # the save counter carries on, so the wipe beats older copies on the account
	data = {"unlocked": ["mammoth_valley"], "stars": {}, "hero": "ugo", "tab": "", "legacy_xp": 0, "perks": {},
		"settings": keep, "cleared": [], "timeline": 1, "towers": [], "scrap": {}, "owned_heroes": ["ugo"], "shards": 0, "hero_xp": {},
		"seen_maps": [], "seen_robots": [], "rev": rev}
	save()
	Arcade.restore()                              # what was bought with Fizz for good comes straight back


# ---------------------------------------------------------------- robots seen (first-visit intro)
## The first time a map is entered, a popup shows its robots, with NEW! over any type never met before.
## Saves from before this feature lack "seen_robots"; the game fills it from maps already beaten.
func seen_ready() -> bool:
	return data.has("seen_robots") and data.has("seen_maps")


func map_seen(mid: String) -> bool:
	return mid in data.get("seen_maps", [])


func robot_seen(t: String) -> bool:
	return t in data.get("seen_robots", [])


func mark_seen(mid: String, robots: Array, write := true) -> void:
	if not data.has("seen_maps"):
		data.seen_maps = []
	if not data.has("seen_robots"):
		data.seen_robots = []
	if not mid.is_empty() and not mid in data.seen_maps:
		data.seen_maps.append(mid)
	for t in robots:
		if not str(t) in data.seen_robots:
			data.seen_robots.append(str(t))
	if write:
		save()


# ---------------------------------------------------------------- hero levels (persistent)
## Each hero has its own level (1..10). XP comes only from robots that hero destroys itself.
func hero_xp(id: String) -> int:
	return int(data.get("hero_xp", {}).get(id, 0))


func hero_level(id: String) -> int:
	var hl: Dictionary = workshop.hero_levels
	var lv := 1
	var left := hero_xp(id)
	for need in hl.need:
		if left < int(need):
			break
		left -= int(need)
		lv += 1
	return mini(lv, int(hl.max))


## [xp into this level, xp needed for the next] (both equal at max level)
func hero_level_progress(id: String) -> Array:
	var hl: Dictionary = workshop.hero_levels
	var left := hero_xp(id)
	for need in hl.need:
		if left < int(need):
			return [left, int(need)]
		left -= int(need)
	return [1, 1]


## Adds XP to a hero; each new level pays Time Shards. Returns [old level, new level, shards paid].
func add_hero_xp(id: String, amount: int) -> Array:
	var before := hero_level(id)
	if not data.has("hero_xp"):
		data.hero_xp = {}
	data.hero_xp[id] = hero_xp(id) + maxi(0, amount)
	var after := hero_level(id)
	var paid := (after - before) * int(workshop.hero_levels.shards_per_level)
	data.shards = shards() + paid
	save()
	return [before, after, paid]


## What a level gives, as text (for hero cards).
func hero_level_bonus_text(level: int) -> String:
	var pl: Dictionary = workshop.hero_levels.per_level
	var k := level - 1
	if k <= 0:
		return "No level bonus yet"
	return "+%d%% damage, +%d%% range, -%d%% ability cooldown" % [int(round(float(pl.damage) * k * 100)), int(round(float(pl.range) * k * 100)), int(round(float(pl.ability_cd) * k * 100))]


# ---------------------------------------------------------------- heroes
func hero() -> String:
	return str(data.get("hero", "ugo"))


func set_hero(id: String) -> void:
	data.hero = id
	save()


## A hero can be picked once it's owned (bought with Time Shards, or free).
func hero_unlocked(hero_def: Dictionary) -> bool:
	return hero_owned(str(hero_def.get("id", "")))


func hero_owned(id: String) -> bool:
	return id in data.get("owned_heroes", []) or id in workshop.shards.free_heroes


## Heroes go on sale once the player reaches their age (any map of that age unlocked).
func hero_available(hero_def: Dictionary) -> bool:
	var era := str(hero_def.get("era", ""))
	for m in _map_meta().values():
		if str(m.era) == era and is_unlocked(str(m.id)):
			return true
	return false


## Time Shard price: rises every age, and the second hero of each age costs more than the first.
func hero_cost(hero_def: Dictionary, heroes: Dictionary) -> int:
	var c: Dictionary = workshop.shards.hero_cost
	var era := str(hero_def.get("era", ""))
	var eras := []
	for m in _map_meta().values():
		if not str(m.era) in eras:
			eras.append(str(m.era))
	var idx := maxi(0, eras.find(era))
	var same := []
	for h in heroes:
		if str(heroes[h].era) == era:
			same.append(h)
	var second := same.find(str(hero_def.get("id", ""))) > 0
	return int(c.base) + int(c.per_era) * idx + (int(c.second) if second else 0)


func shards() -> int:
	return int(data.get("shards", 0))


func add_shards(n: int) -> void:
	data.shards = maxi(0, shards() + n)
	save()


func buy_hero(hero_def: Dictionary, heroes: Dictionary) -> bool:
	var id := str(hero_def.get("id", ""))
	if hero_owned(id) or not hero_available(hero_def):
		return false
	var cost := hero_cost(hero_def, heroes)
	if shards() < cost:
		return false
	data.shards = shards() - cost
	(data.owned_heroes as Array).append(id)
	save()
	return true


## Time Shards for one match (also paid on a loss for the waves you cleared).
func match_shards(map_meta: Dictionary, waves: int, won: bool, first: bool) -> int:
	var e: Dictionary = workshop.shards.earn
	var total := float(e.per_wave) * waves
	if won:
		total += float(e.win) * float(workshop.difficulty.get(str(map_meta.get("difficulty", "Normal")), 1.0))
	if first:
		total += float(e.first_clear)
	return int(floor(total))


## v0.9.2: heroes are bought now. Keep every hero the old Legacy-level rule had already unlocked.
func _migrate_heroes() -> void:
	var owned := []
	var hd = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json"))
	for id in hd.heroes:
		if legacy_level() >= int(hd.heroes[id].get("legacy_unlock", 1)):
			owned.append(id)
	data.owned_heroes = owned
	save()


# ---------------------------------------------------------------- settings
func setting(key: String):
	return data.settings.get(key, DEFAULT_SETTINGS.get(key))


func set_setting(key: String, value) -> void:
	data.settings[key] = value
	save()


func keybind(action: String) -> int:
	var kb = data.settings.get("keybinds", null)
	if kb is Dictionary and kb.has(action):
		return int(kb[action])
	return int(DEFAULT_KEYBINDS.get(action, KEY_NONE))


## Rebinds `action` to `keycode`. If another action already uses `keycode`, the two swap keys (game-rules.md section 2).
func set_keybind(action: String, keycode: int) -> void:
	if not (data.settings.get("keybinds") is Dictionary):
		data.settings["keybinds"] = DEFAULT_KEYBINDS.duplicate()
	var kb: Dictionary = data.settings["keybinds"]
	var old_key := keybind(action)
	for other in KEYBIND_ORDER:
		if other != action and int(kb.get(other, DEFAULT_KEYBINDS[other])) == keycode:
			kb[other] = old_key
	kb[action] = keycode
	save()


func keybind_label(action: String) -> String:
	var kc := keybind(action)
	if kc == KEY_SPACE:
		return "Space"
	var s := OS.get_keycode_string(kc)
	return s if s != "" else "?"


func reset_controls() -> void:
	data.settings["keybinds"] = DEFAULT_KEYBINDS.duplicate()
	data.settings["left_handed"] = false
	data.settings["ui_scale"] = DEFAULT_SETTINGS["ui_scale"]
	data.settings["place_mode"] = DEFAULT_SETTINGS["place_mode"]
	save()


# ---------------------------------------------------------------- legacy
func xp_needed(level: int) -> int:
	var x: Dictionary = legacy.xp
	return mini(int(x.level_base) + int(x.level_step) * level, int(x.level_max_cost))


func legacy_level() -> int:
	var lv := 1
	var left := int(data.get("legacy_xp", 0))
	while left >= xp_needed(lv):
		left -= xp_needed(lv)
		lv += 1
	return lv


## [xp into the current level, xp needed for the next level]
func legacy_progress() -> Array:
	var lv := 1
	var left := int(data.get("legacy_xp", 0))
	while left >= xp_needed(lv):
		left -= xp_needed(lv)
		lv += 1
	return [left, xp_needed(lv)]


## Legacy XP for one match. waves = waves cleared, won = beat the final wave, first = first ever win on this map.
func match_xp(map_meta: Dictionary, waves: int, won: bool, first: bool) -> int:
	var x: Dictionary = legacy.xp
	var mult := timeline_xp_mult() * float(x.difficulty.get(str(map_meta.get("difficulty", "Normal")), 1.0)) * float(x.era.get(str(map_meta.get("era", "Stone Age")), 1.0))
	var total := float(x.per_wave) * waves
	if won:
		total += float(x.win)
	total *= mult
	if first:
		total += float(x.first_clear) * timeline_xp_mult()
	return int(round(total))


## Adds XP and returns [old level, new level].
func add_xp(amount: int) -> Array:
	var before := legacy_level()
	data.legacy_xp = int(data.get("legacy_xp", 0)) + amount
	save()
	return [before, legacy_level()]


## Legacy perk points come only from reaching a New Timeline (Legacy level itself unlocks heroes).
func points_total() -> int:
	return timeline_bonus_points()


func points_spent() -> int:
	var n := 0
	for k in data.perks:
		n += int(data.perks[k])
	return n


func points_free() -> int:
	return points_total() - points_spent()


func perk_rank(id: String) -> int:
	return int(data.perks.get(id, 0))


func perk_def(id: String) -> Dictionary:
	return _perk_defs.get(id, {})


## Max rank grows with each New Timeline.
func perk_max(id: String) -> int:
	return int(perk_def(id).max) + int(legacy.timeline.max_rank_per) * (timeline() - 1)


func buy_perk(id: String) -> bool:
	var d := perk_def(id)
	if d.is_empty() or points_free() < 1 or perk_rank(id) >= perk_max(id):
		return false
	data.perks[id] = perk_rank(id) + 1
	save()
	return true


func reset_perks() -> void:
	data.perks = {}
	save()


## Human text for a perk at a given rank, e.g. "+9% robot gold".
func perk_text(id: String, rank: int) -> String:
	var d := perk_def(id)
	var v := float(d.per_rank) * rank
	return str(d.fmt).replace("{v}", str(int(round(v)))).replace("{p}", str(int(round(v * 100.0))))


## Totals handed to Sim.apply_perks().
func sim_perks() -> Dictionary:
	var out := {}
	for id in _perk_defs:
		out[id] = float(_perk_defs[id].per_rank) * perk_rank(id)
	return out


# ---------------------------------------------------------------- timelines (prestige)
## Beating the final map lets the player start a New Timeline: map progress resets, Legacy is kept and grows.
func timeline() -> int:
	return int(data.get("timeline", 1))


func timeline_bonus_points() -> int:
	return int(legacy.timeline.bonus_points_per) * (timeline() - 1)


func timeline_xp_mult() -> float:
	return 1.0 + float(legacy.timeline.xp_per) * (timeline() - 1)


func timeline_hp_mult() -> float:
	return 1.0 + float(legacy.timeline.robot_hp_per) * (timeline() - 1)


## True once every map of the current timeline has been beaten.
func can_new_timeline(map_order: Array) -> bool:
	for m in map_order:
		if not m in data.cleared:
			return false
	return not map_order.is_empty()


func start_new_timeline(map_order: Array) -> void:
	data.timeline = timeline() + 1
	data.best_timeline = maxi(int(data.get("best_timeline", 1)), timeline())
	data.unlocked = [map_order[0]]
	data.stars = {}
	data.cleared = []
	data.tab = ""
	data.towers = []
	data.scrap = {}
	data.erase("new_age")
	Arcade.regrant_kits()
	save()


# ---------------------------------------------------------------- workshop: Scrap and tower unlocks
## Every era has its own Scrap wallet that starts at 0, and its own towers to unlock.
## The Ranged tower of each era is free; the rest are bought with that era's Scrap.
func scrap(era: String) -> int:
	return int(data.get("scrap", {}).get(era, 0))


func add_scrap(era: String, amount: int) -> void:
	if not data.has("scrap"):
		data.scrap = {}
	data.scrap[era] = scrap(era) + amount
	save()


## Towers unlock in a fixed order per era, weakest first (data/workshop.json "order").
## The first one is free; each of the others must be bought with that era's Scrap, in order.
func unlock_rank(tid: String) -> int:
	return workshop.order.find(str(_towers[tid].lineage))


func tower_scrap_cost(tid: String) -> int:
	if unlock_rank(tid) < int(workshop.free):
		return 0
	return int(workshop.cost.get(str(_towers[tid].lineage), 200))


func tower_unlocked(tid: String) -> bool:
	return tower_scrap_cost(tid) == 0 or tid in data.get("towers", [])


## The era's tower that can be bought next ("" when all are unlocked).
func next_unlock(era: String) -> String:
	for tid in era_towers(era):
		if not tower_unlocked(tid):
			return tid
	return ""


func unlock_tower(tid: String) -> bool:
	if tower_unlocked(tid):
		return true
	var era := str(_towers[tid].get("era", "Stone Age"))
	if next_unlock(era) != tid:
		return false          # weaker towers come first
	var c := tower_scrap_cost(tid)
	if scrap(era) < c:
		return false
	data.scrap[era] = scrap(era) - c
	if not data.has("towers"):
		data.towers = []
	data.towers.append(tid)
	save()
	return true


## Scrap for one match: waves cleared, a win bonus and a first-clear bonus, scaled by difficulty.
func match_scrap(map_meta: Dictionary, waves: int, won: bool, first: bool) -> int:
	var e: Dictionary = workshop.earn
	var mult := float(workshop.difficulty.get(str(map_meta.get("difficulty", "Normal")), 1.0))
	var total := float(e.per_wave) * waves
	if won:
		total += float(e.win)
	total *= mult
	if first:
		total += float(e.first_clear)
	return int(round(total))


func era_towers(era: String) -> Array:
	var out := []
	for lin in workshop.order:
		for tid in _towers:
			if str(_towers[tid].lineage) == lin and str(_towers[tid].get("era", "Stone Age")) == era:
				out.append(tid)
	return out


## How many of the era's towers are unlocked (1..4); each one past the first adds the Workshop tech bonus.
func era_unlocked_count(era: String) -> int:
	var n := 0
	for tid in era_towers(era):
		if tower_unlocked(tid):
			n += 1
	return n


func tech_mult(era: String) -> float:
	return 1.0 + float(workshop.get("tech_bonus", 0.0)) * maxi(0, era_unlocked_count(era) - 1)


# ---------------------------------------------------------------- new age (menu highlight)
## The age a win just opened ("new_age"): the main menu and map select mark it NEW until the player opens its tab or
## plays a match there.
func new_age() -> String:
	return str(data.get("new_age", ""))


func clear_new_age() -> void:
	if data.has("new_age"):
		data.erase("new_age")
		save()
