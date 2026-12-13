## The Fizz store: the catalog (permanent ids and prices), who owns what, bundle pricing, Looks and power-up rules.
## Static functions only (preload it: const Store := preload("res://game/store.gd")), so the Progress autoload, the game
## scene and the tests share one answer.
##
## Ownership is never kept in the save: a permanent item is owned when the Arcade says so (Arcade.owns / purchases(),
## asked at every start), or when the player owns an age bundle that lists it. Bundle membership is a fixed, versioned
## list (age_01_v1 ...): a later catalog edit makes a new version and never takes an item away from a bundle sold before.
## Earning an item through play stays in Progress (Time Shards, Scrap, campaign wins); Progress asks owns_item() for the
## bought half. A purchase grants access only: never stars, campaign clears, the Workshop tech bonus or Legacy.
extends RefCounted

const VERSION := 1

# ---------------------------------------------------------------- prices (Fizz), all in one place
## Heroes: the first hero of an age costs HERO_BASE + HERO_PER_AGE per age, the second HERO_SECOND more
## (Mara 700, Kira 650, Tarek 750 ... Unit Zero 1150). Ugo is free.
const HERO_BASE := 600
const HERO_PER_AGE := 50
const HERO_SECOND := 100
## Tower blueprints by lineage. Each age's Ranged tower is its free starter.
const TOWER_PRICE := {"Control": 250, "Brute": 350, "Siege": 450}
## Maps by their place in their age (Normal, Hard, Brutal). Mammoth Valley is the free starter.
const MAP_PRICE := [250, 300, 350]
const FREE_MAPS := ["mammoth_valley"]
const BUNDLE_ROUND := 25

## "Complete this age" bundles. FIXED: never edit an id's list; add age_XX_v2 instead.
const BUNDLES := {
	"age_01_v1": {"era": "Stone Age", "price": 1250, "items": ["hero_mara", "tower_tar_shaman", "tower_club_warrior", "tower_boulder_catapult", "map_glacier_pass", "map_volcano_ridge"]},
	"age_02_v1": {"era": "Bronze Age", "price": 1750, "items": ["hero_kira", "hero_tarek", "tower_sun_priest", "tower_spear_guard", "tower_torsion_catapult", "map_river_delta", "map_desert_citadel", "map_copper_canyon"]},
	"age_03_v1": {"era": "Iron Age", "price": 1750, "items": ["hero_brenna", "hero_kael", "tower_druid", "tower_axe_warrior", "tower_ballista", "map_highland_ford", "map_ember_forge", "map_mirefen_bog"]},
	"age_04_v1": {"era": "Classical Age", "price": 1750, "items": ["hero_cassia", "hero_theron", "tower_oracle", "tower_legionary", "tower_onager", "map_olive_hills", "map_marble_coast", "map_acropolis"]},
	"age_05_v1": {"era": "Medieval Age", "price": 1750, "items": ["hero_aldric", "hero_wren", "tower_alchemist", "tower_knight", "tower_trebuchet", "map_hedgerow_fields", "map_castle_siege", "map_darkwood"]},
	"age_06_v1": {"era": "Gunpowder Age", "price": 1750, "items": ["hero_isla", "hero_marco", "tower_war_drummer", "tower_halberdier", "tower_cannon", "map_smugglers_harbor", "map_star_fort", "map_jungle_outpost"]},
	"age_07_v1": {"era": "Industrial Age", "price": 1750, "items": ["hero_ada", "hero_jim", "tower_tesla_coil", "tower_steam_brawler", "tower_field_gun", "map_railyard", "map_foundry_row", "map_smog_city"]},
	"age_08_v1": {"era": "Modern Age", "price": 1750, "items": ["hero_maya", "hero_ken", "tower_emp_tower", "tower_flamethrower", "tower_missile_launcher", "map_suburbia", "map_airbase", "map_downtown"]},
	"age_09_v1": {"era": "Digital Age", "price": 1750, "items": ["hero_nova", "hero_glitch", "tower_cryo_field", "tower_mech_brawler", "tower_plasma_mortar", "map_neon_grid", "map_dish_array", "map_cleanroom"]},
	"age_10_v1": {"era": "The Data Center", "price": 1750, "items": ["hero_vega", "hero_zero", "tower_firewall", "tower_titan_mech", "tower_nova_artillery", "map_server_hall", "map_coolant_vaults", "map_the_core"]},
}

# ---------------------------------------------------------------- Looks (permanent cosmetics, no ads)
## Hero skins recolour the hero's own model (multiply tint, plus a soft added glow): in battle, while placing and in
## the previews. kind "skin", "towers" (a set for one age's towers), "portal" (the time portal's vortex), "banner".
const LOOKS := {
	"skin_ugo_glacial": {"kind": "skin", "hero": "ugo", "name": "Glacial Hide", "price": 350,
		"mul": [0.6, 0.84, 1.0], "add": [0.02, 0.07, 0.13]},
	"skin_mara_obsidian": {"kind": "skin", "hero": "mara", "name": "Obsidian", "price": 350,
		"mul": [0.5, 0.46, 0.62], "add": [0.09, 0.02, 0.13]},
	"skin_tarek_molten": {"kind": "skin", "hero": "tarek", "name": "Molten Bronze", "price": 350,
		"mul": [1.0, 0.62, 0.3], "add": [0.2, 0.06, 0.0]},
	"skin_glitch_neon": {"kind": "skin", "hero": "glitch", "name": "Neon", "price": 350,
		"mul": [0.86, 0.42, 1.0], "add": [0.04, 0.12, 0.17]},
	"towers_stone_frost": {"kind": "towers", "era": "Stone Age", "name": "Frostbite Set", "price": 500,
		"mul": [0.72, 0.88, 1.0], "add": [0.02, 0.05, 0.1]},
	"towers_bronze_sun": {"kind": "towers", "era": "Bronze Age", "name": "Sunforged Set", "price": 500,
		"mul": [1.0, 0.86, 0.5], "add": [0.1, 0.06, 0.0]},
	"towers_iron_black": {"kind": "towers", "era": "Iron Age", "name": "Blackiron Set", "price": 500,
		"mul": [0.55, 0.55, 0.6], "add": [0.1, 0.03, 0.0]},
	"towers_classical_marble": {"kind": "towers", "era": "Classical Age", "name": "Marble Set", "price": 500,
		"mul": [1.0, 1.0, 1.0], "add": [0.14, 0.13, 0.11]},
	"towers_medieval_royal": {"kind": "towers", "era": "Medieval Age", "name": "Royal Set", "price": 500,
		"mul": [0.78, 0.6, 1.0], "add": [0.05, 0.02, 0.1]},
	"towers_gunpowder_crimson": {"kind": "towers", "era": "Gunpowder Age", "name": "Crimson Set", "price": 500,
		"mul": [1.0, 0.55, 0.5], "add": [0.1, 0.0, 0.0]},
	"towers_industrial_brass": {"kind": "towers", "era": "Industrial Age", "name": "Polished Brass Set", "price": 500,
		"mul": [1.0, 0.82, 0.48], "add": [0.08, 0.05, 0.0]},
	"towers_modern_arctic": {"kind": "towers", "era": "Modern Age", "name": "Arctic Camo Set", "price": 500,
		"mul": [0.88, 0.94, 1.0], "add": [0.12, 0.13, 0.15]},
	"towers_digital_neon": {"kind": "towers", "era": "Digital Age", "name": "Neon Set", "price": 500,
		"mul": [1.0, 0.5, 1.0], "add": [0.06, 0.0, 0.1]},
	"towers_datacenter_obsidian": {"kind": "towers", "era": "The Data Center", "name": "Obsidian Set", "price": 500,
		"mul": [0.45, 0.5, 0.58], "add": [0.0, 0.08, 0.12]},
	"portal_ember": {"kind": "portal", "name": "Ember Rift", "price": 250,
		"cols": [[1.0, 0.35, 0.05, 0.95], [1.0, 0.75, 0.2, 0.8], [1.0, 0.2, 0.1, 0.55], [1.0, 0.95, 0.7, 0.5]], "light": [1.0, 0.55, 0.25]},
	"portal_verdant": {"kind": "portal", "name": "Verdant Rift", "price": 250,
		"cols": [[0.1, 0.8, 0.3, 0.95], [0.6, 1.0, 0.3, 0.8], [0.1, 1.0, 0.75, 0.55], [0.9, 1.0, 0.8, 0.5]], "light": [0.45, 1.0, 0.5]},
	"portal_void": {"kind": "portal", "name": "Void Rift", "price": 250,
		"cols": [[0.45, 0.05, 0.75, 0.95], [0.9, 0.3, 1.0, 0.8], [0.25, 0.1, 0.6, 0.55], [1.0, 0.8, 1.0, 0.5]], "light": [0.7, 0.35, 1.0]},
	"banner_gold": {"kind": "banner", "name": "Golden Banners", "price": 300,
		"col": [1.0, 0.82, 0.25], "outline": [0.32, 0.16, 0.0]},
}

# ---------------------------------------------------------------- power-ups (one-time Fizz items: no id, never banked)
## when: "pre" before wave 1, "combat" while robots are on the field, "break" between waves (no robots), "any" in battle
## (still alive), "defeat" on the defeat screen, "results" after a settled result.
## ad: a Watch ad button may sit next to the 150 Fizz button (never in active combat).
const POWERS := {
	"salvage": {"name": "Salvage Drop", "price": 75, "when": "pre", "ad": false,
		"desc": "+100 battle gold before wave 1."},
	"time_brake": {"name": "Time Brake", "price": 100, "when": "combat", "ad": false,
		"desc": "Slows every robot by 40% for 5 seconds (bosses half as much)."},
	"rift_beacon": {"name": "Rift Beacon", "price": 100, "when": "combat", "ad": false, "cloak_only": true,
		"desc": "Reveals cloaked robots for 10 seconds."},
	"forge_spark": {"name": "Forge Spark", "price": 100, "when": "combat", "ad": false,
		"desc": "Your towers attack 20% faster for 6 seconds (the stronger of this and Forge Fury applies)."},
	"field_engineer": {"name": "Field Engineer", "price": 100, "when": "break", "ad": false,
		"desc": "Your next tower upgrade costs up to 150 gold less."},
	"gate_shield": {"name": "Gate Shield", "price": 150, "when": "any", "ad": true,
		"desc": "Absorbs the next 10 lives of leak damage. It can't bring the base back."},
	"recall": {"name": "Emergency Recall", "price": 150, "when": "combat", "ad": false,
		"desc": "Pulls up to 10 robots (no bosses) back 15% of their route. Once per wave."},
	"rewind": {"name": "Wave Rewind", "price": 150, "when": "defeat", "ad": true,
		"desc": "Back to the last safe wave checkpoint, as it was. One continue per run."},
	"workshop_rush": {"name": "Workshop Rush", "price": 150, "when": "results", "ad": true,
		"desc": "Matches the Scrap you just earned (up to 50)."},
	"shard_bonus": {"name": "Time Shard Bonus", "price": 150, "when": "results", "ad": true,
		"desc": "Matches the Time Shards you earned in combat (up to 15)."},
	"hero_training": {"name": "Hero Training", "price": 150, "when": "results", "ad": true,
		"desc": "Matches the hero XP you just earned (up to 250)."},
	"legacy_study": {"name": "Legacy Study", "price": 150, "when": "results", "ad": true,
		"desc": "Matches the Legacy XP you just earned (up to 100)."},
}
const BATTLE_POWERS := ["salvage", "time_brake", "rift_beacon", "forge_spark", "field_engineer", "gate_shield", "recall"]
const RESULT_BONUSES := ["workshop_rush", "shard_bonus", "hero_training", "legacy_study"]
const BONUS_CAP := {"workshop_rush": 50, "shard_bonus": 15, "hero_training": 250, "legacy_study": 100}
# effect sizes (sim methods)
const SALVAGE_GOLD := 100
const BRAKE_SLOW := 0.4
const BRAKE_SECS := 5.0
const BEACON_SECS := 10.0
const SPARK_SPEED := 0.2
const SPARK_SECS := 6.0
const ENGINEER_CREDIT := 150
const SHIELD_LIVES := 10
const RECALL_COUNT := 10
const RECALL_FRAC := 0.15

# ---------------------------------------------------------------- test seams
## Tests swap in a stub Arcade (store_available/owns) and an in-memory Progress.
static var arcade_override = null
static var progress_override = null
static var _data := {}


static func _arcade():
	if arcade_override != null:
		return arcade_override
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Arcade") if tree != null else null


static func _progress():
	if progress_override != null:
		return progress_override
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Progress") if tree != null else null


static func _json(path: String):
	if not _data.has(path):
		_data[path] = JSON.parse_string(FileAccess.get_file_as_string(path))
	return _data[path]


# ---------------------------------------------------------------- availability
## Paid offers show only inside the Homebrew Arcade (window.homebrew present). Off the Arcade everything earned
## through play still works and no price is shown.
static func available() -> bool:
	var a = _arcade()
	return a != null and bool(a.store_available())


static func ads_available() -> bool:
	var a = _arcade()
	return available() and bool(a.ads_available())


## A permanent id bought directly, or inside an owned age bundle.
static func owns_item(pid: String) -> bool:
	var a = _arcade()
	if a == null or not bool(a.store_available()) or pid == "":
		return false
	if a.owns(pid):
		return true
	for bid in BUNDLES:
		if pid in BUNDLES[bid].items and a.owns(bid):
			return true
	return false


static func owns_look(lid: String) -> bool:
	return LOOKS.has(lid) and owns_item(lid)


# ---------------------------------------------------------------- ids
static func hero_pid(hid: String) -> String:
	return "hero_" + hid


static func tower_pid(tid: String) -> String:
	return "tower_" + tid


static func map_pid(mid: String) -> String:
	return "map_" + mid


static func hero_bought(hid: String) -> bool:
	return owns_item(hero_pid(hid))


static func tower_bought(tid: String) -> bool:
	return owns_item(tower_pid(tid))


static func map_bought(mid: String) -> bool:
	return owns_item(map_pid(mid))


# ---------------------------------------------------------------- catalog, built from data/*.json
static func eras() -> Array:
	var out := []
	for m in _json("res://data/maps.json").maps:
		if not str(m.era) in out:
			out.append(str(m.era))
	return out


static func heroes() -> Dictionary:
	return _json("res://data/heroes.json").heroes


static func towers() -> Dictionary:
	return _json("res://data/towers.json")


static func maps() -> Array:
	return _json("res://data/maps.json").maps


static func free_heroes() -> Array:
	return _json("res://data/workshop.json").shards.free_heroes


## Fizz price of a hero (0 = free starter).
static func hero_price(hid: String) -> int:
	var hs := heroes()
	if not hs.has(hid) or hid in free_heroes():
		return 0
	var era := str(hs[hid].era)
	var same := []
	for h in hs:
		if str(hs[h].era) == era and not h in free_heroes():
			same.append(h)
	# Stone Age: Ugo is free, so Mara is that age's "second" hero (700), like every age's second.
	var second: bool = same.find(hid) > 0 or era == str(eras()[0])
	return HERO_BASE + HERO_PER_AGE * maxi(0, eras().find(era)) + (HERO_SECOND if second else 0)


## Fizz price of a tower blueprint (0 = the age's free starter).
static func tower_price(tid: String) -> int:
	var ts := towers()
	if not ts.has(tid):
		return 0
	return int(TOWER_PRICE.get(str(ts[tid].lineage), 0))


## Fizz price of a map (0 = the free first map).
static func map_price(mid: String) -> int:
	if mid in FREE_MAPS:
		return 0
	var era := ""
	for m in maps():
		if str(m.id) == mid:
			era = str(m.era)
	var k := 0
	for m in maps():
		if str(m.era) != era:
			continue
		if str(m.id) == mid:
			return int(MAP_PRICE[mini(k, MAP_PRICE.size() - 1)])
		k += 1
	return 0


## Every permanent item: [{pid, kind, id, name, era, price}], in age order (heroes, towers, maps of each age).
static func catalog() -> Array:
	var out := []
	for era in eras():
		out.append_array(era_items(era))
	return out


static func era_items(era: String) -> Array:
	var out := []
	var hs := heroes()
	for hid in hs:
		if str(hs[hid].era) == era and hero_price(hid) > 0:
			out.append({"pid": hero_pid(hid), "kind": "hero", "id": hid, "name": str(hs[hid].name), "era": era, "price": hero_price(hid)})
	var ts := towers()
	for lin in ["Control", "Brute", "Siege"]:
		for tid in ts:
			if str(ts[tid].era) == era and str(ts[tid].lineage) == lin and tower_price(tid) > 0:
				out.append({"pid": tower_pid(tid), "kind": "tower", "id": tid, "name": str(ts[tid].name), "era": era, "price": tower_price(tid)})
	for m in maps():
		if str(m.era) == era and map_price(str(m.id)) > 0:
			out.append({"pid": map_pid(str(m.id)), "kind": "map", "id": str(m.id), "name": str(m.name), "era": era, "price": map_price(str(m.id))})
	return out


static func item(pid: String) -> Dictionary:
	for it in catalog():
		if it.pid == pid:
			return it
	return {}


static func price_of(pid: String) -> int:
	if LOOKS.has(pid):
		return int(LOOKS[pid].price)
	if BUNDLES.has(pid):
		return int(BUNDLES[pid].price)
	return int(item(pid).get("price", 0))


# ---------------------------------------------------------------- having an item (earned OR bought)
## True when the player can use the item now: earned through play or bought (directly or in a bundle).
static func has_item(pid: String, prog = null) -> bool:
	if prog == null:
		prog = _progress()
	if pid.begins_with("hero_"):
		return prog.hero_owned(pid.trim_prefix("hero_"))
	if pid.begins_with("tower_"):
		return prog.tower_access(pid.trim_prefix("tower_"))
	if pid.begins_with("map_"):
		return prog.can_play(pid.trim_prefix("map_"))
	return owns_item(pid)


# ---------------------------------------------------------------- bundles
static func bundle_for(era: String) -> String:
	for bid in BUNDLES:
		if str(BUNDLES[bid].era) == era:
			return bid
	return ""


## The bundle's items the player doesn't have yet (earned or bought).
static func bundle_missing(bid: String, prog = null) -> Array:
	var out := []
	for pid in BUNDLES[bid].items:
		if not has_item(pid, prog):
			out.append(pid)
	return out


static func bundle_full_value(bid: String) -> int:
	var t := 0
	for pid in BUNDLES[bid].items:
		t += price_of(pid)
	return t


## The bundle's offer now: {state: "bundle"|"single"|"complete", price, missing, pid (the single item's)}.
## Partial ownership: bundle price x remaining share of the individual prices, rounded down to 25 Fizz.
static func bundle_offer(bid: String, prog = null) -> Dictionary:
	var missing := bundle_missing(bid, prog)
	if owns_item(bid) or missing.is_empty():
		return {"state": "complete", "price": 0, "missing": []}
	if missing.size() == 1:
		return {"state": "single", "price": price_of(missing[0]), "missing": missing, "pid": missing[0]}
	var left := 0
	for pid in missing:
		left += price_of(pid)
	var full := bundle_full_value(bid)
	var price := int(BUNDLES[bid].price)
	if left < full:
		price = int(floor(float(price) * float(left) / float(full) / BUNDLE_ROUND)) * BUNDLE_ROUND
	return {"state": "bundle", "price": price, "missing": missing, "value": left}


# ---------------------------------------------------------------- looks
static func looks_of(kind: String) -> Array:
	var out := []
	for lid in LOOKS:
		if str(LOOKS[lid].kind) == kind:
			out.append(lid)
	return out


static func skins_for(hid: String) -> Array:
	return looks_of("skin").filter(func(l): return str(LOOKS[l].hero) == hid)


## The player's chosen look for a slot ("skin:<hero>", "towers:<era>", "portal", "banner"), only if still owned.
## Only the selection is saved (Progress.data.looks); ownership comes from the Arcade every time.
static func selected(slot: String, prog = null) -> String:
	if prog == null:
		prog = _progress()
	if prog == null:
		return ""
	var lid := str((prog.data.get("looks", {}) as Dictionary).get(slot, ""))
	return lid if owns_look(lid) else ""


static func select(slot: String, lid: String, prog = null) -> void:
	if prog == null:
		prog = _progress()
	if not prog.data.has("looks") or not prog.data.looks is Dictionary:
		prog.data.looks = {}
	if lid == "":
		prog.data.looks.erase(slot)
	else:
		prog.data.looks[slot] = lid
	prog.save()


static func slot_of(lid: String) -> String:
	var d: Dictionary = LOOKS.get(lid, {})
	match str(d.get("kind", "")):
		"skin":
			return "skin:" + str(d.hero)
		"towers":
			return "towers:" + str(d.era)
		"portal":
			return "portal"
		"banner":
			return "banner"
	return ""


# ---------------------------------------------------------------- post-battle bonuses
## The bonuses one settled solo result can offer: [{id, amount}], zero-value offers left out.
## earned: {"scrap", "shards" (combat shards only: no first-clear, no hero-level shards), "hero_xp", "legacy_xp"}.
## hero_room: hero XP left before the level limit.
static func bonus_offers(earned: Dictionary, hero_room: int) -> Array:
	var out := []
	var amounts := {
		"workshop_rush": mini(BONUS_CAP.workshop_rush, int(earned.get("scrap", 0))),
		"shard_bonus": mini(BONUS_CAP.shard_bonus, int(earned.get("shards", 0))),
		"hero_training": mini(mini(BONUS_CAP.hero_training, int(earned.get("hero_xp", 0))), maxi(0, hero_room)),
		"legacy_study": mini(BONUS_CAP.legacy_study, int(earned.get("legacy_xp", 0))),
	}
	for id in RESULT_BONUSES:
		if int(amounts[id]) > 0:
			out.append({"id": id, "amount": int(amounts[id])})
	return out


## The waves of a map that bring cloaked robots (the Rift Beacon is only offered there).
static func has_cloaked(defs: Dictionary) -> bool:
	for w in defs.get("waves", []):
		for g in w:
			if bool(defs.enemies.get(str(g.type), {}).get("cloak", false)):
				return true
	return false
