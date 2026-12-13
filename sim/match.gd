## An online match: one or more boards (Sim), the seats playing them, and the lockstep turn clock.
## Every phone runs every board from the same seed and the same ordered commands, so nothing but commands ever
## crosses the network. A turn is TURN_TICKS simulation ticks; each human seat sends one message per turn (its
## commands for the turn DELAY turns ahead, often empty). A phone runs turn k only once it holds turn k from every
## human seat still in the match. Bots are part of the simulation, so they need no messages at all.
class_name Match
extends RefCounted

const TURN_TICKS := 6           # 0.2 s
const DELAY := 3                # commands run 0.6 s after they're sent (covers the app's relay)
const HASH_EVERY := 25          # turns between state checks (5 s)
const MAX_CMDS := 8             # per message (stays far below the 600-character limit)

## Room kinds. mode/size/minutes/teams go to homebrew.multiplayer.join.
const MODES := {
	"coop": {"mode": "rift_coop", "size": 4, "minutes": 30, "teams": 0, "name": "Co-op", "desc": "Hold the Rift together: one battlefield, shared lives, your own hero and gold."},
	"duel": {"mode": "portal_duel", "size": 2, "minutes": 12, "teams": 2, "name": "Portal Duel", "desc": "1 v 1. Defend your board and send robots through your rival's portal."},
	"duos": {"mode": "rift_duos", "size": 4, "minutes": 15, "teams": 2, "name": "Team Battle", "desc": "2 v 2. Share a board with a teammate and send robots at the other team."},
}
## Portal Duel sends: battle gold cost, income change per payout, robots and spacing.
const SENDS := [
	{"id": "walkers", "name": "Six Walkers", "type": "walker", "count": 6, "cost": 40, "income": 2, "spacing": 0.45},
	{"id": "scouts", "name": "Four Scouts", "type": "scout", "count": 4, "cost": 60, "income": 3, "spacing": 0.35},
	{"id": "brute", "name": "Brute", "type": "brute", "count": 1, "cost": 110, "income": 1, "spacing": 0.0},
	{"id": "carrier", "name": "Carrier", "type": "carrier", "count": 1, "cost": 150, "income": 0, "spacing": 0.0},
	{"id": "shield", "name": "Shield Bot", "type": "shield_bot", "count": 2, "cost": 220, "income": -3, "spacing": 0.8},
]
const SEND_WARN_TICKS := 90      # robots arrive 3 s after the warning
const DUEL_SETUP_TICKS := 1800   # the first minute: no sends
const DUEL_START_GOLD := 650
const DUEL_LIVES := 50
const COOP_SEAT_GOLD := 350
const DUEL_LIMIT_TICKS := 30 * 60 * 9    # after 9 minutes: no more sends, overtime waves keep escalating
const DUEL_HARD_TICKS := 30 * 60 * 11    # then the side with more lives wins
## Public rooms rotate through maps the modes were tuned on (the friends-lobby host can pick any map they own).
const ROTATION := {
	"coop": ["mammoth_valley", "glacier_pass", "river_delta", "highland_ford", "volcano_ridge", "olive_hills"],
	"duel": ["mammoth_valley", "highland_ford", "glacier_pass", "river_delta"],
	"duos": ["mammoth_valley", "river_delta", "highland_ford", "glacier_pass"],
}

var kind := "coop"
var mode_def: Dictionary = {}
var map_id := ""
var seed_value := 1
var my_seat := 0
var players: Array = []          # [{slot, name, color, bot}] by seat (index = seat)
var seat_count := 0
var seat_board: Array = []       # seat -> board index
var seat_local: Array = []       # seat -> seat index within its board
var seat_team: Array = []
var boards: Array = []           # Sim
var board_seats: Array = []      # board -> [seats]
var heroes: Array = []           # seat -> hero id
var turn := 0                    # the next turn to run
var sub_tick := 0                # ticks of the current turn already run
var inbox := {}                  # turn -> {seat: [cmds]}
var last_from := {}              # seat -> the newest turn received from it
var departed := {}               # seat -> the first turn it no longer sends (it plays as a bot from then on)
var outbox: Array = []           # this phone's commands waiting for the next message
var sent_upto := -1              # the newest turn this phone has sent
var my_hashes := {}
var peer_hashes := {}            # turn -> hashes other phones reported before this phone got there
var desync := false
var over := false
var result := ""                 # "won" | "lost" | "draw" (from this phone's side)
var winner_team := -1
var sends_used := {}             # seat -> count (stats)
var settings: Dictionary = {}
var loaded := false              # this phone's battle scene is ready (it starts sending turns)


func is_human(s: int) -> bool:
	return not bool(players[s].get("bot", false)) and not (departed.has(s))


func setup(p_kind: String, p_map: String, p_seed: int, p_players: Array, p_heroes: Array, p_you: int, p_settings: Dictionary) -> void:
	kind = p_kind
	mode_def = MODES[kind]
	map_id = p_map
	seed_value = p_seed
	my_seat = p_you
	settings = p_settings
	seat_count = p_players.size()
	players = p_players
	heroes = p_heroes
	var n_boards := 1 if kind == "coop" else 2
	var per := 1 if kind == "duel" else (2 if kind == "duos" else seat_count)
	seat_board.clear()
	seat_local.clear()
	seat_team.clear()
	board_seats.clear()
	for b in n_boards:
		board_seats.append([])
	for s in seat_count:
		var b := 0 if kind == "coop" else mini(s / per, n_boards - 1)
		seat_board.append(b)
		seat_team.append(b)
		seat_local.append(board_seats[b].size())
		board_seats[b].append(s)
	var map := Defs.load_map(map_id)
	boards.clear()
	for b in n_boards:
		var defs := Defs.load_all(map)
		var sim := Sim.new()
		sim.setup(defs, map, seed_value + b * 7919)
		var hs: Array = []
		var bots: Array = []
		for s in board_seats[b]:
			hs.append(heroes[s])
			bots.append(bool(players[s].get("bot", false)))
		var n: int = board_seats[b].size()
		if kind == "coop":
			sim.setup_seats(n, hs, COOP_SEAT_GOLD, bots)
			# more seats, tougher robots: the bounty is split, but four heroes and four wallets hit hard
			sim.hp_mult *= 1.0 + 0.3 * float(n - 1)
			sim.bounty_mult = 1.0 + 0.4 * float(n - 1)
			sim.coop_auto_gap = 30 * 7
			sim.first_wave_at = 30 * 40
		else:
			sim.setup_seats(n, hs, DUEL_START_GOLD / n, bots)
			sim.lives = DUEL_LIVES
			sim.start_lives = DUEL_LIVES
			sim.endless = true
			sim.duel_wave_gap = 30 * 22
			sim._next_duel_wave = 30 * 12
			sim.income_every = 30 * 6
			sim.income_base = 50 / n
		sim.view_seat = int(seat_local[my_seat]) if seat_board[my_seat] == b else 0
		sim.seat(sim.view_seat)
		boards.append(sim)
	turn = 0
	sub_tick = 0
	inbox.clear()
	last_from.clear()
	departed.clear()
	outbox.clear()
	sent_upto = -1
	my_hashes.clear()
	over = false
	desync = false
	result = ""
	for s in seat_count:
		last_from[s] = -1


func my_board() -> Sim:
	return boards[seat_board[my_seat]]


func rival_board() -> Sim:
	if boards.size() < 2:
		return null
	return boards[1 - int(seat_board[my_seat])]


func seat_name(s: int) -> String:
	if s < 0 or s >= players.size():
		return ""
	return str(players[s].get("name", "Player %d" % (s + 1)))


func seat_color(s: int) -> Color:
	var c = players[s].get("color", "") if s < players.size() else ""
	if c is String and c.begins_with("#"):
		return Color.html(c)
	return [Color(0.35, 0.75, 1.0), Color(1.0, 0.55, 0.3), Color(0.55, 0.95, 0.45), Color(0.95, 0.45, 0.85)][s % 4]


## Seat of a unit on my board (towers and heroes carry their board-local seat).
func global_seat(board: int, local: int) -> int:
	var list: Array = board_seats[board]
	return int(list[local]) if local >= 0 and local < list.size() else -1


# ---------------------------------------------------------------- commands and messages
func queue(cmd: Array) -> void:
	if not over:
		outbox.append(cmd)


## The message this phone sends next (or null when it's DELAY turns ahead already). Call until it returns null.
func next_message():
	if over or not loaded:
		return null
	var k := sent_upto + 1
	if k > turn + DELAY:
		return null
	var cmds: Array = []
	while not outbox.is_empty() and cmds.size() < MAX_CMDS:
		cmds.append(outbox.pop_front())
	var msg := {"k": k, "c": cmds}
	var hk := k - DELAY - 1
	if hk >= 0 and hk % HASH_EVERY == 0 and my_hashes.has(hk):
		msg.h = my_hashes[hk]
		msg.hk = hk
	sent_upto = k
	_store(my_seat, k, cmds)
	return msg


func receive(from: int, data) -> void:
	if not (data is Dictionary) or not data.has("k") or from < 0 or from >= seat_count or from == my_seat:
		return
	var k := int(data.k)
	if departed.has(from) and k >= int(departed[from]):
		return
	var cmds: Array = data.get("c", []) if data.get("c", []) is Array else []
	_store(from, k, cmds)
	if data.has("h"):
		var hk := int(data.hk)
		if my_hashes.has(hk):
			if int(my_hashes[hk]) != int(data.h):
				desync = true
		else:
			if not peer_hashes.has(hk):
				peer_hashes[hk] = []
			peer_hashes[hk].append(int(data.h))


func _store(s: int, k: int, cmds: Array) -> void:
	if not inbox.has(k):
		inbox[k] = {}
	inbox[k][s] = cmds
	last_from[s] = maxi(int(last_from.get(s, -1)), k)


## A seat left: it plays as a bot from the first turn it didn't send. Everyone got the same messages from it before
## the room said it left, so every phone picks the same turn.
func seat_left(s: int) -> void:
	if s < 0 or s >= seat_count or departed.has(s) or bool(players[s].get("bot", false)):
		return
	var at := int(last_from.get(s, -1)) + 1
	departed[s] = at


## Seats this phone is still waiting on for the next turn ([] = ready to run).
func waiting_on() -> Array:
	var out: Array = []
	var got: Dictionary = inbox.get(turn, {})
	for s in seat_count:
		if bool(players[s].get("bot", false)):
			continue
		if departed.has(s) and turn >= int(departed[s]):
			continue
		if not got.has(s):
			out.append(s)
	return out


func can_run() -> bool:
	return not over and waiting_on().is_empty()


func run_turn() -> void:
	for i in TURN_TICKS:
		if not step_tick():
			break


## One simulation tick of every board. At the start of a turn it needs every seat's commands for that turn and
## returns false (nothing happens) while one is still missing. The game calls this once per tick so motion stays smooth.
func step_tick() -> bool:
	if over:
		return false
	if sub_tick == 0:
		if not can_run():
			return false
		_begin_turn()
	for b in boards:
		b.step()
	if kind != "coop":
		_duel_tick()
	_check_over()
	sub_tick += 1
	if sub_tick >= TURN_TICKS or over:
		_end_turn()
	return true


func _begin_turn() -> void:
	var got: Dictionary = inbox.get(turn, {})
	inbox.erase(turn)
	# seats that left become bots on their board from this turn
	for s in departed:
		if turn == int(departed[s]):
			var b: Sim = boards[seat_board[s]]
			b.seat_bot[seat_local[s]] = true
	for s in seat_count:
		if not got.has(s):
			continue
		for c in got[s]:
			if c is Array and not c.is_empty():
				_apply(s, c)


func _end_turn() -> void:
	sub_tick = 0
	# boards nobody is watching: drop their events so they don't pile up
	var mine := my_board()
	for b in boards:
		if b != mine:
			b.events.clear()
	if turn % HASH_EVERY == 0:
		var h := state_hash()
		my_hashes[turn] = h
		for ph in peer_hashes.get(turn, []):
			if int(ph) != h:
				desync = true
		peer_hashes.erase(turn)
		if my_hashes.size() > 8:
			my_hashes.erase(my_hashes.keys().min())
	turn += 1


## How many turns the furthest other phone is ahead of this one (they send DELAY turns ahead of where they are).
func lead() -> int:
	var best := 0
	for s in seat_count:
		if s == my_seat or not is_human(s):
			continue
		best = maxi(best, int(last_from.get(s, -1)) - DELAY - turn)
	return best


func _apply(s: int, c: Array) -> void:
	var b: Sim = boards[seat_board[s]]
	var ls: int = seat_local[s]
	if str(c[0]) == "v":
		_send(s, str(c[1]) if c.size() > 1 else "")
		return
	if str(c[0]) == "g" and c.size() >= 3:
		# gifts name a global seat; it must be on the same board
		var to := int(c[1])
		if to < 0 or to >= seat_count or seat_board[to] != seat_board[s]:
			return
		c = ["g", seat_local[to], int(c[2])]
	b.apply_cmd(ls, c)


func send_def(id: String) -> Dictionary:
	for d in SENDS:
		if d.id == id:
			return d
	return {}


func can_send(s: int, id: String) -> String:
	if kind == "coop":
		return "Not in co-op"
	var d := send_def(id)
	if d.is_empty():
		return "Unknown"
	var b: Sim = boards[seat_board[s]]
	if b.tick < DUEL_SETUP_TICKS:
		return "Sends open at 1:00"
	if b.tick >= DUEL_LIMIT_TICKS:
		return "Overtime: no more sends"
	if b.seat_gold(seat_local[s]) < int(d.cost):
		return "Not enough gold"
	var rival: Sim = boards[1 - int(seat_board[s])]
	if rival.convoy_queue.size() + rival.convoy_alive > 24:
		return "Their portal is full"
	return ""


func _send(s: int, id: String) -> void:
	if can_send(s, id) != "":
		return
	var d := send_def(id)
	var b: Sim = boards[seat_board[s]]
	var ls: int = seat_local[s]
	var back := b.current_seat()
	b.seat(ls)
	b.gold -= int(d.cost)
	b.seat_income[ls] = int(b.seat_income[ls]) + int(d.income)
	b.events.append({"e": "sent", "id": id, "seat": ls})
	b.seat(back)
	sends_used[s] = int(sends_used.get(s, 0)) + 1
	var rival: Sim = boards[1 - int(seat_board[s])]
	rival.send_convoy(str(d.type), int(d.count), float(d.spacing), SEND_WARN_TICKS)


## Duel bots spend some gold on sends (deterministic: every phone makes the same choice).
func _duel_tick() -> void:
	var b0: Sim = boards[0]
	if b0.tick % 150 != 75 or b0.tick < DUEL_SETUP_TICKS:
		return
	for s in seat_count:
		var b: Sim = boards[seat_board[s]]
		if not bool(b.seat_bot[seat_local[s]]):
			continue
		var g := b.seat_gold(seat_local[s])
		var pick := ""
		for d in SENDS:
			if g >= int(d.cost) * 2 + 150 and int(d.income) >= 0:
				pick = str(d.id)
		if pick != "" and (b.tick / 150 + s) % 2 == 0:
			_send(s, pick)


func _check_over() -> bool:
	if over:
		return true
	if kind == "coop":
		var b: Sim = boards[0]
		if b.state == "won" or b.state == "lost":
			over = true
			result = b.state
			winner_team = 0 if b.state == "won" else -1
		return over
	var lost0: bool = boards[0].state == "lost"
	var lost1: bool = boards[1].state == "lost"
	var t: int = boards[0].tick
	if lost0 or lost1 or t >= DUEL_HARD_TICKS:
		over = true
		if lost0 and lost1:
			winner_team = -1
		elif lost0:
			winner_team = 1
		elif lost1:
			winner_team = 0
		else:
			var l0: int = boards[0].lives
			var l1: int = boards[1].lives
			winner_team = -1 if l0 == l1 else (0 if l0 > l1 else 1)
		for b in boards:
			if b.state != "lost":
				b.state = "won"
		var mine := int(seat_team[my_seat])
		result = "draw" if winner_team < 0 else ("won" if winner_team == mine else "lost")
	return over


## A small number that differs when two phones disagree about the match.
func state_hash() -> int:
	var parts: Array = [turn]
	for b in boards:
		parts.append(b.tick)
		parts.append(b.lives)
		parts.append(b.wave)
		parts.append(b.enemies.size())
		parts.append(b.towers.size())
		for s in b.seat_count:
			parts.append(b.seat_gold(s))
		var hp := 0
		for e in b.enemies:
			hp += int(e.hp)
		parts.append(hp)
	return hash(str(parts)) & 0x7fffffff
