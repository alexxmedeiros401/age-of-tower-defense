## godot --headless --path . --script res://tests/combat_regression.gd
extends SceneTree

var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func battle() -> Sim:
	var map := Defs.load_map("mammoth_valley")
	var s := Sim.new()
	s.setup(Defs.load_all(map), map)
	s.set_hero("ugo")
	s.state = "running"
	s.wave = s.total_waves
	s.wave_remaining = {19: 1, 20: 1}
	return s


func finish(final_first: bool, lethal: bool) -> void:
	var s := battle()
	var before := s.gold
	var a := s._spawn_enemy("walker", 20 if final_first else 19)
	var b := s._spawn_enemy("walker", 19 if final_first else 20)
	s._kill(a, {})
	check(s.state == "running" and s.wave_active(), "Wait for both waves")
	if lethal:
		b.dist = s.path_length
		s.lives = 1
		s.step()
	else:
		s._kill(b, {})
	check(s.state == ("lost" if lethal else "won"), "Correct outcome")
	check(s.events.filter(func(ev): return ev.e == "victory").size() == (0 if lethal else 1), "Single victory")
	check(s.gold - before == s.stats.gold_earned, "Include wave bonuses")
	check(s.events.filter(func(ev): return ev.e == "wave_clear").size() == (1 if lethal else 2), "No payout for lethal leak")
	var end_tick := s.tick
	s.step()
	check(s.tick == end_tick and not s.start_wave(), "Frozen result")
	if not lethal:
		s.endless = true
		s.state = "ready"
		check(s.start_wave() and s.wave == 21, "Endless resumes")


func upgrades() -> void:
	var s := battle()
	for type in ["javelin_thrower", "crossbowman", "musketeer", "arc_cannon"]:
		for lv in [3, 4, 5]:
			var stats := s._compute_stats({"type": type, "level": lv, "branch": "B"})
			check(int(stats.shots) == [3, 4, 7][lv - 3], type + " volley")
	for lv in [4, 5]:
		var stats := s._compute_stats({"type": "missile_launcher", "level": lv, "branch": "B"})
		for flying in [true, false]:
			var e := s._spawn_enemy("walker", 19)
			e.flying = flying
			e.armor = 0
			e.hp = 1000
			s._damage(e, 10, "energy", stats)
			check(e.hp == 1000 - (10 * (lv - 2) if flying else 10), "Anti-air damage")
	var cryo := s._compute_stats({"type": "cryo_field", "level": 5, "branch": "A"})
	check(is_equal_approx(cryo.slow, 0.85) and is_equal_approx(cryo.slow_time, 3.2), "Cryo duration")
	s.apply_perks({"cost": 1.5, "sell": 1.5, "ability_cd": 1.5, "range": 0.2, "hero_level": 3})
	check(s.tower_cost("rock_slinger") == 1 and s.sell_value({"spent": 1}) == 0, "No free gold")
	check(s.ability_cooldown() > 0, "Positive cooldown")
	s.hero_plevel = 7
	check(s.placement_range("", Vector2.ZERO, true) == s._hero_stats(4).range, "Permanent and match hero range")
	check(is_equal_approx(s.placement_range("rock_slinger", Vector2.ZERO, false), s.defs.towers.rock_slinger.base.range * 1.2), "Perk range")


func effects() -> void:
	var s := battle()
	s.hero = {"id": 42, "level": 3, "pos": Vector2.ZERO, "ability_cd": 0.0, "xp": 0.0}
	check(not s.use_ability() and s.hero.ability_cd == 0.0, "No empty cast")
	var e := s._spawn_enemy("walker", 19)
	e.hidden = true
	check(not s.use_ability(), "No hidden target")
	e.hidden = false
	check(s.ability_ready(), "Eligible target")
	s._apply_slow(e, 0.85, 1)
	var expiry: int = e.slow_until
	s._apply_slow(e, 0.5, 10)
	check(e.slow_until == expiry, "No weaker refresh")
	s.tick = expiry
	s._apply_slow(e, 0.7, 3)
	check(e.slow_amt == 0.7, "Expired slow")
	e.boss = true
	s.tick = e.slow_until
	s._apply_slow(e, 1.2, 3)
	check(e.slow_amt == 0.425, "Boss slow cap")
	s.towers.append({"id": 3, "dealt": 0.0, "kills": 0})
	e.hp = 10
	e.shield = 3
	s._raw_damage(e, 8, {"tower_id": 3})
	check(s.towers[0].dealt == 5 and e.last_hit == s.tick, "Burn ignores shield HP for scoring")
	s._raw_damage(e, 20, {"tower_id": 3})
	check(s.towers[0].dealt == 10 and s.towers[0].kills == 1, "No burn overkill credit")


func _init() -> void:
	for order in [true, false]:
		finish(order, false)
		finish(order, true)
	upgrades()
	effects()
	print("Combat checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
