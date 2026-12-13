## Autoload: which map to play next and the player's saved progress
## (unlocks, best stars, chosen hero, settings and the persistent Legacy level + perk tree).
extends Node

const Store := preload("res://game/store.gd")   # Fizz purchases: asked from the Arcade, never saved here
const SAVE_PATH := "user://save.json"
const DEFAULT_SETTINGS := {"music": 0.7, "sfx": 1.0, "auto_start": true, "shake": true, "popups": true, "glow": true, "ui_scale": 1.15, "gfx": -1, "place_mode": 0,
	# Settings > Controls (game/controls.gd): saved key and controller bindings (only what the player changed), the
	# controller cursor's speed and dead zone, list drag speed, left-handed HUD and the moved HUD pieces (screen fractions)
	"keys": {}, "pad": {}, "stick_sens": 1.0, "deadzone": 0.15, "drag_sens": 1.0, "left_handed": false, "layout": {}}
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
	begin_update()
	var saved := _read_profile(SAVE_PATH)
	if saved.is_empty():
		saved = _read_profile(BACKUP_PATH)
		if FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH):
			if saved.is_empty():
				_save_blocked = true
				save_notice = "Save unreadable. Progress is temporary. Your files have been preserved."
			else:
				save_notice = "Recovered progress from the last backup."
	else:
		_primary_valid = true
	if saved.has("evo_xp") and not saved.has("legacy_xp"):
		saved["legacy_xp"] = saved["evo_xp"]
	saved.erase("evo_xp")
	var had_legacy := saved.has("legacy_xp")
	data.merge(saved, true)
	_fix_settings()
	if not had_legacy:
		_migrate_old_save()
	if not data.has("towers"):
		_migrate_towers()
	if not data.has("owned_heroes"):
		_migrate_heroes()
	_limit_perks()
	_boot_guard()
	end_update()


## Fills settings an older save lacks; a nested setting of the wrong type (hand-edited or damaged) goes back to its default.
func _fix_settings() -> void:
	var st: Dictionary = data.settings
	for k in DEFAULT_SETTINGS:
		var d = DEFAULT_SETTINGS[k]
		if not st.has(k) or (d is Dictionary and not st[k] is Dictionary) or (d is bool and not st[k] is bool):
			st[k] = d.duplicate() if d is Dictionary else d


func _limit_perks() -> void:
	# Reclaim only excess ranks before checking the old points economy.
	for id in data.perks.keys():
		if _perk_defs.has(id):
			data.perks[id] = clampi(perk_rank(id), 0, perk_max(id))
	if points_spent() > points_total():
		data.perks = {}      # pre-v0.8 points came from levels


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


const BACKUP_PATH := SAVE_PATH + ".bak"
var _primary_valid := false
var _save_blocked := false
var _update_depth := 0
var _dirty := false
var save_notice := ""


func _read_profile(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var profile: Dictionary = json.data
	if not profile.has("stars") and not profile.has("unlocked"):
		return {}
	for key in ["settings", "perks", "stars", "scrap", "hero_xp"]:
		if profile.has(key) and not profile[key] is Dictionary:
			return {}
	for key in ["unlocked", "cleared", "towers", "owned_heroes", "seen_maps", "seen_robots"]:
		if profile.has(key) and not profile[key] is Array:
			return {}
	return profile


## Group dependent changes (migrations, a match payout) into one durable update.
func begin_update() -> void:
	_update_depth += 1


func end_update() -> void:
	assert(_update_depth > 0)
	_update_depth -= 1
	if _update_depth == 0 and _dirty:
		save()


func save() -> void:
	_dirty = true
	if _update_depth > 0 or _save_blocked:
		return
	if not _write_profile():
		save_notice = "Unable to save progress. Check available storage."
		push_error(save_notice)
		return
	_primary_valid = true
	_dirty = false


func _write_profile() -> bool:
	var temp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return false
	var payload := JSON.stringify(data)
	f.store_string(payload)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok or FileAccess.get_file_as_string(temp) != payload:
		return false
	if _primary_valid and DirAccess.rename_absolute(SAVE_PATH, BACKUP_PATH) != OK:
		return false
	if DirAccess.rename_absolute(temp, SAVE_PATH) != OK:
		if _primary_valid:
			_primary_valid = DirAccess.rename_absolute(BACKUP_PATH, SAVE_PATH) == OK
		return false
	return true


# ---------------------------------------------------------------- maps
func is_unlocked(map_id: String) -> bool:
	return map_id in data.unlocked


## Playable now: unlocked in the campaign, or bought in the Arcade store (a purchase gives no stars or clears).
func can_play(map_id: String) -> bool:
	return is_unlocked(map_id) or Store.map_bought(map_id)


## Any map of this age playable (its tabs open in the menus).
func era_reachable(era: String) -> bool:
	for m in _map_meta().values():
		if str(m.era) == era and can_play(str(m.id)):
			return true
	return false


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
	# a map opened only by a store purchase is no shortcut: winning there doesn't open the next one
	if i != -1 and is_unlocked(map_id) and i + 1 < map_order.size() and not is_unlocked(map_order[i + 1]):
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


## 0 = High, 1 = Medium (no MSAA / glow / shadows), 2 = Low (also lighter effects and a lower 3D resolution).
## -1 in the save means Auto: the Homebrew Arcade app's graphics tier (or the browser's memory and cores), off the web
## Medium on PowerVR GPUs and High elsewhere; then one step lower for each slow first 5 seconds of battle this session.
var _auto_gfx := -1                  # the Auto level, worked out once (it's asked for many times a frame)
var gfx_session_drop := 0            # Auto stepped down this session for a slow frame rate (never saved, never raised)
var gfx_session_min := 0             # after the browser lost the graphics context: Low for the rest of the session
var gfx_auto_settled := false        # Auto ran fast enough once: stop measuring this session
func gfx_level() -> int:
	var g := int(data.settings.get("gfx", -1))
	var lv := clampi(g, 0, 2) if g >= 0 else mini(gfx_auto_base() + gfx_session_drop, 2)
	return maxi(lv, gfx_session_min)


func gfx_auto_base() -> int:
	if _auto_gfx >= 0:
		return _auto_gfx
	var arc := get_node_or_null("/root/Arcade")
	var a := -1
	if arc != null and arc.is_node_ready():
		a = int(arc.auto_level())
	if a < 0:
		var gpu := (RenderingServer.get_video_adapter_vendor() + " " + RenderingServer.get_video_adapter_name()).to_lower()
		a = 1 if ("powervr" in gpu or "imagination" in gpu or "img " in gpu) else 0
	if arc != null and arc.is_node_ready():
		_auto_gfx = a                    # (asked before the bridge started: worked out again next time)
	return a


## Auto only: one level lower for the rest of the session. False when already Low or not on Auto.
func gfx_step_down() -> bool:
	if int(data.settings.get("gfx", -1)) >= 0 or gfx_level() >= 2:
		return false
	gfx_session_drop += 1
	return true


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
	return id in data.get("owned_heroes", []) or id in workshop.shards.free_heroes or Store.hero_bought(id)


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


## Rank growth stops before a full refund, a free purchase, zero cooldown or hero rank 11.
const PERK_LIMITS := {"sell": 7, "cost": 49, "ability_cd": 16, "hero_level": 9}


func perk_max(id: String) -> int:
	var limit := int(perk_def(id).max) + int(legacy.timeline.max_rank_per) * (timeline() - 1)
	return mini(limit, int(PERK_LIMITS.get(id, limit)))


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


## Can be built in battle: unlocked with Scrap, or its blueprint bought in the Arcade store. Only Scrap unlocks count
## toward the Workshop tech bonus (era_unlocked_count / tech_mult use tower_unlocked).
func tower_access(tid: String) -> bool:
	return tower_unlocked(tid) or Store.tower_bought(tid)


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
