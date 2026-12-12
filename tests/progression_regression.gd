## In-memory fixture. No test balance or result is written to the player's profile.
extends SceneTree

var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var live := root.get_node("Progress")
	var p = load("res://game/progress.gd").new()
	p._save_blocked = true
	p.legacy = live.legacy
	p._perk_defs = live._perk_defs
	p.workshop = live.workshop
	p._towers = live._towers
	p.data.timeline = 100
	p.data.perks = {"sell": 9, "cost": 51, "ability_cd": 17, "hero_level": 11, "damage": 2}
	var free: int = p.points_free()
	p._limit_perks()
	check(p.points_free() == free + 7 and p.perk_rank("damage") == 2, "Excess ranks refunded")
	for key in ["sell", "cost", "ability_cd", "hero_level"]:
		check(not p.buy_perk(key), key + " cap")
	p.data.scrap = {"Stone Age": 40, "Bronze Age": 100}
	p.data.towers = ["tar_shaman"]
	p.data.shards = 310
	p.data.hero_xp = {"ugo": 450}
	var order := ["mammoth_valley", "glacier_pass"]
	var win: Array = p.record_win(order[0], 0, order)
	check(win == [3, order[1], true], "First clear")
	check(p.record_win(order[0], 20, order) == [2, "", false], "No repeated unlock")
	check(p.stars(order[0]) == 3, "Best stars retained")
	p.start_new_timeline(order)
	check(p.data.unlocked == [order[0]] and p.data.stars.is_empty(), "New timeline maps")
	check(p.data.towers.is_empty() and p.data.scrap.is_empty(), "New timeline tech and Scrap")
	check(p.data.shards == 310 and p.data.hero_xp.ugo == 450 and p.perk_rank("sell") == 7, "Permanent rewards")
	p.free()
	var g = load("res://game/game.gd").new()
	g.defs = Defs.load_all()
	for mid in ["marble_coast", "acropolis"]:
		var roster: Array = g._map_robots(mid)
		check(["hover_drone", 6, "Hydra Head"] in roster, mid + " split wave")
	g.free()
	print("Progression checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
