## Online balance probe: all-bot matches on a few maps (prints how far each got).
## godot --headless --path . --script res://tests/bot_balance.gd
extends SceneTree

func _init() -> void:
	for kind in ["coop", "duel", "duos"]:
		for mid in ["mammoth_valley", "glacier_pass", "river_delta", "highland_ford", "suburbia"]:
			var n: int = Match.MODES[kind].size
			var players := []
			var heroes := []
			for s in n:
				players.append({"slot": s, "name": "B%d" % s, "bot": true})
				heroes.append(["ugo", "mara", "kira", "tarek"][s % 4])
			var m := Match.new()
			m.setup(kind, mid, 7, players, heroes, 0, {})
			m.loaded = true
			while not m.over and m.turn < 25 * 60 * 5:
				m.run_turn()
			var b: Sim = m.boards[0]
			var s2 := "%s %-15s %s turn %5d (%.1f min) wave %2d lives %3d towers %2d" % [kind, mid, m.result, m.turn, m.turn / 300.0, b.wave, b.lives, b.towers.size()]
			if m.boards.size() > 1:
				s2 += " | rival wave %d lives %d towers %d" % [m.boards[1].wave, m.boards[1].lives, m.boards[1].towers.size()]
			print(s2)
	quit()
