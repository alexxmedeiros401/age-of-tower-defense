## godot --headless --path . --script res://tests/store_regression.gd
## Arcade store: entitlements, prices, bundles, power-up effects and the one-continue limit, against a stub Arcade
## and an in-memory Progress (nothing is written to the player's profile).
extends SceneTree

const Store := preload("res://game/store.gd")
const RunPowers := preload("res://game/run_powers.gd")

var failures := 0
var checks := 0


class StubArcade:
	var on := true
	var ads := true
	var ids: Array = []

	func store_available() -> bool:
		return on

	func ads_available() -> bool:
		return ads

	func owns(id: String) -> bool:
		return id in ids

	func owned() -> Array:
		return ids.duplicate()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _init() -> void:
	call_deferred("_run")


func fresh_progress():
	var live := root.get_node("Progress")
	var p = load("res://game/progress.gd").new()
	p._save_blocked = true
	p.legacy = live.legacy
	p._perk_defs = live._perk_defs
	p.workshop = live.workshop
	p._towers = live._towers
	return p


func battle(mid := "mammoth_valley") -> Sim:
	var map := Defs.load_map(mid)
	var s := Sim.new()
	s.setup(Defs.load_all(map), map)
	s.set_hero("ugo")
	return s


func _run() -> void:
	var arc := StubArcade.new()
	Store.arcade_override = arc
	var p = fresh_progress()
	Store.progress_override = p
	prices()
	entitlements(arc, p)
	bundles(arc, p)
	looks(arc, p)
	powers()
	rewind()
	ads_and_bonuses()
	off_arcade(arc, p)
	Store.arcade_override = null
	Store.progress_override = null
	p.free()
	print("Store checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)


# ---------------------------------------------------------------- exact catalog prices
func prices() -> void:
	var want := {"ugo": 0, "mara": 700, "kira": 650, "tarek": 750, "brenna": 700, "kael": 800, "vega": 1050, "zero": 1150}
	for hid in want:
		check(Store.hero_price(hid) == want[hid], "Hero price %s = %d (got %d)" % [hid, want[hid], Store.hero_price(hid)])
	var tw := {"tar_shaman": 250, "club_warrior": 350, "boulder_catapult": 450, "sun_priest": 250, "torsion_catapult": 450}
	for tid in tw:
		check(Store.tower_price(tid) == tw[tid], "Tower price " + tid)
	for tid in Store.towers():
		if str(Store.towers()[tid].lineage) == "Ranged":
			check(Store.tower_price(tid) == 0, "Ranged starter free: " + tid)
	var mp := {"mammoth_valley": 0, "glacier_pass": 300, "volcano_ridge": 350, "river_delta": 250, "desert_citadel": 300, "copper_canyon": 350}
	for mid in mp:
		check(Store.map_price(mid) == mp[mid], "Map price " + mid)
	check(Store.price_of("age_01_v1") == 1250 and Store.price_of("age_02_v1") == 1750, "Bundle prices")
	check(Store.price_of("skin_ugo_glacial") == 350 and Store.price_of("towers_bronze_sun") == 500, "Look prices")
	check(Store.price_of("portal_void") == 250 and Store.price_of("banner_gold") == 300, "Portal and banner prices")
	var pw := {"salvage": 75, "time_brake": 100, "rift_beacon": 100, "forge_spark": 100, "field_engineer": 100,
		"gate_shield": 150, "recall": 150, "rewind": 150, "workshop_rush": 150, "shard_bonus": 150, "hero_training": 150, "legacy_study": 150}
	for id in pw:
		check(int(Store.POWERS[id].price) == pw[id], "Power price " + id)
	# Fixed bundle lists cover exactly the age's paid items, in catalog order.
	for bid in Store.BUNDLES:
		var items: Array = Store.era_items(str(Store.BUNDLES[bid].era)).map(func(it): return it.pid)
		check(items == Store.BUNDLES[bid].items, "Bundle list matches the catalog: " + bid)


# ---------------------------------------------------------------- earned OR bought, and no progress from buying
func entitlements(arc: StubArcade, p) -> void:
	var tech_before: float = p.tech_mult("Stone Age")
	check(not p.hero_owned("tarek") and not p.tower_access("tar_shaman") and not p.can_play("glacier_pass"), "Nothing before buying")
	arc.ids = ["hero_tarek", "tower_tar_shaman", "map_glacier_pass"]
	check(p.hero_owned("tarek") and not p.hero_owned("kira"), "Bought hero owned, others not")
	check(p.tower_access("tar_shaman") and not p.tower_unlocked("tar_shaman"), "Bought blueprint buildable, not Scrap-unlocked")
	check(is_equal_approx(p.tech_mult("Stone Age"), tech_before), "A bought blueprint adds no tech bonus")
	check(p.can_play("glacier_pass") and not p.is_unlocked("glacier_pass"), "Bought map playable, not unlocked")
	check(p.era_reachable("Stone Age"), "Era reachable")
	var order := ["mammoth_valley", "glacier_pass", "volcano_ridge"]
	var win: Array = p.record_win("glacier_pass", 0, order)
	check(str(win[1]) == "" and not p.is_unlocked("volcano_ridge"), "Winning a bought map opens no next map")
	check(not p.data.unlocked.has("glacier_pass"), "Bought map isn't added to unlocked")
	arc.ids = ["age_03_v1"]
	check(p.hero_owned("brenna") and p.tower_access("ballista") and p.can_play("mirefen_bog"), "Bundle grants its items")
	check(not p.hero_owned("tarek") and not p.can_play("desert_citadel"), "Bundle grants nothing outside it")
	var saved := JSON.stringify(p.data)
	for pid in ["hero_tarek", "tower_tar_shaman", "map_glacier_pass", "age_03_v1"]:
		check(saved.find(pid) == -1, "Purchase not in the save: " + pid)
	# Earned things stay earned without the Arcade's ids.
	arc.ids = []
	p.data["towers"] = ["club_warrior"]
	check(p.tower_access("club_warrior") and Store.has_item("tower_club_warrior", p), "Earned tower counts")
	p.data["towers"] = []


# ---------------------------------------------------------------- bundles with partial ownership
func bundles(arc: StubArcade, p) -> void:
	arc.ids = []
	check(Store.bundle_full_value("age_02_v1") == 3350, "Bronze full value")
	var o: Dictionary = Store.bundle_offer("age_02_v1", p)
	check(o.state == "bundle" and o.price == 1750, "Bronze full price")
	arc.ids = ["hero_tarek"]
	o = Store.bundle_offer("age_02_v1", p)
	check(o.state == "bundle" and o.price == 1350 and o.missing.size() == 7, "Bronze with Tarek = 1350 (got %d)" % o.price)
	arc.ids = Store.BUNDLES.age_02_v1.items.slice(0, 7)
	o = Store.bundle_offer("age_02_v1", p)
	check(o.state == "single" and o.pid == "map_copper_canyon" and o.price == 350, "One left: sold alone at its price")
	arc.ids = ["age_02_v1"]
	o = Store.bundle_offer("age_02_v1", p)
	check(o.state == "complete" and o.price == 0, "Owned bundle complete")
	arc.ids = []
	for bid in Store.BUNDLES:
		var offer: Dictionary = Store.bundle_offer(bid, p)
		check(int(offer.price) <= int(Store.BUNDLES[bid].price) and int(offer.price) % 25 == 0, "Bundle price capped and rounded: " + bid)


# ---------------------------------------------------------------- looks: only the selection is saved
func looks(arc: StubArcade, p) -> void:
	arc.ids = ["skin_ugo_glacial"]
	Store.select("skin:ugo", "skin_ugo_glacial", p)
	check(Store.selected("skin:ugo", p) == "skin_ugo_glacial", "Selected owned skin")
	check(Store.slot_of("towers_bronze_sun") == "towers:Bronze Age" and Store.slot_of("portal_void") == "portal", "Look slots")
	arc.ids = []
	check(Store.selected("skin:ugo", p) == "", "Selection ignored when not owned")
	Store.select("skin:ugo", "", p)
	check(not p.data.looks.has("skin:ugo"), "Selection cleared")


# ---------------------------------------------------------------- power-up effects on a real Sim
func powers() -> void:
	var s := battle()
	var run := RunPowers.new(s.defs)
	check(not run.cloaked_map, "Mammoth Valley has no cloaked robots")
	check(run.why_not("rift_beacon", s) != "", "Rift Beacon hidden on maps without cloaks")
	var cloak_maps := 0
	for m in Store.maps():
		var mm := Defs.load_map(str(m.id))
		if Store.has_cloaked(Defs.load_all(mm)):
			cloak_maps += 1
	check(cloak_maps > 0, "Some maps bring cloaked robots")
	# Salvage: before wave 1, once.
	var g0 := s.gold
	check(run.apply("salvage", s) and s.gold == g0 + Store.SALVAGE_GOLD and run.assisted, "Salvage Drop gold")
	check(not run.apply("salvage", s), "Salvage once per battle")
	# Combat powers refuse an empty field.
	check(run.why_not("time_brake", s) != "" and run.why_not("recall", s) != "", "No combat power with no robots")
	s.state = "running"
	s.wave = 3
	s.wave_remaining = {3: 2}
	var w := s._spawn_enemy("walker", 3)
	var boss := s._spawn_enemy("walker", 3)
	boss.boss = true
	check(s.wave_active(), "Wave active")
	check(run.apply("time_brake", s), "Time Brake applies")
	check(is_equal_approx(w.slow_amt, Store.BRAKE_SLOW) and is_equal_approx(boss.slow_amt, Store.BRAKE_SLOW * 0.5), "Bosses slowed half as much")
	# Recall pulls non-bosses back, never bosses, once per wave.
	var plen: float = s.paths[w.pi].length
	w.dist = plen * 0.6
	boss.dist = plen * 0.6
	check(run.apply("recall", s), "Recall applies")
	check(is_equal_approx(w.dist, plen * 0.45) and is_equal_approx(boss.dist, plen * 0.6), "Recall moves robots, not bosses")
	check(run.why_not("recall", s) == "Once per wave", "Recall once per wave")
	# Rift Beacon reveals cloaked robots.
	var c := s._spawn_enemy("cloaker", 3)
	s.reveal_all(Store.BEACON_SECS)
	check(int(c.revealed_until) == s.beacon_until and s.beacon_until > s.tick, "Rift Beacon reveals")
	# Forge Spark: the stronger of Spark and Fury.
	s.haste(0.2, 6.0)
	check(is_equal_approx(s._haste(), 0.2), "Spark haste")
	s.fury_speed = 0.3
	s.fury_until = s.tick + 100
	check(is_equal_approx(s._haste(), 0.3), "Fury stronger wins")
	s.fury_until = 0
	var fake := {"type": "rock_slinger", "pos": Vector2.ZERO, "stats": {"damage": 10.0, "range": 3.0, "cooldown": 1.2}}
	check(is_equal_approx(float(s._effective_stats(fake).cooldown), 1.0), "Spark speeds attacks 20%")
	# Gate Shield soaks leaks, partly when the leak is bigger.
	check(s.add_gate_shield(10), "Gate Shield up")
	check(s._shield_leak(4) == 0 and s.gate_shield == 6, "Shield soaks a small leak")
	check(s._shield_leak(9) == 3 and s.gate_shield == 0, "Shield soaks part of a big leak")
	s.gate_shield = 10
	var lives := s.lives
	w.dist = s.path_length + 1.0
	w.pi = 0
	s.step()
	check(s.lives == lives and s.gate_shield < 10, "A real leak is absorbed")
	s.lives = 0
	check(not s.add_gate_shield(10), "No shield once the base has fallen")
	# Field Engineer: credit on the next upgrade only.
	var u := battle()
	u.gold = 5000
	var tid := -1
	for x in range(-40, 41):
		for y in range(-40, 41):
			if tid < 0 and u.placement_error("rock_slinger", Vector2(x, y)) == "":
				tid = u.place_tower("rock_slinger", Vector2(x, y))
	check(tid >= 0, "Placed a tower")
	if tid >= 0:
		var t: Dictionary = u.get_tower(tid)
		var base: int = int(u.upgrade_options(t)[0].cost)
		var r2 := RunPowers.new(u.defs)
		check(r2.apply("field_engineer", u), "Field Engineer applies")
		check(int(u.upgrade_options(t)[0].cost) == maxi(0, base - Store.ENGINEER_CREDIT), "Upgrade discounted")
		var g1 := u.gold
		check(u.upgrade_tower(tid, ""), "Upgrade bought")
		check(g1 - u.gold == maxi(0, base - Store.ENGINEER_CREDIT) and u.upgrade_credit == 0, "Credit used once")


# ---------------------------------------------------------------- snapshot, rewind and the one-continue limit
func rewind() -> void:
	var s := battle()
	var run := RunPowers.new(s.defs)
	check(not run.can_continue(), "No continue without a checkpoint")
	var g0 := s.gold
	check(run.note_wave_start(s, {"waves_cleared": 0}), "Checkpoint on a clear field")
	check(s.start_wave(), "Wave started")
	for i in 300:
		s.step()
	var first := [s.tick, s.gold, s.lives, s._alive_enemies().size(), s.wave]
	check(not run.note_wave_start(s), "No checkpoint while robots are out")
	s.lives = 0
	s.state = "lost"
	var extra: Dictionary = run.rewind(s)
	check(extra == {"waves_cleared": 0}, "Rewind returns saved counters")
	check(s.gold == g0 and s.wave == 0 and s.lives > 0 and not s.match_over() and s.enemies.is_empty(), "State restored")
	check(run.continue_used and run.assisted and not run.can_continue(), "One continue per run, run is assisted")
	check(run.rewind(s).is_empty(), "Second rewind refused")
	check(s.start_wave(), "Wave restarts")
	for i in 300:
		s.step()
	check([s.tick, s.gold, s.lives, s._alive_enemies().size(), s.wave] == first, "Replay after rewind is identical")
	var fresh := RunPowers.new(s.defs)
	check(not fresh.continue_used and not fresh.assisted, "A new run starts clean")


# ---------------------------------------------------------------- ads and post-battle bonuses
func ads_and_bonuses() -> void:
	var s := battle()
	var run := RunPowers.new(s.defs)
	check(run.ad_ok("gate_shield", s), "Ad between waves for a 150 item")
	check(not run.ad_ok("time_brake", s) and not run.ad_ok("recall", s) and not run.ad_ok("salvage", s), "No ad for items that aren't 150 with an ad")
	check(run.ad_ok("rewind", s) and run.ad_ok("workshop_rush", s), "Ad on defeat and results offers")
	s.state = "running"
	s.wave = 1
	s.wave_remaining = {1: 1}
	s._spawn_enemy("walker", 1)
	check(s.wave_active() and not run.ad_ok("gate_shield", s), "No ad during active combat")
	var offers := Store.bonus_offers({"scrap": 80, "shards": 0, "hero_xp": 300, "legacy_xp": 0}, 120)
	check(offers == [{"id": "workshop_rush", "amount": 50}, {"id": "hero_training", "amount": 120}], "Bonus caps and zero offers hidden")
	check(Store.bonus_offers({"scrap": 0, "shards": 0, "hero_xp": 50, "legacy_xp": 0}, 0).is_empty(), "No hero room, no offer")


# ---------------------------------------------------------------- off the Arcade
func off_arcade(arc: StubArcade, p) -> void:
	arc.on = false
	arc.ids = ["hero_tarek", "age_01_v1", "skin_ugo_glacial"]
	check(not Store.available() and not Store.ads_available(), "No store off the Arcade")
	check(not Store.owns_item("hero_tarek") and not p.hero_owned("tarek") and not p.hero_owned("mara"), "Nothing bought off the Arcade")
	check(p.hero_owned("ugo"), "Starter hero stays free")
	Store.arcade_override = null
	var live = root.get_node_or_null("Arcade")
	check(live == null or not Store.available(), "Desktop run has no store")
	Store.arcade_override = arc
