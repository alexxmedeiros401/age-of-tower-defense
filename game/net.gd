## Online play (autoload "Net"): the room through homebrew.multiplayer, the lobby, and the running Match.
## It outlives scene changes, so the lobby (on Home), the loading screen and the battle all share one room.
extends Node

signal changed          # lobby, seats, state or result changed: screens redraw

var state := "idle"     # idle | joining | lobby | loading | playing | over
var kind := "coop"
var you := -1
var lobby: Dictionary = {}        # the latest lobby event
var lobby_at := 0                 # Time.get_ticks_msec() when it arrived (startsIn counts down from there)
var start_ev: Dictionary = {}
var current: Match = null
var reason := ""                  # why joining failed (shown with an offer of solo play)
var again_open := false           # the room stays open for Play again
var closed := false
var party := false                # a friends lobby (the host picks the mode and map, then starts)
var waiting_invite := false       # the friends are mid-match; join again every few seconds
var _retry_t := 0.0
var _joined_kind := ""
var _party_tries: Array = []
var assisted := false
var notes: Array = []             # short lines for the battle HUD ("Ana took over", "Sync problem")

const REASONS := {
	"unavailable": "Online play isn't available right now.",
	"signed_out": "Sign in to the Homebrew Arcade app to play online.",
	"owner_plan": "Online play is switched off for this game right now.",
	"mp_hours": "Online play is resting for today. Try again later.",
	"age": "Online play isn't available for this account.",
	"network": "No connection. Check your internet and try again.",
	"party_too_big": "Your party is too big for this mode. Try Co-op or Team Battle.",
	"full": "That room is full.",
	"started": "Your friends are in a current. You'll join them when it ends.",
	"different_mode": "Your friends are playing a different mode.",
	"not_joinable": "That room can't be joined.",
	"lobby_gone": "That lobby has closed.",
	"lobby_private": "That lobby is private.",
	"lobby_not_friends": "That lobby is for friends only.",
	"error": "Something went wrong joining. Try again.",
	"cancelled": "Joining was cancelled.",
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Arcade.mp_event.connect(_on_event)


func available() -> bool:
	return Arcade.mp_available


func online() -> bool:
	return state in ["loading", "playing", "over"] and current != null


func in_room() -> bool:
	return state != "idle"


func reason_text(r: String) -> String:
	return REASONS.get(r.trim_suffix(":wait"), REASONS.error)


# ---------------------------------------------------------------- joining and leaving
func join(p_kind: String) -> void:
	kind = p_kind
	var md: Dictionary = Match.MODES[kind]
	var opts := {"size": int(md.size), "mode": str(md.mode), "minutes": int(md.minutes), "again": true, "partyLobby": true}
	if int(md.teams) >= 2:
		opts.teams = int(md.teams)
	state = "joining"
	reason = ""
	closed = false
	lobby = {}
	_joined_kind = kind
	changed.emit()
	Arcade.mp_join(opts, func(ok, why, _d):
		if state != "joining" or _joined_kind != p_kind:
			return
		if ok:
			if state == "joining":
				state = "lobby"
			waiting_invite = false
			Arcade.track("online_" + kind)
		else:
			_join_failed(str(why))
		changed.emit())


## Opened from a friends' party invite: we don't know their mode yet, so try each in turn.
func join_party() -> void:
	party = true
	_party_tries = ["coop", "duos", "duel"]
	join(_party_tries.pop_front())


func _join_failed(why: String) -> void:
	if why.begins_with("different_mode") and not _party_tries.is_empty():
		join(_party_tries.pop_front())
		return
	if why.begins_with("started") and why.ends_with(":wait"):
		waiting_invite = true
		state = "lobby"
		reason = why
		_retry_t = 4.0
		return
	state = "idle"
	reason = why
	Arcade.log_line("join failed: " + why)


func leave() -> void:
	if state != "idle":
		Arcade.mp_leave()
	_reset()


func _reset() -> void:
	state = "idle"
	current = null
	lobby = {}
	start_ev = {}
	you = -1
	party = false
	waiting_invite = false
	again_open = false
	notes.clear()
	changed.emit()


func play_again() -> void:
	if again_open and not closed:
		Arcade.mp_again()
		current = null
		state = "lobby"
		changed.emit()
	else:
		var k := kind
		_reset()
		join(k)


# ---------------------------------------------------------------- lobby helpers
func lobby_players() -> Array:
	return lobby.get("players", []) if lobby.get("players", []) is Array else []


func is_lead() -> bool:
	return int(lobby.get("lead", -2)) == you


func friends_lobby() -> bool:
	return bool(lobby.get("party", false)) and bool(lobby.get("controlled", lobby.get("lobby", false)))


func starts_in_ms() -> int:
	if not lobby.has("startsIn"):
		return -1
	return maxi(0, int(lobby.startsIn) - (Time.get_ticks_msec() - lobby_at))


func ready_seats() -> Array:
	return lobby.get("ready", []) if lobby.get("ready", []) is Array else []


func lobby_settings() -> Dictionary:
	return lobby.get("settings", {}) if lobby.get("settings", {}) is Dictionary else {}


func pick_of(seat: int) -> String:
	var picks = lobby.get("picks", {})
	if picks is Dictionary and picks.has(str(seat)):
		var p = picks[str(seat)]
		if p is Dictionary:
			return str(p.get("hero", ""))
		return str(p)
	return ""


func pick_hero(hid: String) -> void:
	Arcade.mp_pick({"hero": hid})


func set_room(settings: Dictionary) -> void:
	if is_lead():
		Arcade.mp_settings(settings)


# ---------------------------------------------------------------- events
func _on_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	match t:
		"hello":
			you = int(ev.get("you", -1))
			if state == "joining":
				state = "lobby"
		"lobby":
			lobby = ev
			lobby_at = Time.get_ticks_msec()
			if ev.has("you"):
				you = int(ev.you)
			if state in ["joining", "idle"] and not closed:
				state = "lobby"
			if bool(ev.get("again", false)):
				again_open = true
		"settings":
			var s = ev.get("data", {})
			if s is Dictionary:
				lobby["settings"] = s
		"picked":
			if ev.has("takenBy"):
				pass
			else:
				var picks: Dictionary = lobby.get("picks", {}) if lobby.get("picks", {}) is Dictionary else {}
				picks[str(int(ev.get("from", -1)))] = ev.get("data")
				lobby["picks"] = picks
		"start":
			_on_start(ev)
		"message":
			if current != null:
				current.receive(int(ev.get("from", -1)), ev.get("data"))
		"left":
			var s2 := int(ev.get("s", -1))
			if current != null and state in ["loading", "playing"]:
				current.seat_left(s2)
				notes.append("%s left. A bot plays for them." % current.seat_name(s2))
		"joined":
			pass         # no drop-in: only lobbies see new players, through lobby events
		"host":
			pass         # bots run inside the shared simulation, so the host has nothing extra to do
		"over":
			again_open = bool(ev.get("again", false))
			if state in ["lobby", "joining"] and not again_open:
				# a friends lobby closed before it started
				reason = "lobby_gone"
				state = "idle"
		"closed":
			closed = true
			again_open = false
			if state in ["lobby", "joining"]:
				state = "idle"
				if reason == "":
					reason = "lobby_gone"
		"error":
			var why := str(ev.get("reason", "error"))
			if state in ["joining", "lobby"]:
				if why == "started":
					waiting_invite = true
					reason = why
					_retry_t = 4.0
				else:
					_join_failed(why)
	changed.emit()


func _on_start(ev: Dictionary) -> void:
	start_ev = ev
	you = int(ev.get("you", you))
	var raw: Array = ev.get("players", []) if ev.get("players", []) is Array else []
	var by_slot := {}
	for p in raw:
		if p is Dictionary:
			by_slot[int(p.get("slot", p.get("s", by_slot.size())))] = p
	var size := int(Match.MODES[kind].size)
	for k in by_slot:
		size = maxi(size, int(k) + 1)
	var players: Array = []
	for s in size:
		var p: Dictionary = by_slot.get(s, {"slot": s, "name": "Bot", "bot": true})
		players.append(p)
	var settings: Dictionary = ev.get("settings", {}) if ev.get("settings", {}) is Dictionary else {}
	if settings.has("kind") and Match.MODES.has(str(settings.kind)) and int(Match.MODES[str(settings.kind)].size) == size:
		kind = str(settings.kind)
	var seed_value := int(ev.get("seed", 1))
	var rot: Array = Match.ROTATION[kind]
	var map_id := str(settings.get("map", ""))
	if map_id == "" or not FileAccess.file_exists("res://data/map_%s.json" % map_id):
		map_id = str(rot[absi(seed_value) % rot.size()])
	var heroes_all: Dictionary = Defs.load_heroes().heroes
	var picks = ev.get("picks", {})
	var defaults := ["ugo", "mara", "kira", "tarek", "glitch", "nova"]
	var heroes: Array = []
	for s in size:
		var h := ""
		if picks is Dictionary and picks.has(str(s)):
			var pk = picks[str(s)]
			h = str(pk.get("hero", "")) if pk is Dictionary else str(pk)
		if not heroes_all.has(h):
			h = defaults[s % defaults.size()]
		heroes.append(h)
	current = Match.new()
	current.setup(kind, map_id, seed_value, players, heroes, you, settings)
	state = "loading"
	notes.clear()
	assisted = false
	Arcade.track("online_start_" + kind)
	# into the battle: the loading screen fetches the map and every hero on the field
	Progress.current_map = map_id
	Progress.open_map_select = false
	Packs.travel()


## Called by the battle scene once its first frame is drawn: this phone starts sending turns.
func battle_ready() -> void:
	if current != null and state == "loading":
		current.loaded = true
		state = "playing"
		changed.emit()


func queue(cmd: Array) -> void:
	if current != null and state == "playing":
		current.queue(cmd)


func finish() -> void:
	if state == "playing":
		state = "over"
		Arcade.mp_claim("result", {"w": current.winner_team, "t": current.turn})
		Arcade.track("online_" + ("win" if current.result == "won" else "end") + "_" + kind)
		changed.emit()


func _process(dt: float) -> void:
	if waiting_invite:
		_retry_t -= dt
		if _retry_t <= 0.0:
			_retry_t = 4.0
			var k := kind
			waiting_invite = false
			join(k)
	if current != null and state == "playing":
		var n := 0
		while n < 6:
			var msg = current.next_message()
			if msg == null:
				break
			Arcade.mp_send(msg)
			n += 1
