## godot --headless --path . --script res://tests/campaign_regression.gd
## Force kills after each spawning step to check scheduling, splits, payouts and terminal states.
extends SceneTree


func _init():
	var wins := 0
	var cleared := 0
	for meta in Defs.map_list():
		var s := Sim.new()
		var map := Defs.load_map(meta.id)
		s.setup(Defs.load_all(map), map)
		s.set_hero("ugo")
		var victories := 0
		var waves := 0
		var starting := s.gold
		for i in 40000:
			if s.can_start_wave():
				s.start_wave()
			s.step()
			for e in s.enemies.duplicate():
				if e.alive:
					s._kill(e, {})
			for event in s.events:
				if event.e == "victory":
					victories += 1
				elif event.e == "wave_clear":
					waves += 1
			s.events.clear()
			if s.match_over():
				break
		if s.state != "won" or not s.wave_remaining.is_empty() or s.wave_active() or s.gold - starting != s.stats.gold_earned or victories != 1 or waves != s.total_waves:
			push_error("Unresolved match %s %s %s" % [meta.id, s.state, s.wave_remaining])
			quit(1)
			return
		wins += 1
		cleared += waves
	print("CAMPAIGN PASS maps=", wins, " waves=", cleared)
	quit()
