## Deterministic tower-defense simulation. No rendering, no Node dependencies.
## Fixed 30 Hz tick, seeded RNG, ordered arrays: the same inputs always produce
## the same game, which is what co-op and replays will be built on later.
class_name Sim
extends RefCounted

const TICK := 1.0 / 30.0
const SELL_RATE := 0.7
const LINEAGE_ORDER := ["Ranged", "Brute", "Siege", "Control"]
const TARGET_MODES := ["first", "strong", "close", "last"]
const HERO_RADIUS := 0.6

var defs: Dictionary
var map: Dictionary
var path := PackedVector2Array()       # first path (kept for visuals that only need one)
var cum_len := PackedFloat32Array()
var path_length := 0.0
var paths: Array = []                    # [{pts, cum, length, legs, zones, rifts}] one per portal
## Path mechanics (map JSON: a path is either a point list or {"pts": [...], "rift": [k...], "zones": [...]}):
##   rift k  : the robot jumps from pts[k-1] straight to pts[k] (a time rift; that hop has no length and no road)
##   zone    : {"k": "fast"|"slow"|"tunnel", "a": i, "b": j, "m": mult} covers pts[i]..pts[j]
##             fast/slow multiply a ground robot's speed; inside a tunnel ground robots can't be targeted.
##             Flying robots ignore zones (they fly over lanes, mud and tunnels).
const ZONE_MULT := {"fast": 2.0, "slow": 0.55}
var blockers: Array = []                 # [Vector3(x, z, r)] no-build circles (lakes, lava, dunes...)
var rivers: Array = []                   # [{pts: PackedVector2Array, half: float}] no-build water
var hp_mult := 1.0
var armor_mult := 1.0                    # later eras scale robot armor with tower damage
var max_per_type := 0                    # 0 = unlimited; the game sets this from data/workshop.json
var tech_mult := 1.0                     # Workshop: every tower unlocked in this era makes all towers hit harder
var path_half_width := 0.85

var tick := 0
var gold := 0
var lives := 0
var wave := 0
var total_waves := 0
var state := "ready"            # ready | running | won | lost
var endless := false
var rng := RandomNumberGenerator.new()

var enemies: Array = []
var towers: Array = []
var projectiles: Array = []
var spawn_queue: Array = []     # sorted by tick
var wave_remaining := {}        # wave -> enemies pending or alive
var events: Array = []
var stats := {"kills": 0, "leaked": 0, "gold_earned": 0, "built": 0, "best": {}}
var hero_plevel := 1         # the hero's persistent level (1..10), set by the game before placing it
var hero_kill_xp := 0.0      # persistent hero XP earned this match (only from the hero's own kills)
const HERO_LV_DAMAGE := 0.06     # per persistent level above 1
const HERO_LV_RANGE := 0.02
const HERO_LV_ABILITY_CD := 0.03
var _next_id := 1

# hero
var hero = null                 # Dictionary once placed
var hero_id := ""
var hero_def: Dictionary = {}
var hero_levels: Array = []
var fury_until := 0
var fury_speed := 0.0
var pending_quakes: Array = []    # [{t, st, dmg}]: a quake that lands a moment after the cast (Cassia's charge: "delay")

# persistent Legacy perks (all neutral unless apply_perks() is called)
var perks := {}
var start_lives := 0
var _bounty_frac := 0.0

# ---------------------------------------------------------------- seats (online co-op and team boards)
## A board can be shared by several seats. Each seat has its own wallet, hero and cooldowns; the board, waves and
## lives are shared. The fields listed in SEAT_KEYS always hold the *current* seat's values (`seat(s)` swaps them),
## so every single-player function keeps working unchanged for whichever seat is current. Simulation logic never
## reads `view_seat`: that is only which seat the screen shows between commands, so every phone stays identical.
const SEAT_KEYS := ["gold", "hero", "hero_id", "hero_def", "hero_levels", "hero_plevel", "hero_kill_xp", "pending_quakes"]
var seat_count := 1
var view_seat := 0
var seat_state: Array = []        # per seat: the SEAT_KEYS values while that seat isn't current
var seat_bot: Array = []          # per seat: true = played by the built-in bot (deterministic, same on every phone)
var seat_income: Array = []       # per seat: extra gold per income payout (Portal Duel sends raise it)
var _cur := 0
var _rot := 0                     # whose turn it is to get the remainder when a bounty doesn't split evenly
var _hcache: Array = []           # every hero on the board (rebuilt when one is placed)
# rules for online modes (all off in the campaign)
var coop_auto_gap := 0            # ticks between a cleared wave and the next one starting by itself (0 = off)
var first_wave_at := 0            # co-op: wave 1 starts by itself at this tick if nobody started it (0 = off)
var _auto_at := -1
var duel_wave_gap := 0            # Portal Duel: a new wave every this many ticks, whether or not the last is clear
var _next_duel_wave := 0
var income_every := 0             # Portal Duel: everyone on the board earns income_base + seat_income every N ticks
var income_base := 0
var convoy_queue: Array = []      # robots sent by the other side: [{t, type, pi}]
var convoy_alive := 0
var bot_every := 45
var bounty_mult := 1.0            # co-op: the team earns more in all (it's then split between seats)
var _bot_spots: Array = []


func setup(p_defs: Dictionary, p_map: Dictionary, seed_value: int = 1337) -> void:
	defs = p_defs
	map = p_map
	rng.seed = seed_value
	gold = int(map.start_gold)
	lives = int(map.start_lives)
	start_lives = lives
	path_half_width = float(map.path_width) * 0.5
	total_waves = defs.waves.size()
	hp_mult = float(map.get("hp_mult", 1.0))
	armor_mult = float(map.get("armor_mult", 1.0))
	var raw_paths: Array = map.paths if map.has("paths") else [map.path]
	paths.clear()
	for rp in raw_paths:
		var spec: Dictionary = rp if rp is Dictionary else {"pts": rp}
		var pts := _pts(spec.pts)
		var rift_idx: Array = []
		for k in spec.get("rift", []):
			rift_idx.append(int(k))
		var cum := PackedFloat32Array([0.0])
		var total := 0.0
		var rifts: Array = []
		for i in range(1, pts.size()):
			if i in rift_idx:
				rifts.append({"d": total, "from": pts[i - 1], "to": pts[i]})
			else:
				total += pts[i].distance_to(pts[i - 1])
			cum.append(total)
		var zones: Array = []
		for z in spec.get("zones", []):
			var kind := str(z.k)
			zones.append({"k": kind, "d0": cum[int(z.a)], "d1": cum[int(z.b)], "a": int(z.a), "b": int(z.b),
				"m": float(z.get("m", ZONE_MULT.get(kind, 1.0)))})
		var P := {"pts": pts, "cum": cum, "length": total, "legs": [], "zones": zones, "rifts": rifts, "rift_idx": rift_idx}
		P.legs = _solid_legs(P)
		paths.append(P)
	path = paths[0].pts
	cum_len = paths[0].cum
	path_length = paths[0].length
	blockers.clear()
	for bl in map.get("blockers", []):
		blockers.append(Vector3(bl[0], bl[1], bl[2]))
	rivers.clear()
	for rv in map.get("rivers", []):
		rivers.append({"pts": _pts(rv.pts), "half": float(rv.width) * 0.5})


## Turn this board into a shared one: n seats, each with a hero and its own starting wallet.
func setup_seats(n: int, hero_ids: Array, start_gold: int, bots: Array = []) -> void:
	seat_count = maxi(1, n)
	seat_state.clear()
	seat_bot.clear()
	seat_income.clear()
	for s in seat_count:
		seat_state.append({"gold": start_gold, "hero": null, "hero_id": "", "hero_def": {}, "hero_levels": [], "hero_plevel": 1,
			"hero_kill_xp": 0.0, "pending_quakes": []})
		seat_bot.append(bool(bots[s]) if s < bots.size() else false)
		seat_income.append(0)
	_cur = 0
	_load_ctx(0)
	for s in seat_count:
		seat(s)
		var hid: String = str(hero_ids[s]) if s < hero_ids.size() else "ugo"
		if not set_hero(hid):
			set_hero("ugo")
		hero_plevel = 1
	seat(clampi(view_seat, 0, seat_count - 1))


func _save_ctx() -> void:
	if seat_state.is_empty():
		return
	var st: Dictionary = seat_state[_cur]
	for k in SEAT_KEYS:
		st[k] = get(k)


func _load_ctx(s: int) -> void:
	_cur = s
	var st: Dictionary = seat_state[s]
	for k in SEAT_KEYS:
		set(k, st[k])


## Make seat s current (its wallet, hero and cooldowns fill the usual fields). No-op on a single-seat board.
func seat(s: int) -> void:
	if seat_state.is_empty() or s == _cur or s < 0 or s >= seat_count:
		return
	_save_ctx()
	_load_ctx(s)


func current_seat() -> int:
	return _cur


func seat_gold(s: int) -> int:
	if seat_state.is_empty() or s == _cur:
		return gold
	return int(seat_state[s].gold)


func seat_hero(s: int):
	if seat_state.is_empty() or s == _cur:
		return hero
	return seat_state[s].hero


## Every hero on the field (each carries its seat).
func heroes_on_field() -> Array:
	if seat_count <= 1:
		return [] if hero == null else [hero]
	return _hcache


func _rebuild_heroes() -> void:
	_save_ctx()
	_hcache.clear()
	for st in seat_state:
		if st.hero != null:
			_hcache.append(st.hero)


## Gold for the whole board (bounties, wave bonuses): split evenly between seats, remainders rotating.
func _earn_split(n: int) -> void:
	if seat_count <= 1:
		gold += n
		return
	_save_ctx()
	var share := n / seat_count
	var rem := n % seat_count
	for s in seat_count:
		seat_state[s].gold = int(seat_state[s].gold) + share
	for i in rem:
		var s2 := (_rot + i) % seat_count
		seat_state[s2].gold = int(seat_state[s2].gold) + 1
	_rot = (_rot + rem) % seat_count
	gold = int(seat_state[_cur].gold)


## One player's order, checked against ownership and funds. The only way online commands reach the board.
## c: ["p", type, x100, z100] place | ["h", x100, z100] hero | ["u", id, key] upgrade | ["s", id] sell
##    ["t", id] cycle targeting | ["w"] start wave | ["a"] hero ability | ["g", to_seat, amount] gift gold
func apply_cmd(s: int, c: Array) -> bool:
	if c.is_empty() or s < 0 or s >= seat_count or match_over():
		return false
	var back := _cur
	seat(s)
	var ok := false
	match str(c[0]):
		"p":
			if c.size() >= 4 and defs.towers.has(str(c[1])) and str(c[1]) in tower_types():
				ok = place_tower(str(c[1]), Vector2(float(c[2]) / 100.0, float(c[3]) / 100.0)) >= 0
		"h":
			if c.size() >= 3:
				ok = place_hero(Vector2(float(c[1]) / 100.0, float(c[2]) / 100.0))
		"u":
			var t = get_tower(int(c[1])) if c.size() >= 3 else null
			if t != null and int(t.get("seat", 0)) == s:
				ok = upgrade_tower(int(c[1]), str(c[2]))
		"s":
			var t2 = get_tower(int(c[1])) if c.size() >= 2 else null
			if t2 != null and int(t2.get("seat", 0)) == s:
				ok = sell_tower(int(c[1]))
		"t":
			var u = get_unit(int(c[1])) if c.size() >= 2 else null
			if u != null and int(u.get("seat", 0)) == s:
				ok = cycle_target(int(c[1])) != ""
		"w":
			ok = start_wave()
		"a":
			ok = use_ability()
		"g":
			if c.size() >= 3 and seat_count > 1:
				var to := int(c[1])
				var amt := mini(int(c[2]), gold)
				if to != s and to >= 0 and to < seat_count and amt > 0:
					gold -= amt
					_save_ctx()
					seat_state[to].gold = int(seat_state[to].gold) + amt
					events.append({"e": "gift", "from": s, "to": to, "amount": amt})
					ok = true
	seat(back)
	return ok


## Robots sent by the other side in Portal Duel: they arrive in a line, pay half bounty and never finish a wave.
func send_convoy(type: String, count: int, spacing: float, delay_ticks: int) -> void:
	if not defs.enemies.has(type):
		return
	for i in count:
		convoy_queue.append({"t": tick + delay_ticks + int(round(spacing * i / TICK)), "type": type, "pi": i % paths.size()})
	convoy_queue.sort_custom(func(a, b): return a.t < b.t)
	events.append({"e": "convoy_warn", "type": type, "count": count})


# ---------------------------------------------------------------- built-in bot (co-op seats nobody took, duel bots)
func _bot_candidates() -> Array:
	if not _bot_spots.is_empty():
		return _bot_spots
	var b: Array = map.bounds
	var samples: Array = []
	for pi in paths.size():
		var L := float(paths[pi].length)
		var d := 0.0
		while d < L:
			samples.append(pos_at(d, pi))
			d += 0.8
	var out: Array = []
	var x := float(b[0]) + 0.8
	while x < float(b[2]) - 0.8:
		var z := float(b[1]) + 0.8
		while z < float(b[3]) - 0.8:
			var p := Vector2(x, z)
			var dp := dist_to_path(p)
			if dp > path_half_width + 0.8 and dp < path_half_width + 2.8:
				var cover := 0
				for q in samples:
					if q.distance_to(p) <= 3.2:
						cover += 1
				out.append([cover, p])
			z += 0.75
		x += 0.75
	out.sort_custom(func(a, b2): return a[0] > b2[0] or (a[0] == b2[0] and (a[1].x < b2[1].x or (a[1].x == b2[1].x and a[1].y < b2[1].y))))
	for o in out:
		_bot_spots.append(o[1])
	return _bot_spots


func _bot_think(s: int) -> void:
	seat(s)
	var spots := _bot_candidates()
	if hero == null:
		for p in spots:
			if hero_placement_error(p) == "":
				place_hero(p)
				break
	if ability_ready() and wave_active():
		use_ability()
	var types := tower_types()
	if types.is_empty():
		return
	var mine: Array = towers.filter(func(t): return int(t.get("seat", 0)) == s)
	var want := 2 + wave / 3
	if mine.size() < want:
		var type: String = types[mine.size() % types.size()]
		if gold >= tower_cost(type):
			var tries := 0
			for i in spots.size():
				var p: Vector2 = spots[(i * (s + 1) * 7 + s * 3) % spots.size()]
				if placement_error(type, p) == "":
					place_tower(type, p)
					return
				tries += 1
				if tries > 60:
					break
		return          # saving up for the next tower
	# otherwise upgrade the lowest of our towers we can afford
	mine.sort_custom(func(a, b): return int(a.level) < int(b.level) or (int(a.level) == int(b.level) and int(a.id) < int(b.id)))
	for t in mine:
		var opts := upgrade_options(t)
		if opts.is_empty():
			continue
		var o: Dictionary = opts[int(t.id) % opts.size()]
		if gold >= int(o.cost):
			upgrade_tower(int(t.id), str(o.key))
		return


## Legacy perks from the player's save. Keys match data/legacy.json perk ids; values are totals.
func apply_perks(p: Dictionary) -> void:
	perks = p.duplicate()
	gold += int(perk("start_gold"))
	lives += int(perk("lives"))
	start_lives = lives


func perk(id: String) -> float:
	return float(perks.get(id, 0.0))


func tower_cost(type: String) -> int:
	return _discount(int(defs.towers[type].cost))


func _discount(c: int) -> int:
	return maxi(1, int(round(c * (1.0 - perk("cost")))))


func ability_cooldown() -> float:
	var base := float(hero_def.ability.cooldown) * (1.0 - perk("ability_cd"))
	return maxf(TICK, base * (1.0 - HERO_LV_ABILITY_CD * float(hero_plevel - 1)))


func aura_radius() -> float:
	return float(hero_def.get("aura", {}).get("radius", 0.0)) * (1.0 + perk("aura"))


func _pts(raw: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in raw:
		pts.append(Vector2(p[0], p[1]))
	return pts


const TUNNEL_MOUTH := 0.9     # the road runs this far into a tunnel; past that the ground on top is open (buildable)


## The solid road of a path (what blocks building and what the ground painter draws, tools/gen_ground.py):
## everything except rift hops and tunnel interiors.
func _solid_legs(P: Dictionary) -> Array:
	var gaps: Array = []
	for z in P.zones:
		if z.k == "tunnel" and float(z.d1) - float(z.d0) > 2.0 * TUNNEL_MOUTH:
			gaps.append([float(z.d0) + TUNNEL_MOUTH, float(z.d1) - TUNNEL_MOUTH])
	gaps.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	var d := 0.0
	for g in gaps:
		out.append_array(_sub_legs(P, d, g[0]))
		d = g[1]
	out.append_array(_sub_legs(P, d, float(P.length) + 1.0))
	return out


## The stretch of a path between distances d0 and d1, as polylines (rifts split it).
func _sub_legs(P: Dictionary, d0: float, d1: float) -> Array:
	var pts: PackedVector2Array = P.pts
	var cum: PackedFloat32Array = P.cum
	var out: Array = []
	var cur := PackedVector2Array()
	for i in range(1, pts.size()):
		if i in P.rift_idx:
			if cur.size() > 1:
				out.append(cur)
			cur = PackedVector2Array()
			continue
		var c0 := cum[i - 1]
		var c1 := cum[i]
		var lo := maxf(c0, d0)
		var hi := minf(c1, d1)
		if hi <= lo or c1 - c0 < 1e-6:
			continue
		var pa := pts[i - 1].lerp(pts[i], (lo - c0) / (c1 - c0))
		var pb := pts[i - 1].lerp(pts[i], (hi - c0) / (c1 - c0))
		if cur.is_empty() or cur[cur.size() - 1].distance_to(pa) > 1e-4:
			if cur.size() > 1:
				out.append(cur)
			cur = PackedVector2Array([pa])
		cur.append(pb)
	if cur.size() > 1:
		out.append(cur)
	return out


## Speed multiplier and tunnel cover at distance d along path pi, for a ground robot: [mult, hidden].
func zone_at(d: float, pi: int) -> Array:
	var mult := 1.0
	var hidden := false
	for z in paths[pi].zones:
		if d >= float(z.d0) and d < float(z.d1):
			if z.k == "tunnel":
				hidden = true
			else:
				mult *= float(z.m)
	return [mult, hidden]


func _id() -> int:
	_next_id += 1
	return _next_id


func era() -> String:
	return str(map.get("era", "Stone Age"))


## Tower ids for this map's era, in shop order (Ranged, Brute, Siege, Control).
func tower_types() -> Array:
	var out := []
	for lin in LINEAGE_ORDER:
		for id in defs.towers:
			var d: Dictionary = defs.towers[id]
			if d.lineage == lin and str(d.get("era", "Stone Age")) == era():
				out.append(id)
	return out


# ---------------------------------------------------------------- path helpers
func pos_at(d: float, pi: int = 0) -> Vector2:
	var P: Dictionary = paths[pi]
	var pts: PackedVector2Array = P.pts
	var cum: PackedFloat32Array = P.cum
	d = clampf(d, 0.0, P.length)
	for i in range(1, pts.size()):
		if d <= cum[i]:
			var seg := cum[i] - cum[i - 1]
			return pts[i - 1].lerp(pts[i], (d - cum[i - 1]) / maxf(seg, 0.0001))
	return pts[pts.size() - 1]


func dir_at(d: float, pi: int = 0) -> Vector2:
	var P: Dictionary = paths[pi]
	var pts: PackedVector2Array = P.pts
	var cum: PackedFloat32Array = P.cum
	d = clampf(d, 0.0, P.length)
	for i in range(1, pts.size()):
		if d <= cum[i] and cum[i] - cum[i - 1] > 0.0001:     # skip rift hops (no length)
			return (pts[i] - pts[i - 1]).normalized()
	return (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()


func _dist_to_polyline(p: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for i in range(1, pts.size()):
		var c := Geometry2D.get_closest_point_to_segment(p, pts[i - 1], pts[i])
		best = minf(best, c.distance_to(p))
	return best


func dist_to_path(p: Vector2) -> float:
	var best := INF
	for P in paths:
		for leg in P.legs:
			best = minf(best, _dist_to_polyline(p, leg))
	return best


func remaining(e: Dictionary) -> float:
	return float(paths[e.pi].length) - float(e.dist)


# ---------------------------------------------------------------- placement
## Unit spacing: two units can't stand closer than the sum of their footprints (the radius of the base each model
## stands on, data/footprints.json, measured from the models by tools/blender/footprints.py), so bases never clip into
## each other. A unit without a measured footprint uses its placement radius.
func footprint_of(type: String) -> float:
	var fp: Dictionary = defs.get("footprints", {}).get("towers", {})
	return maxf(float(defs.towers[type].radius), float(fp.get(type, 0.0)))


func hero_footprint() -> float:
	var fp: Dictionary = defs.get("footprints", {}).get("heroes", {})
	return maxf(HERO_RADIUS, float(fp.get(hero_id, 0.0)))


## r: placement radius (map edge, path, blockers, water); foot: footprint (spacing from other units).
func _spot_error(p: Vector2, r: float, foot := -1.0) -> String:
	if foot < 0.0:
		foot = r
	var b: Array = map.bounds
	if p.x - r < b[0] or p.x + r > b[2] or p.y - r < b[1] or p.y + r > b[3]:
		return "Can't build off the map"
	if dist_to_path(p) < path_half_width + r * 0.8:
		return "Can't build on the path"
	for bl in blockers:
		if Vector2(bl.x, bl.y).distance_to(p) < bl.z + r * 1.3:
			return "Can't build there"
	for rv in rivers:
		if _dist_to_polyline(p, rv.pts) < float(rv.half) + r * 0.9:
			return "Can't build on water"
	for t in towers:
		if t.pos.distance_to(p) < float(t.get("footprint", t.radius)) + foot:
			return "Too close to another tower"
	for h in heroes_on_field():
		if h.pos.distance_to(p) < float(h.get("footprint", HERO_RADIUS)) + foot:
			return "Too close to your hero" if int(h.get("seat", 0)) == _cur else "Too close to a hero"
	return ""


func placement_error(type: String, p: Vector2) -> String:
	var def: Dictionary = defs.towers[type]
	var err := _spot_error(p, float(def.radius), footprint_of(type))
	if err != "":
		return err
	if max_per_type > 0 and count_of(type) >= max_per_type:
		return "Limit reached: %d of each tower" % max_per_type
	if gold < tower_cost(type):
		return "Not enough gold"
	return ""


func count_of(type: String) -> int:
	var n := 0
	for t in towers:
		if t.type == type:
			n += 1
	return n


func place_tower(type: String, p: Vector2) -> int:
	if match_over() or placement_error(type, p) != "":
		return -1
	var def: Dictionary = defs.towers[type]
	var t := {
		"id": _id(), "type": type, "pos": p, "radius": float(def.radius), "footprint": footprint_of(type),
		"level": 0, "branch": "", "spent": tower_cost(type), "cd": 0.0,
		"facing": Vector2(0, 1), "kills": 0, "target": "first", "buffed": false, "dealt": 0.0, "seat": _cur,
	}
	t.stats = _compute_stats(t)
	gold -= tower_cost(type)
	stats.built += 1
	towers.append(t)
	events.append({"e": "place", "id": t.id})
	return t.id


func get_tower(id: int):
	for t in towers:
		if t.id == id:
			return t
	return null


## A tower or the hero, by id.
func get_unit(id: int):
	var t = get_tower(id)
	if t == null:
		for h in heroes_on_field():
			if h.id == id:
				return h
	return t


func tower_at(p: Vector2):
	for t in towers:
		if t.pos.distance_to(p) <= float(t.radius) + 0.15:
			return t
	return null


func _apply_mods(s: Dictionary, mods: Dictionary) -> void:
	for k in mods:
		var v = mods[k]
		if k in ["crit_mult", "boss_mult", "air_mult"]:
			s[k] = float(v)
		elif k.ends_with("_mult"):
			var base_k: String = k.trim_suffix("_mult")
			s[base_k] = float(s.get(base_k, 0.0)) * float(v)
		elif v is String or v is bool:
			s[k] = v
		else:
			# A projectile already fires once before any extra shots are bought.
			s[k] = float(s.get(k, 1.0 if k == "shots" else 0.0)) + float(v)


func _compute_stats(t: Dictionary) -> Dictionary:
	var def: Dictionary = defs.towers[t.type]
	var s: Dictionary = def.base.duplicate(true)
	for i in range(mini(t.level, 2)):
		_apply_mods(s, def.tiers[i].mods)
	if t.branch != "":
		var bt: Array = def.branches[t.branch].tiers
		for i in range(t.level - 2):
			_apply_mods(s, bt[i].mods)
	_apply_perk_stats(s)
	return s


func _apply_perk_stats(s: Dictionary) -> void:
	if tech_mult != 1.0:
		s.damage = float(s.damage) * tech_mult
		if s.has("burn"):
			s.burn = float(s.burn) * tech_mult
	if perks.is_empty():
		return
	s.damage = float(s.damage) * (1.0 + perk("damage"))
	s.range = float(s.range) * (1.0 + perk("range"))
	s.cooldown = float(s.cooldown) / (1.0 + perk("speed"))


## Returns the upgrade choices available right now: [] when maxed,
## one entry normally, two entries (A and B) at the branch point.
func upgrade_options(t: Dictionary) -> Array:
	var def: Dictionary = defs.towers[t.type]
	if t.level < 2:
		var tier: Dictionary = def.tiers[t.level]
		return [{"key": "", "name": tier.name, "cost": _credit(_discount(int(tier.cost))), "desc": tier.desc}]
	if t.level == 2:
		var out := []
		for k in ["A", "B"]:
			var br: Dictionary = def.branches[k]
			out.append({"key": k, "name": br.name, "cost": _credit(_discount(int(br.tiers[0].cost))), "desc": br.desc, "branch_pick": true})
		return out
	if t.level < 5:
		var tier2: Dictionary = def.branches[t.branch].tiers[t.level - 2]
		return [{"key": t.branch, "name": tier2.name, "cost": _credit(_discount(int(tier2.cost))), "desc": tier2.desc}]
	return []


func upgrade_tower(id: int, key: String = "") -> bool:
	var t = get_tower(id)
	if t == null or match_over():
		return false
	for opt in upgrade_options(t):
		if opt.key == key:
			if gold < opt.cost:
				return false
			gold -= opt.cost
			t.spent += opt.cost
			upgrade_credit = 0          # a Field Engineer credit covers one upgrade
			if t.level == 2:
				t.branch = key
			t.level += 1
			t.stats = _compute_stats(t)
			events.append({"e": "upgrade", "id": id})
			return true
	return false


func sell_value(t: Dictionary) -> int:
	return clampi(int(t.spent * (SELL_RATE + perk("sell"))), 0, maxi(0, int(t.spent) - 1))


func sell_tower(id: int) -> bool:
	if match_over():
		return false
	for i in range(towers.size()):
		if towers[i].id == id:
			gold += sell_value(towers[i])
			_note_best(towers[i])
			towers.remove_at(i)
			events.append({"e": "sell", "id": id})
			return true
	return false


## Best tower of the match by damage dealt (sold towers count too).
func _note_best(t: Dictionary) -> void:
	var b: Dictionary = stats.best
	if b.is_empty() or float(t.get("dealt", 0.0)) > float(b.get("dealt", 0.0)):
		stats.best = {"type": t.type, "name": tower_display_name(t), "dealt": float(t.get("dealt", 0.0)), "kills": int(t.kills), "level": int(t.level)}


func best_tower() -> Dictionary:
	for t in towers:
		_note_best(t)
	return stats.best


func cycle_target(id: int) -> String:
	var t = get_unit(id)
	if t == null:
		return ""
	t.target = TARGET_MODES[(TARGET_MODES.find(t.target) + 1) % TARGET_MODES.size()]
	return t.target


func tower_display_name(t: Dictionary) -> String:
	var def: Dictionary = defs.towers[t.type]
	if t.branch == "":
		return def.name
	return def.branches[t.branch].tiers[t.level - 3].name


# ---------------------------------------------------------------- hero
func set_hero(id: String) -> bool:
	if not defs.has("heroes") or not defs.heroes.heroes.has(id):
		return false
	hero_id = id
	hero_def = defs.heroes.heroes[id]
	hero_levels = defs.heroes.levels
	return true


func hero_placement_error(p: Vector2) -> String:
	if hero_def.is_empty():
		return "No hero selected"
	if hero != null:
		return "Your hero is already on the field"
	if match_over():
		return "Game over"
	return _spot_error(p, HERO_RADIUS, hero_footprint())


func place_hero(p: Vector2) -> bool:
	if hero_placement_error(p) != "":
		return false
	var lv0 := clampi(1 + int(perk("hero_level")), 1, hero_levels.size())
	hero = {"id": _id(), "type": hero_id, "pos": p, "radius": HERO_RADIUS, "footprint": hero_footprint(), "level": lv0, "xp": float(hero_levels[lv0 - 1]), "cd": 0.0,
		"facing": Vector2(0, 1), "kills": 0, "target": "first", "ability_cd": 0.0, "is_hero": true, "buffed": false, "seat": _cur}
	hero.stats = _hero_stats(lv0)
	if seat_count > 1:
		_rebuild_heroes()
	events.append({"e": "hero_place", "id": hero.id, "seat": _cur})
	return true


func _hero_stats(level: int) -> Dictionary:
	var s: Dictionary = hero_def.base.duplicate(true)
	var pl: Dictionary = hero_def.get("per_level", {})
	for k in pl:
		s[k] = float(s.get(k, 0.0)) + float(pl[k]) * float(level - 1)
	s.cooldown = maxf(float(s.cooldown), 0.15)
	var hs := hero_scale()
	s.damage = float(s.damage) * hs * (1.0 + HERO_LV_DAMAGE * float(hero_plevel - 1))
	s.range = float(s.range) * (1.0 + HERO_LV_RANGE * float(hero_plevel - 1))
	if s.has("armor_pierce"):
		s.armor_pierce = float(s.armor_pierce) * hs
	return s


## Heroes fight at the strength of the age being played, whatever age they come from.
func hero_scale() -> float:
	return armor_mult / maxf(0.01, Defs.era_power(str(hero_def.get("era", ""))))


func _hero_gain_xp(amount: float) -> void:
	if hero == null:
		return
	hero.xp += amount * (1.0 + perk("hero_xp"))
	while hero.level < hero_levels.size() and hero.xp >= float(hero_levels[hero.level]):
		hero.level += 1
		hero.stats = _hero_stats(hero.level)
		events.append({"e": "hero_level", "level": hero.level, "seat": _cur})


## 0..1 progress toward the next level (1.0 at max).
func hero_xp_progress() -> float:
	if hero == null or hero.level >= hero_levels.size():
		return 1.0
	var lo := float(hero_levels[hero.level - 1])
	var hi := float(hero_levels[hero.level])
	return clampf((hero.xp - lo) / maxf(hi - lo, 1.0), 0.0, 1.0)


func ability_unlocked() -> bool:
	return hero != null and hero.level >= int(hero_def.ability.get("unlock", 3))


func match_over() -> bool:
	return state == "lost" or state == "won"


func ability_ready() -> bool:
	if not ability_unlocked() or hero.ability_cd > 0.0 or match_over():
		return false
	var kind := ability_type()
	if kind == "fury":
		return true
	for e in enemies:
		if not e.alive:
			continue
		match kind:
			"rain", "strike":
				if not e.hidden:
					return true
			"flare", "emp":
				if e.pos.distance_to(hero.pos) <= float(hero_def.ability.radius):
					return true
			"freeze", "quake":
				return true
	return false


func use_ability() -> bool:
	if not ability_ready():
		return false
	var ab: Dictionary = hero_def.ability
	var lv := float(hero.level - 1)
	var src := {"hero": true, "tower_id": -1, "seat": _cur}
	var hit_pos := []
	var hit_ids := []                     # (for the visuals: the boulders / spikes land on these robots)
	var dmg := (float(ab.get("damage", 0.0)) + float(ab.get("damage_per_level", 0.0)) * lv) * hero_scale()
	match ability_type():
		"rain":
			var alive := _alive_enemies().filter(func(x): return not x.hidden)
			alive.sort_custom(func(a, b): return remaining(a) < remaining(b))
			for i in mini(int(ab.targets), alive.size()):
				hit_pos.append(alive[i].pos)
				hit_ids.append(alive[i].id)
				_damage(alive[i], dmg, "blunt", src)
		"quake":
			var st := float(ab.stun) + float(ab.get("stun_per_level", 0.0)) * lv
			if float(ab.get("delay", 0.0)) > 0.0:
				# (v0.9.45: the blow lands when the hero's clip strikes it, not at the cast)
				pending_quakes.append({"t": tick + int(float(ab.delay) / TICK), "st": st, "dmg": dmg})
				for e in enemies:
					if e.alive:
						hit_ids.append(e.id)
			else:
				hit_ids = _quake(st, dmg)
		"flare":
			var fsrc := {"hero": true, "tower_id": -1, "seat": _cur, "expose": float(ab.expose), "expose_time": float(ab.expose_time)}
			for e in enemies.duplicate():
				if e.alive and e.pos.distance_to(hero.pos) <= float(ab.radius):
					hit_pos.append(e.pos)
					hit_ids.append(e.id)
					_damage(e, dmg, "fire", fsrc)
		"fury":
			# several heroes on one board: the stronger Forge Fury wins, they never multiply
			fury_speed = maxf(fury_speed if tick < fury_until else 0.0, float(ab.speed))
			fury_until = maxi(fury_until, tick + int(float(ab.duration) / TICK))
		"strike":
			# huge hits on the toughest robots, with a splash around each
			var alive2 := _alive_enemies().filter(func(x): return not x.hidden)
			alive2.sort_custom(func(a, b): return a.hp > b.hp)
			var n := mini(int(ab.targets), alive2.size())
			var splash := float(ab.get("splash", 0.0))
			for i in n:
				var c: Dictionary = alive2[i]
				var at: Vector2 = c.pos
				hit_pos.append(at)
				hit_ids.append(c.id)
				_damage(c, dmg, "energy", src)
				if splash > 0.0:
					for o in enemies.duplicate():
						if o.alive and o.id != c.id and o.pos.distance_to(at) <= splash:
							_damage(o, dmg * 0.4, "energy", src)
		"freeze":
			var dur := float(ab.duration) + float(ab.get("duration_per_level", 0.0)) * lv
			for e in enemies:
				if e.alive:
					_apply_slow(e, float(ab.slow), dur)
					hit_pos.append(e.pos)
		"emp":
			var st2 := float(ab.stun) + float(ab.get("stun_per_level", 0.0)) * lv
			for e in enemies.duplicate():
				if e.alive and e.pos.distance_to(hero.pos) <= float(ab.radius):
					hit_pos.append(e.pos)
					e.stun_until = maxi(e.stun_until, tick + int(st2 * (0.25 if e.boss else 1.0) / TICK))
					if e.shield > 0.0:
						e.shield = 0.0
						e.last_hit = tick
						events.append({"e": "shield_break", "id": e.id})
					_damage(e, dmg, "energy", src)
	hero.ability_cd = ability_cooldown()
	events.append({"e": "ability", "ability": str(ab.id), "type": ability_type(), "pos": hero.pos, "radius": float(ab.get("radius", 0.0)), "hits": hit_pos,
		"ids": hit_ids, "seat": _cur})
	return true


## Every robot on the field is stunned (a boss a quarter as long) and hurt. Returns their ids.
func _quake(st: float, dmg: float) -> Array:
	var src := {"hero": true, "tower_id": -1, "seat": _cur}
	var ids := []
	for e in enemies.duplicate():
		if e.alive:
			e.stun_until = maxi(e.stun_until, tick + int(st * (0.25 if e.boss else 1.0) / TICK))
			ids.append(e.id)
			_damage(e, dmg, "blunt", src)
	return ids


func ability_type() -> String:
	var ab: Dictionary = hero_def.ability
	if ab.has("type"):
		return str(ab.type)
	return {"stone_rain": "rain", "earthquake": "quake", "solar_flare": "flare", "forge_fury": "fury"}.get(str(ab.id), "rain")


func _alive_enemies() -> Array:
	var out := []
	for e in enemies:
		if e.alive:
			out.append(e)
	return out


# ---------------------------------------------------------------- waves
## True while robots are still coming or still alive (not between rounds).
func wave_active() -> bool:
	if not spawn_queue.is_empty():
		return true
	for e in enemies:
		if e.alive:
			return true
	return false


func can_start_wave() -> bool:
	if match_over():
		return false
	if wave >= total_waves and not endless:
		return false   # the boss wave was the last one; no extra waves until Endless is chosen
	return spawn_queue.is_empty()


func start_wave() -> bool:
	if not can_start_wave():
		return false
	wave += 1
	state = "running"
	var groups: Array = defs.waves[wave - 1] if wave <= total_waves else _endless_wave(wave)
	var count := 0
	for g in groups:
		var fixed_path := int(g.get("path", -1))
		for i in range(int(g.count)):
			var at := tick + int(round((float(g.delay) + float(g.interval) * i) / TICK)) + 1
			var pi: int = fixed_path if fixed_path >= 0 else i % paths.size()
			spawn_queue.append({"t": at, "type": g.type, "wave": wave, "pi": mini(pi, paths.size() - 1)})
			count += 1
	spawn_queue.sort_custom(func(a, b): return a.t < b.t)
	wave_remaining[wave] = count
	events.append({"e": "wave_start", "wave": wave})
	return true


## Endless mode: deterministic, scaling remix of the era's robot roster.
func _endless_wave(n: int) -> Array:
	var k := n - total_waves
	var r := RandomNumberGenerator.new()
	r.seed = 9000 + n
	var groups := []
	var pool: Array = map.get("endless_pool", ["walker", "scout", "brute", "carrier"] if era() == "Stone Age"
		else ["walker", "scout", "brute", "carrier", "shield_bot", "repair_drone"])
	var base_counts := {"walker": 40, "scout": 45, "brute": 14, "carrier": 8, "shield_bot": 16, "repair_drone": 8}
	for i in range(2 + mini(k / 4, 3)):
		var type: String = pool[r.randi() % pool.size()]
		var base: int = base_counts.get(type, 12)
		groups.append({"type": type, "count": base + k * 3, "interval": maxf(0.08, 0.5 - k * 0.02), "delay": i * 3.0})
	if k % 5 == 0:
		groups.append({"type": str(map.get("boss", "prime_walker")), "count": 1 + k / 10, "interval": 4.0, "delay": 2.0})
	return groups


func _hp_scale(w: int) -> float:
	return 1.0 if w <= total_waves else 1.0 + 0.15 * float(w - total_waves)


# ---------------------------------------------------------------- enemies
const SPAWN_DIST := 0.0     # robots step out of the time portal, whose ring stands right where the path enters the map


func _spawn_enemy(type: String, w: int, dist: float = SPAWN_DIST, pi: int = 0) -> Dictionary:
	var d: Dictionary = defs.enemies[type]
	var mult := _hp_scale(w) * hp_mult
	if d.get("boss", false):
		mult *= float(map.get("boss_hp_mult", 1.0))
	var hp := float(d.hp) * mult
	var shield := float(d.get("shield", 0.0)) * mult
	var e := {
		"id": _id(), "type": type, "wave": w, "pi": pi, "dist": dist, "pos": pos_at(dist, pi), "prev_pos": pos_at(dist, pi),
		"hp": hp, "max_hp": hp, "speed": float(d.speed), "armor": float(d.armor) * armor_mult,
		"flying": d.get("flying", false), "cloak": d.get("cloak", false), "revealed_until": 0, "hidden": (not d.get("flying", false)) and bool(zone_at(dist, pi)[1]),
		"burn_dps": 0.0, "burn_until": 0, "burn_src": -1, "enraged": false,
		"emp_cd": float(d.emp.every) * 0.5 if d.has("emp") else 0.0,
		"boss": d.get("boss", false), "alive": true,
		"slow_amt": 0.0, "slow_until": 0, "stun_until": 0, "summon_cd": 0.0,
		"shield": shield, "max_shield": shield, "last_hit": -100000,
		"heal_cd": float(d.heal.every) if d.has("heal") else 0.0,
		"expose_amt": 0.0, "expose_until": 0,
	}
	enemies.append(e)
	events.append({"e": "spawn", "id": e.id})
	return e


func _damage(e: Dictionary, amount: float, dtype: String, src: Dictionary) -> void:
	if not e.alive:
		return
	var armor: float = maxf(0.0, e.armor - float(src.get("armor_pierce", 0.0)))
	if dtype == "blunt":
		armor *= 0.4
	elif dtype == "fire":
		armor *= 0.2
	elif dtype == "energy":
		armor *= 0.5
	var dmg := maxf(amount - armor, amount * 0.25)
	if e.boss and src.has("boss_mult"):
		dmg *= float(src.boss_mult)
	if e.flying and src.has("air_mult"):
		dmg *= float(src.air_mult)
	if src.has("shield_break") and float(src.shield_break) > 0.0 and e.shield > 0.0:
		e.shield = 0.0
		events.append({"e": "shield_break", "id": e.id})
	if src.has("burn") and float(src.burn) > 0.0:
		if _apply_effect(e, "burn_dps", "burn_until", float(src.burn), float(src.get("burn_time", 2.0))):
			e.burn_src = int(src.get("tower_id", -1))
	if tick < e.expose_until:
		dmg *= 1.0 + e.expose_amt
	_deal_damage(e, dmg, int(src.get("tower_id", -1)))
	events.append({"e": "hit", "id": e.id})
	if src.has("stun") and float(src.stun) > 0.0:
		var st := float(src.stun) * (0.25 if e.boss else 1.0)
		e.stun_until = maxi(e.stun_until, tick + int(st / TICK))
	if src.has("knockback") and not e.boss:
		e.dist = maxf(SPAWN_DIST, e.dist - float(src.knockback))
	if src.has("slow") and float(src.slow) > 0.0:
		_apply_slow(e, float(src.slow), float(src.get("slow_time", 1.0)))
	if float(src.get("expose", 0.0)) > 0.0:
		_apply_effect(e, "expose_amt", "expose_until", float(src.expose), float(src.get("expose_time", 3.0)))
	if src.has("shred") and float(src.shred) > 0.0:
		e.armor = maxf(0.0, e.armor - float(src.shred))
	if e.hp <= 0.0:
		_kill(e, src)


## The strongest active application owns its timer. Only equal strengths can refresh it.
func _apply_effect(e: Dictionary, strength: String, expiry: String, value: float, duration: float) -> bool:
	var until := tick + int(round(duration / TICK))
	if tick < e[expiry]:
		if value < e[strength]:
			return false
		if value == e[strength] and until <= e[expiry]:
			return false
	e[strength] = value
	e[expiry] = until
	return true


func _apply_slow(e: Dictionary, amount: float, duration: float) -> void:
	var slow := minf(amount, 0.85) * (0.5 if e.boss else 1.0)
	_apply_effect(e, "slow_amt", "slow_until", slow, duration)


func _deal_damage(e: Dictionary, amount: float, tid: int) -> void:
	e.last_hit = tick
	if e.shield > 0.0:
		var absorb := minf(e.shield, amount)
		e.shield -= absorb
		amount -= absorb
		if e.shield <= 0.0:
			events.append({"e": "shield_break", "id": e.id})
	if tid >= 0:
		var tower = get_tower(tid)
		if tower != null:
			tower.dealt = float(tower.get("dealt", 0.0)) + minf(amount, maxf(0.0, e.hp))
	e.hp -= amount


## Damage over time (burning): ignores armor, still eaten by shields, no hit flash.
func _raw_damage(e: Dictionary, amount: float, src: Dictionary) -> void:
	if not e.alive:
		return
	_deal_damage(e, amount, int(src.get("tower_id", -1)))
	if e.hp <= 0.0:
		_kill(e, src)


func _emp_blast(pos: Vector2, radius: float, duration: float, src_id := -1) -> void:
	for t in towers:
		if t.pos.distance_to(pos) <= radius:
			t.stun_until = maxi(int(t.get("stun_until", 0)), tick + int(duration / TICK))
	events.append({"e": "emp", "pos": pos, "radius": radius, "duration": duration, "id": src_id})


func _kill(e: Dictionary, src: Dictionary) -> void:
	e.alive = false
	var d: Dictionary = defs.enemies[e.type]
	var base_bounty := int(d.bounty)
	if int(e.wave) < 0:
		base_bounty = base_bounty / 2           # a sent robot pays half
	var exact := base_bounty * (1.0 + perk("bounty")) * bounty_mult + _bounty_frac
	var bounty := int(exact)
	_bounty_frac = exact - bounty
	_earn_split(bounty)
	stats.kills += 1
	stats.gold_earned += bounty
	var back := _cur
	seat(int(src.get("seat", _cur)))      # the hero XP goes to the seat whose unit made the kill
	if src.get("hero", false):
		if hero != null:
			hero.kills += 1
		hero_kill_xp += 10.0 + base_bounty
		_hero_gain_xp(base_bounty * 1.5)
	else:
		_hero_gain_xp(base_bounty * 0.6)   # heroes learn faster from their own kills
		if src.has("tower_id"):
			var t = get_tower(src.tower_id)
			if t != null:
				t.kills += 1
	seat(back)
	events.append({"e": "kill", "id": e.id, "pos": e.pos, "bounty": bounty, "type": e.type})
	if d.has("emp") and d.emp.get("on_death", false):
		_emp_blast(e.pos, float(d.emp.radius), float(d.emp.duration))
	if d.has("on_death"):
		var od: Dictionary = d.on_death
		for i in range(int(od.count)):
			var child := _spawn_enemy(od.type, e.wave, maxf(SPAWN_DIST, e.dist - 0.35 * i), e.pi)
			_count_child(int(e.wave))
			child.stun_until = tick + 6
	_finish_enemy(e)


func _count_child(w: int) -> void:
	if w < 0:
		convoy_alive += 1
	else:
		wave_remaining[w] += 1


func _finish_enemy(e: Dictionary) -> void:
	if int(e.wave) < 0:
		convoy_alive -= 1
		return
	wave_remaining[e.wave] -= 1
	if wave_remaining[e.wave] <= 0:
		wave_remaining.erase(e.wave)
		if lives <= 0:
			return  # A lethal leak is a defeat, not a wave clear.
		var bonus: int = int(round((80 + 10 * int(e.wave)) * (1.0 + perk("wave_bonus")) * bounty_mult))
		_earn_split(bonus)
		stats.gold_earned += bonus
		events.append({"e": "wave_clear", "wave": e.wave, "bonus": bonus})
		# The final wave can finish before an older one sent down another lane.
		if state != "running" or not wave_remaining.is_empty() or not spawn_queue.is_empty():
			return
		if wave == total_waves and not endless:
			state = "won"
			events.append({"e": "victory"})
		else:
			state = "ready"


# ---------------------------------------------------------------- targeting
## mode: first = closest to the base, strong = toughest (bosses first), close = nearest the tower, last = furthest back
func _find_targets(center: Vector2, rng_radius: float, limit: int = 1, mode: String = "first", air := true) -> Array:
	var found := []
	var r2 := rng_radius * rng_radius
	for e in enemies:
		if e.alive and e.pos.distance_squared_to(center) <= r2:
			if e.hidden:
				continue        # inside a tunnel
			if e.cloak and tick >= e.revealed_until:
				continue        # invisible until a Control tower, a spotter or the hero sees it
			if e.flying and not air:
				continue
			found.append(e)
	match mode:
		"strong":
			found.sort_custom(func(a, b): return a.max_hp > b.max_hp or (a.max_hp == b.max_hp and remaining(a) < remaining(b)))
		"close":
			found.sort_custom(func(a, b): return a.pos.distance_squared_to(center) < b.pos.distance_squared_to(center))
		"last":
			found.sort_custom(func(a, b): return remaining(a) > remaining(b))
		_:
			found.sort_custom(func(a, b): return remaining(a) < remaining(b))
	if limit > 0 and found.size() > limit:
		found.resize(limit)
	return found


func placement_range(type: String, pos: Vector2, is_hero: bool) -> float:
	if is_hero:
		return _hero_stats(clampi(1 + int(perk("hero_level")), 1, hero_levels.size())).range
	var unit := {"type": type, "pos": pos, "level": 0, "branch": ""}
	unit.stats = _compute_stats(unit)
	return _effective_stats(unit).range


## Stats for a unit right now, after the hero's aura and Forge Fury.
func _effective_stats(t: Dictionary) -> Dictionary:
	var s: Dictionary = t.stats
	var is_hero: bool = t.get("is_hero", false)
	var dmg_mult := 1.0
	var spd := 0.0
	var rng_mult := 1.0
	t.buffed = false
	if not is_hero:
		# several heroes' auras on one tower: only the strongest applies (they never stack)
		var best := -1.0
		for h in heroes_on_field():
			var hd: Dictionary = defs.heroes.heroes[h.type]
			var au: Dictionary = hd.get("aura", {})
			if au.is_empty() or t.pos.distance_to(h.pos) > float(au.get("radius", 0.0)) * (1.0 + perk("aura")):
				continue
			var lin: String = str(au.get("lineage", ""))
			if lin == "" or defs.towers[t.type].lineage == lin:
				var lv := float(h.level - 1)
				var dm := float(au.get("damage", 0.0)) + float(au.get("damage_per_level", 0.0)) * lv
				var sp := float(au.get("speed", 0.0)) + float(au.get("speed_per_level", 0.0)) * lv
				var rg := float(au.get("range", 0.0)) + float(au.get("range_per_level", 0.0)) * lv
				if dm + sp + rg > best:
					best = dm + sp + rg
					dmg_mult = 1.0 + dm
					spd = sp
					rng_mult = 1.0 + rg
				t.buffed = true
	var fury := (tick < fury_until or tick < spark_until) and not is_hero
	if not t.buffed and not fury:
		return s
	var out: Dictionary = s.duplicate()
	out.damage = float(s.damage) * dmg_mult
	out.range = float(s.range) * rng_mult
	var cdm := 1.0 - spd
	if fury:
		cdm /= 1.0 + _haste()
		t.buffed = true
	out.cooldown = float(s.cooldown) * cdm
	return out


## Ranged (projectile) and Control (pulse) towers hit flyers; Brute and Siege need anti_air. Heroes hit everything.
func can_hit_air(s: Dictionary, is_hero := false) -> bool:
	return is_hero or s.kind == "projectile" or s.kind == "pulse" or float(s.get("anti_air", 0.0)) > 0.0


func _unit_attack(t: Dictionary) -> void:
	if tick < int(t.get("stun_until", 0)):
		return          # knocked out by an EMP
	t.cd -= TICK
	if t.cd > 0.0:
		return
	var s := _effective_stats(t)
	var src := s.duplicate()
	src.tower_id = t.id
	src.seat = int(t.get("seat", 0))
	var air := can_hit_air(s, t.get("is_hero", false))
	src.air = air
	if t.get("is_hero", false):
		src.hero = true
	match s.kind:
		"projectile":
			var tg := _find_targets(t.pos, s.range, int(s.get("shots", 1)), t.target, air)
			if tg.is_empty():
				return
			t.facing = (tg[0].pos - t.pos).normalized()
			for e in tg:
				var dmg := float(s.damage)
				var crit := false
				if s.has("crit_chance") and rng.randf() < float(s.crit_chance):
					dmg *= float(s.get("crit_mult", 2.0))
					crit = true
				_add_projectile({"kind": "homing", "pos": t.pos, "target": e.id, "aim": e.pos,
					"speed": float(s.proj_speed), "damage": dmg, "src": src, "crit": crit})
			t.cd = float(s.cooldown)
			events.append({"e": "fire", "id": t.id})
		"lob":
			var tg2 := _find_targets(t.pos, s.range, 1, t.target, air)
			if tg2.is_empty():
				return
			var e2: Dictionary = tg2[0]
			var flight := float(s.flight)
			var lead := pos_at(e2.dist + e2.speed * flight * 0.85, e2.pi)
			t.facing = (lead - t.pos).normalized()
			_add_projectile({"kind": "lob", "pos": t.pos, "start": t.pos, "aim": lead,
				"t": 0.0, "flight": flight, "damage": float(s.damage), "src": src})
			t.cd = float(s.cooldown)
			events.append({"e": "fire", "id": t.id})
		"melee":
			var tg3 := _find_targets(t.pos, s.range, int(s.max_targets), t.target, air)
			if tg3.is_empty():
				return
			t.facing = (tg3[0].pos - t.pos).normalized()
			var hit3 := []
			for e3 in tg3:
				hit3.append(e3.id)
				_damage(e3, float(s.damage), s.dtype, src)
			t.cd = float(s.cooldown)
			events.append({"e": "slam", "id": t.id, "radius": float(s.range), "targets": hit3})    # (targets: for the visuals)
		"pulse":
			var tg4 := _find_targets(t.pos, s.range, 0, "first", air)
			if tg4.is_empty():
				return
			var hit4 := []
			for e4 in tg4:
				hit4.append(e4.id)
				_damage(e4, float(s.damage), s.dtype, src)
			t.cd = float(s.cooldown)
			events.append({"e": "pulse", "id": t.id, "radius": float(s.range), "targets": hit4})


# ---------------------------------------------------------------- main step
func step() -> void:
	if match_over():
		return
	tick += 1
	var back := _cur

	# online rules: bots, income, waves that start by themselves
	if seat_count > 1 or not seat_bot.is_empty():
		for s0 in seat_count:
			if s0 < seat_bot.size() and seat_bot[s0] and (tick + s0 * 7) % bot_every == 0:
				_bot_think(s0)
		seat(back)
	if income_every > 0 and tick % income_every == 0:
		if seat_state.is_empty():
			gold += income_base + (int(seat_income[0]) if not seat_income.is_empty() else 0)
		else:
			_save_ctx()
			for s1 in seat_count:
				seat_state[s1].gold = int(seat_state[s1].gold) + maxi(0, income_base + int(seat_income[s1]))
			gold = int(seat_state[_cur].gold)
		events.append({"e": "income"})
	if duel_wave_gap > 0 and tick >= _next_duel_wave and can_start_wave():
		start_wave()
		_next_duel_wave = tick + duel_wave_gap
	if first_wave_at > 0 and wave == 0 and tick >= first_wave_at and can_start_wave():
		start_wave()
	if coop_auto_gap > 0 and wave >= 1 and state == "ready" and spawn_queue.is_empty() and can_start_wave():
		if _auto_at < 0:
			_auto_at = tick + coop_auto_gap
		elif tick >= _auto_at:
			_auto_at = -1
			start_wave()
	else:
		_auto_at = -1

	# a hero's quake landing
	for s2 in seat_count:
		seat(s2)
		while not pending_quakes.is_empty() and int(pending_quakes[0].t) <= tick:
			var q: Dictionary = pending_quakes.pop_front()
			var qids := _quake(float(q.st), float(q.dmg))
			events.append({"e": "quake_land", "ids": qids, "pos": hero.pos if hero != null else Vector2.ZERO, "seat": _cur})
	seat(back)

	# spawns
	while not spawn_queue.is_empty() and spawn_queue[0].t <= tick:
		var s: Dictionary = spawn_queue.pop_front()
		_spawn_enemy(s.type, s.wave, SPAWN_DIST, int(s.get("pi", 0)))
	while not convoy_queue.is_empty() and int(convoy_queue[0].t) <= tick:
		var cq: Dictionary = convoy_queue.pop_front()
		var ce := _spawn_enemy(str(cq.type), -1, SPAWN_DIST, mini(int(cq.pi), paths.size() - 1))
		ce.sent = true
		convoy_alive += 1

	# movement, shields, healing, boss summons, leaks
	for e in enemies:
		if not e.alive:
			continue
		e.prev_pos = e.pos
		var dd: Dictionary = defs.enemies[e.type]
		if dd.has("regen") and e.hp < e.max_hp:
			e.hp = minf(e.max_hp, e.hp + e.max_hp * float(dd.regen) * TICK)
		if dd.has("enrage") and not e.enraged and e.hp < e.max_hp * float(dd.enrage.below):
			e.enraged = true
			e.speed *= float(dd.enrage.speed_mult)
			events.append({"e": "enrage", "id": e.id})
		if tick < e.burn_until:
			_raw_damage(e, e.burn_dps * TICK, {"tower_id": e.burn_src})
			if not e.alive:
				continue
		if dd.has("emp") and float(dd.emp.every) < 900.0:
			e.emp_cd -= TICK
			if e.emp_cd <= 0.0:
				e.emp_cd = float(dd.emp.every)
				_emp_blast(e.pos, float(dd.emp.radius), float(dd.emp.duration), int(e.id))
		var d_before: float = e.dist
		if tick >= e.stun_until:
			var sp: float = e.speed
			if tick < e.slow_until:
				sp *= 1.0 - e.slow_amt
			if not e.flying:
				sp *= float(zone_at(e.dist, e.pi)[0])     # speed lanes and mud (flyers pass over them)
			e.dist += sp * TICK
		var d: Dictionary = defs.enemies[e.type]
		if e.max_shield > 0.0 and e.shield < e.max_shield and tick - e.last_hit > int(float(d.get("shield_delay", 3.0)) / TICK):
			e.shield = e.max_shield
			events.append({"e": "shield_up", "id": e.id})
		if d.has("heal"):
			e.heal_cd -= TICK
			if e.heal_cd <= 0.0:
				e.heal_cd = float(d.heal.every)
				var healed := false
				var hr := float(d.heal.radius)
				for o in enemies:
					if o.alive and o.id != e.id and not o.boss and o.hp < o.max_hp and o.pos.distance_to(e.pos) <= hr:
						o.hp = minf(o.max_hp, o.hp + o.max_hp * float(d.heal.pct))
						healed = true
				if healed:
					events.append({"e": "heal", "id": e.id, "radius": hr})
		if d.has("summon"):
			e.summon_cd -= TICK
			if e.summon_cd <= 0.0:
				e.summon_cd = float(d.summon.every)
				for i in range(int(d.summon.count)):
					_spawn_enemy(d.summon.type, e.wave, e.dist + 0.6 + 0.4 * i, e.pi)
					_count_child(int(e.wave))
				events.append({"e": "summon", "id": e.id})
		if e.dist >= float(paths[e.pi].length):
			e.alive = false
			var loss: int = mini(int(d.leak), lives)
			loss = _shield_leak(loss)
			lives -= loss
			stats.leaked += 1
			events.append({"e": "leak", "id": e.id, "lives": loss, "type": e.type, "hp": e.hp, "max_hp": e.max_hp})
			_finish_enemy(e)
			if lives <= 0:
				state = "lost"
				events.append({"e": "defeat"})
				return
		e.pos = pos_at(e.dist, e.pi)
		for rf in paths[e.pi].rifts:            # stepped through a time rift: jump, no slide across the map
			if d_before <= float(rf.d) and e.dist > float(rf.d):
				e.prev_pos = e.pos
				events.append({"e": "warp", "id": e.id, "from": rf.from, "to": rf.to})
		e.hidden = (not e.flying) and bool(zone_at(e.dist, e.pi)[1])

	_reveal_cloaked()

	# towers and hero
	for t in towers:
		_unit_attack(t)
	var fighting := wave_active()
	for s3 in seat_count:
		seat(s3)
		if hero != null:
			_unit_attack(hero)
			if fighting:      # the ability only recharges while a wave is actually being fought
				hero.ability_cd = maxf(0.0, hero.ability_cd - TICK)
	seat(back)

	# projectiles
	var keep := []
	for p in projectiles:
		if p.kind == "homing":
			var tgt = _enemy_by_id(p.target)
			if tgt != null and tgt.alive:
				p.aim = tgt.pos
			var to: Vector2 = p.aim - p.pos
			var stepd: float = p.speed * TICK
			if to.length() <= stepd + 0.2:
				p.pos = p.aim
				_impact(p, tgt if (tgt != null and tgt.alive) else null)
				continue
			p.pos += to.normalized() * stepd
		else:
			p.t += TICK
			var a: float = clampf(p.t / p.flight, 0.0, 1.0)
			p.pos = p.start.lerp(p.aim, a)
			if a >= 1.0:
				_impact(p, null)
				continue
		keep.append(p)
	projectiles = keep

	# drop dead enemies
	var alive := []
	for e in enemies:
		if e.alive:
			alive.append(e)
	enemies = alive


## Cloaked robots become targetable for 2 s when inside the range of a Control tower, a spotter (detect) or the hero.
func _reveal_cloaked() -> void:
	_beacon_reveal()
	var any := false
	for e in enemies:
		if e.alive and e.cloak:
			any = true
			break
	if not any:
		return
	var eyes := []
	for t in towers:
		if t.stats.kind == "pulse" or float(t.stats.get("detect", 0.0)) > 0.0:
			eyes.append([t.pos, float(t.stats.range)])
	for h in heroes_on_field():
		var au: Dictionary = defs.heroes.heroes[h.type].get("aura", {})
		eyes.append([h.pos, maxf(float(h.stats.range), float(au.get("radius", 0.0)) * (1.0 + perk("aura"))) + 0.5])
	for e in enemies:
		if not e.alive or not e.cloak:
			continue
		for ey in eyes:
			if e.pos.distance_to(ey[0]) <= ey[1]:
				if tick >= e.revealed_until:
					events.append({"e": "reveal", "id": e.id})
				e.revealed_until = tick + 60
				break


func _add_projectile(p: Dictionary) -> void:
	p.id = _id()
	projectiles.append(p)
	events.append({"e": "proj", "id": p.id})


## Lasers and arcs jump from robot to robot, losing 30% each jump.
func _chain(first: Dictionary, p: Dictionary, src: Dictionary) -> void:
	var hit := [first.id]
	var pts := [first.pos]
	var cur: Dictionary = first
	var dmg := float(p.damage)
	var reach := float(src.get("chain_range", 2.5))
	for k in int(src.chain):
		dmg *= 0.7
		var best = null
		var bd := reach
		for e in enemies:
			if e.alive and not e.hidden and not (e.id in hit) and not (e.cloak and tick >= e.revealed_until):
				var d: float = e.pos.distance_to(cur.pos)
				if d <= bd:
					bd = d
					best = e
		if best == null:
			break
		hit.append(best.id)
		pts.append(best.pos)
		_damage(best, dmg, src.dtype, src)
		cur = best
	if pts.size() > 1:
		events.append({"e": "chain", "pts": pts})


func _enemy_by_id(id: int):
	for e in enemies:
		if e.id == id:
			return e
	return null


func _impact(p: Dictionary, direct) -> void:
	var src: Dictionary = p.src
	var splash := float(src.get("splash", 0.0))
	if direct != null:
		_damage(direct, p.damage, src.dtype, src)
		if int(src.get("chain", 0)) > 0:
			_chain(direct, p, src)
	if splash > 0.0:
		for e in _find_targets(p.pos, splash, 0, "first", bool(src.get("air", true))):
			if direct == null or e.id != direct.id:
				_damage(e, p.damage * (1.0 if direct == null else 0.6), src.dtype, src)
	events.append({"e": "impact", "pid": p.id, "pos": p.pos, "splash": splash, "crit": p.get("crit", false),
		"tower": int(src.get("tower_id", -1)), "dtype": str(src.get("dtype", "")),
		"eid": int(direct.id) if direct != null else -1})        # (tower, dtype, the robot hit: for the visuals)


# ---------------------------------------------------------------- Arcade power-ups and the wave rewind (solo only)
# Small, deterministic effects the game applies when a power-up is bought (game/store.gd lists them). They live here
# so a replay of the same inputs gives the same match.
var spark_until := 0          # Forge Spark: towers attack faster until this tick
var spark_speed := 0.0
var beacon_until := 0         # Rift Beacon: cloaked robots stay revealed until this tick
var gate_shield := 0          # Gate Shield: lives of leak damage still to absorb
var upgrade_credit := 0       # Field Engineer: gold off the next tower upgrade


func add_gold(n: int) -> void:
	gold += maxi(0, n)


## Every robot on the field slows down (bosses get half, as with every slow). Stronger slows keep their timer.
func slow_all(amount: float, secs: float) -> int:
	var n := 0
	for e in enemies:
		if e.alive:
			_apply_slow(e, amount, secs)
			n += 1
	return n


## Cloaked robots, including ones that come out of the portal meanwhile, can be targeted for secs.
func reveal_all(secs: float) -> void:
	beacon_until = maxi(beacon_until, tick + int(round(secs / TICK)))
	_beacon_reveal()


func _beacon_reveal() -> void:
	if tick >= beacon_until:
		return
	for e in enemies:
		if e.alive and e.cloak:
			if tick >= e.revealed_until:
				events.append({"e": "reveal", "id": e.id})
			e.revealed_until = maxi(e.revealed_until, beacon_until)


## The next `lives` lives of leak damage are absorbed. It can't revive a base that has already fallen.
func add_gate_shield(n: int) -> bool:
	if lives <= 0 or match_over():
		return false
	gate_shield += maxi(0, n)
	return true


func _shield_leak(loss: int) -> int:
	if gate_shield <= 0 or loss <= 0:
		return loss
	var soak := mini(gate_shield, loss)
	gate_shield -= soak
	events.append({"e": "shielded", "lives": soak, "left": gate_shield})
	return loss - soak


## Towers attack (1 + speed) times as fast for secs. With Forge Fury active only the stronger of the two applies.
func haste(speed: float, secs: float) -> void:
	spark_speed = maxf(speed, spark_speed if tick < spark_until else 0.0)
	spark_until = maxi(spark_until, tick + int(round(secs / TICK)))


func _haste() -> float:
	var h := fury_speed if tick < fury_until else 0.0
	if tick < spark_until:
		h = maxf(h, spark_speed)
	return h


func add_upgrade_credit(n: int) -> void:
	upgrade_credit = maxi(upgrade_credit, n)


func _credit(cost: int) -> int:
	return maxi(0, cost - upgrade_credit)


## Pulls up to n robots (never bosses) back frac of their route, nearest the base first. HP and rewards stay.
## Returns their ids.
func recall(n: int, frac: float) -> Array:
	var list := enemies.filter(func(e): return e.alive and not e.boss)
	list.sort_custom(func(a, b): return remaining(a) < remaining(b))
	var ids := []
	for i in mini(n, list.size()):
		var e: Dictionary = list[i]
		e.dist = maxf(SPAWN_DIST, float(e.dist) - float(paths[e.pi].length) * frac)
		e.pos = pos_at(e.dist, e.pi)
		e.prev_pos = e.pos
		e.hidden = (not e.flying) and bool(zone_at(e.dist, e.pi)[1])
		ids.append(e.id)
	if not ids.is_empty():
		events.append({"e": "recall", "ids": ids})
	return ids


## No robot on the field or still to come: a safe point for the rewind checkpoint.
func field_clear() -> bool:
	return spawn_queue.is_empty() and _alive_enemies().is_empty() and not match_over()


## Everything that changes during a match, deep-copied (maps, defs and paths are fixed and stay shared). Reads the
## script's own variables, so state added later is included without editing this list.
const _SNAP_SKIP := ["defs", "map", "paths", "path", "cum_len", "path_length", "blockers", "rivers", "hero_def", "hero_levels", "events"]
func snapshot() -> Dictionary:
	var snap := {"_rng_seed": rng.seed, "_rng_state": rng.state}
	for p in get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) or str(p.name) in _SNAP_SKIP:
			continue
		var v = get(p.name)
		if v is Object:
			continue
		snap[p.name] = v.duplicate(true) if (v is Dictionary or v is Array) else v
	snap.projectiles = []         # a safe point has nothing left to hit
	return snap


func restore(snap: Dictionary) -> void:
	for k in snap:
		if str(k).begins_with("_rng"):
			continue
		var v = snap[k]
		set(k, v.duplicate(true) if (v is Dictionary or v is Array) else v)
	rng.seed = int(snap._rng_seed)
	rng.state = int(snap._rng_state)
	events.clear()
