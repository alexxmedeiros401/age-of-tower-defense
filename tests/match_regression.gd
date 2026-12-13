## Online lockstep: several "phones" each run their own Match and only exchange messages through a fake relay with
## random delays. Every phone must end on the same state, matches must finish, and a player leaving mid-match must
## turn into a bot on the same turn everywhere.
## godot --headless --path . --script res://tests/match_regression.gd
extends SceneTree

var failures := 0
var checks := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)


func _init() -> void:
	_run("coop", "mammoth_valley", [false, false, true, true], -1)
	_run("coop", "glacier_pass", [false, false, false, true], 1)     # seat 1 leaves mid-match
	_run("duel", "mammoth_valley", [false, false], -1)
	_run("duel", "river_delta", [false, true], -1)                     # against a bot
	_run("duos", "mammoth_valley", [false, true, false, true], -1)
	print("Match checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _run(kind: String, map_id: String, bots: Array, leaver: int) -> void:
	var players: Array = []
	var heroes: Array = []
	var pool := ["ugo", "mara", "tarek", "glitch"]
	for s in bots.size():
		players.append({"slot": s, "name": "P%d" % s, "bot": bots[s]})
		heroes.append(pool[s % pool.size()])
	var phones := {}
	for s in bots.size():
		if not bots[s]:
			var m := Match.new()
			m.setup(kind, map_id, 4242, players, heroes, s, {})
			m.loaded = true
			phones[s] = m
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var wire: Array = []       # [deliver_at, to, from, data | "left"]
	var step := 0
	var gone := {}
	var leave_at := 900 if leaver >= 0 else -1
	var limit := 12000
	while step < limit:
		step += 1
		if step == leave_at:
			gone[leaver] = true
			# the room tells everyone after the leaver's last messages
			for to in phones:
				if to != leaver:
					wire.append([step + 6, to, leaver, "left"])
		for s in phones:
			if gone.has(s):
				continue
			var m: Match = phones[s]
			while true:
				var msg = m.next_message()
				if msg == null:
					break
				var copy = JSON.parse_string(JSON.stringify(msg))       # what really crosses the wire
				for to in phones:
					if to != s:
						wire.append([step + rng.randi_range(0, 4), to, s, copy])
		wire.sort_custom(func(a, b): return a[0] < b[0])
		while not wire.is_empty() and int(wire[0][0]) <= step:
			var w: Array = wire.pop_front()
			if gone.has(int(w[1])):
				continue
			var mm: Match = phones[int(w[1])]
			if str(w[3]) == "left":
				mm.seat_left(int(w[2]))
			else:
				mm.receive(int(w[2]), w[3])
		var all_over := true
		for s in phones:
			if gone.has(s):
				continue
			var m2: Match = phones[s]
			var runs := 0
			while m2.can_run() and runs < 3:
				_play(m2, s, rng)
				m2.run_turn()
				runs += 1
			if not m2.over:
				all_over = false
		if all_over:
			break
	var ref_hash := -1
	var ref_turn := -1
	var ref_result := ""
	for s in phones:
		if gone.has(s):
			continue
		var m3: Match = phones[s]
		_check(m3.over, "%s %s: match finished for seat %d (turn %d)" % [kind, map_id, s, m3.turn])
		_check(not m3.desync, "%s %s: no desync reported on seat %d" % [kind, map_id, s])
		if ref_hash < 0:
			ref_hash = m3.state_hash()
			ref_turn = m3.turn
			ref_result = str(m3.winner_team)
		else:
			_check(m3.state_hash() == ref_hash and m3.turn == ref_turn, "%s %s: seat %d matches the others" % [kind, map_id, s])
			_check(str(m3.winner_team) == ref_result, "%s %s: same winner on seat %d" % [kind, map_id, s])
	var any: Match = phones.values()[0]
	var b0: Sim = any.boards[0]
	print("%s %s: turn %d, wave %d, lives %d, towers %d, winner %s" % [kind, map_id, any.turn, b0.wave, b0.lives, b0.towers.size(), ref_result])
	if leaver >= 0:
		var stayed: Match = phones[0]
		_check(stayed.departed.has(leaver), "%s: the leaver was marked as departed" % kind)


## A simple human: places its hero, builds and upgrades, starts the first wave, sends in duels.
func _play(m: Match, s: int, rng: RandomNumberGenerator) -> void:
	if m.turn % 7 != s % 7:
		return
	var b: Sim = m.my_board()
	var ls: int = m.seat_local[s]
	var spots := b._bot_candidates()
	if b.seat_hero(ls) == null and not spots.is_empty():
		var p: Vector2 = spots[(s * 13) % spots.size()]
		m.queue(["h", int(p.x * 100), int(p.y * 100)])
		return
	if b.wave == 0 and m.kind == "coop":
		m.queue(["w"])
	var types := b.tower_types()
	var r := rng.randi() % 10
	if r < 4 and not spots.is_empty():
		var p2: Vector2 = spots[rng.randi() % spots.size()]
		m.queue(["p", types[rng.randi() % types.size()], int(p2.x * 100), int(p2.y * 100)])
	elif r < 7:
		for t in b.towers:
			if int(t.get("seat", 0)) == ls:
				m.queue(["u", int(t.id), "A" if int(t.id) % 2 == 0 else "B"])
				m.queue(["u", int(t.id), ""])
				break
	elif r < 8:
		m.queue(["a"])
	elif m.kind != "coop":
		m.queue(["v", Match.SENDS[rng.randi() % 3].id])
