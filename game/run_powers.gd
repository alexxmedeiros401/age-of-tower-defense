## One battle's paid extras: which power-ups can be used right now, what they do to the sim, the rewind checkpoint,
## the one-continue limit and the "assisted" flag (an assisted run never posts a leaderboard score).
## Nothing here is saved: a consumable is applied to this run the moment it's paid for, and a new run (a scene load)
## starts clean.
extends RefCounted

const Store := preload("res://game/store.gd")

var assisted := false            # a paid power-up or a continue was used: no leaderboard score for this run
var continue_used := false       # one continue per run, Fizz or ad (kept outside the snapshot)
var checkpoint := {}             # sim.snapshot() taken right before a wave starts on a clear field
var checkpoint_extra := {}       # the game's own counters at that moment (waves cleared ...)
var checkpoint_wave := 0         # the wave that was about to start
var salvage_used := false
var recall_wave := -1            # the wave Emergency Recall was last used in (once per wave)
var bonus_taken := ""            # the one post-battle bonus taken on this result
var cloaked_map := false         # this map's waves bring cloaked robots (Rift Beacon offered)
var used := {}                   # power id -> times used (analytics, tests)


func _init(defs: Dictionary = {}) -> void:
	if not defs.is_empty():
		cloaked_map = Store.has_cloaked(defs)


## Remember the state right before a wave starts, but only when no robots remain (waves can overlap: the last safe
## point stays the checkpoint).
func note_wave_start(sim, extra: Dictionary = {}) -> bool:
	if not sim.field_clear():
		return false
	checkpoint = sim.snapshot()
	checkpoint_extra = extra.duplicate(true)
	checkpoint_wave = int(sim.wave) + 1
	return true


func can_continue() -> bool:
	return not continue_used and not checkpoint.is_empty()


## Back to the checkpoint. Returns the game's counters saved with it ({} when there's nothing to go back to).
func rewind(sim) -> Dictionary:
	if not can_continue():
		return {}
	continue_used = true
	assisted = true
	used["rewind"] = int(used.get("rewind", 0)) + 1
	sim.restore(checkpoint)
	return checkpoint_extra.duplicate(true)


## "" when the power-up can be used now, else why not (shown on its card).
func why_not(id: String, sim) -> String:
	if not Store.POWERS.has(id):
		return "Unknown"
	var p: Dictionary = Store.POWERS[id]
	if sim.match_over():
		return "The battle is over"
	if bool(p.get("cloak_only", false)) and not cloaked_map:
		return "No cloaked robots on this map"
	var fighting: bool = sim.wave_active()
	match str(p.when):
		"pre":
			if salvage_used:
				return "Already used this battle"
			if int(sim.wave) > 0:
				return "Only before wave 1"
		"combat":
			if not fighting:
				return "Use it while robots are on the field"
		"break":
			if fighting:
				return "Use it between waves"
		"any":
			if int(sim.lives) <= 0:
				return "The base has fallen"
		_:
			return "Not in battle"
	match id:
		"time_brake":
			if sim._alive_enemies().is_empty():
				return "No robots on the field yet"
		"recall":
			if recall_wave == int(sim.wave):
				return "Once per wave"
			if sim._alive_enemies().filter(func(e): return not e.boss).is_empty():
				return "No robots to pull back"
		"forge_spark":
			if int(sim.tick) < int(sim.spark_until):
				return "Already active"
			if sim.towers.is_empty():
				return "Build a tower first"
		"rift_beacon":
			if int(sim.tick) < int(sim.beacon_until):
				return "Already active"
		"gate_shield":
			if int(sim.gate_shield) > 0:
				return "A shield is already up"
		"field_engineer":
			if int(sim.upgrade_credit) > 0:
				return "Your discount is waiting"
			if sim.towers.is_empty():
				return "Build a tower first"
	return ""


## Applies a paid power-up to the sim. Call only after the purchase (or ad) came back ok.
func apply(id: String, sim) -> bool:
	if why_not(id, sim) != "":
		return false
	match id:
		"salvage":
			sim.add_gold(Store.SALVAGE_GOLD)
			salvage_used = true
		"time_brake":
			sim.slow_all(Store.BRAKE_SLOW, Store.BRAKE_SECS)
		"rift_beacon":
			sim.reveal_all(Store.BEACON_SECS)
		"forge_spark":
			sim.haste(Store.SPARK_SPEED, Store.SPARK_SECS)
		"field_engineer":
			sim.add_upgrade_credit(Store.ENGINEER_CREDIT)
		"gate_shield":
			if not sim.add_gate_shield(Store.SHIELD_LIVES):
				return false
		"recall":
			sim.recall(Store.RECALL_COUNT, Store.RECALL_FRAC)
			recall_wave = int(sim.wave)
		_:
			return false
	assisted = true
	used[id] = int(used.get(id, 0)) + 1
	return true


## Whether a Watch ad button may sit next to this power-up right now: it must be a 150 Fizz item with an ad, and never
## while robots are on the field (no ads in active combat).
func ad_ok(id: String, sim) -> bool:
	var p: Dictionary = Store.POWERS.get(id, {})
	if not bool(p.get("ad", false)) or int(p.get("price", 0)) != 150:
		return false
	if str(p.when) in ["defeat", "results"]:
		return true
	return not sim.wave_active() and not sim.match_over()
