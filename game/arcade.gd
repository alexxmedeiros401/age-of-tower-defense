## The only line into the Homebrew Arcade app (window.homebrew), as an autoload.
## Everything is guarded: off the web, or on a page without window.homebrew, every call is a safe no-op and the
## game plays offline as before. A small JavaScript shim (installed once from SHIM below) wraps the bridge so that
## Godot only ever exchanges JSON strings with it: requests return an id, and their results, the app's pause/resume
## and every multiplayer event arrive through poll(), which this node drains each frame into signals.
extends Node

signal result(id: int, kind: String, ok: bool, reason: String, data)
signal app_pause
signal app_resume
signal mp_event(ev: Dictionary)
signal purchases_changed
signal webgl_lost
signal webgl_restored

var web := false
var present := false          # window.homebrew exists
var test_build := false
var tier := ""                # "high" | "medium" | "low" | "" (no tier from the app)
var player := {}              # {id, name} or {} when signed out
var fizz_icon := ""
var mp_available := false
var mp_party := false         # opened into a friends lobby: join straight away
var device_memory := 0.0
var device_cores := 0
var coarse_pointer := false
var owned: Array = []         # permanent purchase ids, asked from the app every start (never stored locally)
var _shim = null
var _callbacks := {}          # request id -> Callable(ok, reason, data)

const SHIM := """
(function(){
if (window.aotdArcade) return;
var q = [], rid = 0;
function hb(){ return window.homebrew; }
function push(o){ try { q.push(JSON.stringify(o)); } catch (e) {} }
function info(){
  var h = hb(), p = null, mp = h && h.multiplayer;
  try { if (h && h.player) p = { id: String(h.player.id || ''), name: String(h.player.displayName || h.player.username || '') }; } catch (e) {}
  var coarse = false; try { coarse = matchMedia('(pointer: coarse)').matches; } catch (e) {}
  return JSON.stringify({ present: !!h, test: !!(h && h.testBuild), tier: (h && h.graphicsTier) || '', player: p,
    ads: !!(h && h.adsAvailable), icon: (h && h.fizzIcon) || '', mp: !!(mp && mp.available), party: !!(mp && mp.party),
    mem: navigator.deviceMemory || 0, cores: navigator.hardwareConcurrency || 0, coarse: coarse });
}
function opts(a){ return a && a.id ? { id: a.id, permanent: true } : undefined; }
var A = {
  info: info,
  ads: function(){ var h = hb(); return !!(h && h.adsAvailable && h.watchAd); },
  poll: function(){ if (!q.length) return ''; var s = '[' + q.join(',') + ']'; q.length = 0; return s; },
  req: function(kind, json){
    var id = ++rid, a = {}; try { a = JSON.parse(json || '{}'); } catch (e) {}
    function done(r){ push({ t: 'result', id: id, kind: kind, ok: !!(r && r.ok), reason: String((r && r.reason) || ''), wait: !!(r && r.wait), data: r && r.data !== undefined ? r.data : null }); }
    try {
      var h = hb(), p = null;
      if (!h) throw 0;
      if (kind === 'spend') p = h.spendFizz(a.amount, a.name, opts(a));
      else if (kind === 'ad') p = h.watchAd(a.name, opts(a));
      else if (kind === 'purchases') p = Promise.resolve(h.purchases ? h.purchases() : []).then(function(l){ return { ok: true, data: Array.isArray(l) ? l : [] }; });
      else if (kind === 'join') p = h.multiplayer.join(a);
      else if (kind === 'counts') p = h.multiplayer.counts().then(function(r){ return { ok: !!r.ok, data: r }; });
      else throw 0;
      Promise.resolve(p).then(done, function(){ done({ ok: false, reason: 'error' }); });
    } catch (e) { setTimeout(function(){ done({ ok: false, reason: 'unavailable' }); }, 0); }
    return id;
  },
  fire: function(kind, json){
    var a = null; try { a = JSON.parse(json || 'null'); } catch (e) {}
    var h = hb(); if (!h) return false;
    try {
      var m = h.multiplayer;
      switch (kind) {
        case 'score': return h.submitScore && h.submitScore(a);
        case 'adShown': return h.adShown && h.adShown(a);
        case 'track': return h.track && h.track(a);
        case 'log': return h.log && h.log(a);
        case 'corner': return h.menu && h.menu.setCorner(a);
        case 'chat': return h.chat && h.chat.show(a);
        case 'send': return m.send(a.d, a.as);
        case 'claim': return m.claim(a.id, a.v, a.as);
        case 'pick': return m.pick(a.d, a.u ? { unique: a.u } : undefined);
        case 'leave': return m.leave();
        case 'again': return m.again();
        case 'ready': return m.ready(a !== false);
        case 'start': return m.start();
        case 'settings': return m.setSettings(a);
      }
    } catch (e) {}
    return false;
  }
};
function hook(){
  var h = hb(); if (!h || A._hooked) return; A._hooked = true;
  try { h.on('pause', function(){ push({ t: 'pause' }); }); h.on('resume', function(){ push({ t: 'resume' }); }); } catch (e) {}
  try { if (h.multiplayer && h.multiplayer.on) h.multiplayer.on(function(ev){ push({ t: 'mp', ev: ev }); }); } catch (e) {}
}
hook();
document.addEventListener('visibilitychange', function(){ push({ t: document.hidden ? 'hidden' : 'visible' }); });
try {
  var c = document.querySelector('canvas');
  if (c) { c.addEventListener('webglcontextlost', function(){ push({ t: 'lost' }); }); c.addEventListener('webglcontextrestored', function(){ push({ t: 'restored' }); }); }
} catch (e) {}
window.aotdArcade = A;
})();
"""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	web = OS.has_feature("web")
	if not web:
		return
	JavaScriptBridge.eval(SHIM, true)
	_shim = JavaScriptBridge.get_interface("aotdArcade")
	if _shim == null:
		return
	var info = JSON.parse_string(str(_shim.info()))
	if info is Dictionary:
		present = bool(info.present)
		test_build = bool(info.test)
		tier = str(info.tier)
		fizz_icon = str(info.icon)
		mp_available = bool(info.mp)
		mp_party = bool(info.party)
		device_memory = float(info.mem)
		device_cores = int(info.cores)
		coarse_pointer = bool(info.coarse)
		if info.player is Dictionary:
			player = info.player
	if present:
		refresh_purchases()


func _process(_dt: float) -> void:
	if _shim == null:
		return
	var raw := str(_shim.poll())
	if raw == "":
		return
	var list = JSON.parse_string(raw)
	if not (list is Array):
		return
	for m in list:
		if not (m is Dictionary):
			continue
		match str(m.get("t", "")):
			"result":
				var id := int(m.id)
				var data = m.get("data")
				if str(m.kind) == "purchases" and bool(m.ok) and data is Array:
					owned = data.map(func(x): return str(x))
					purchases_changed.emit()
				var reason := str(m.reason)
				if bool(m.get("wait", false)):
					reason += ":wait"
				if _callbacks.has(id):
					var cb: Callable = _callbacks[id]
					_callbacks.erase(id)
					if cb.is_valid():
						cb.call(bool(m.ok), reason, data)
				result.emit(id, str(m.kind), bool(m.ok), reason, data)
			"pause", "hidden":
				app_pause.emit()
			"resume":
				app_resume.emit()
			"visible":
				pass        # the player resumes from the pause menu themselves
			"mp":
				if m.get("ev") is Dictionary:
					mp_event.emit(m.ev)
			"lost":
				webgl_lost.emit()
			"restored":
				webgl_restored.emit()


func _req(kind: String, args, cb: Callable = Callable()) -> int:
	if _shim == null:
		if cb.is_valid():
			cb.call_deferred(false, "unavailable", null)
		return -1
	var id := int(_shim.req(kind, JSON.stringify(args)))
	if cb.is_valid():
		_callbacks[id] = cb
	return id


func _call(kind: String, args = null) -> void:
	if _shim != null:
		_shim.fire(kind, JSON.stringify(args))


# ---------------------------------------------------------------- account, scores, analytics
func signed_in() -> bool:
	return not player.is_empty()


func player_name() -> String:
	return str(player.get("name", "You"))


## Leaderboard. The app accepts one score a second; callers submit once per finished run.
func submit_score(n: int) -> void:
	_call("score", n)


func track(event_name: String) -> void:
	_call("track", event_name.to_lower().left(32))


func log_line(text: String) -> void:
	_call("log", text.left(200))


func set_menu_corner(corner: String) -> void:
	_call("corner", corner)


func chat_line(text: String) -> void:
	_call("chat", text.left(120))


# ---------------------------------------------------------------- Fizz and reward ads
func store_available() -> bool:
	return present


func ads_available() -> bool:
	return _shim != null and bool(_shim.ads())


func ad_shown(item_name: String) -> void:
	_call("adShown", item_name)


func owns(id: String) -> bool:
	return id in owned


func refresh_purchases() -> void:
	_req("purchases", {})


## cb(ok: bool, reason: String, data). Permanent items pass an id; one-time items pass "".
func spend_fizz(amount: int, item_name: String, id: String, cb: Callable) -> void:
	var a := {"amount": amount, "name": item_name}
	if id != "":
		a.id = id
	_req("spend", a, func(ok, reason, data):
		if ok and id != "" and not (id in owned):
			owned.append(id)
			purchases_changed.emit()
		cb.call(ok, reason, data)
		if ok and id != "":
			refresh_purchases())


## A reward ad worth 150 Fizz for the named item. Same id rules as spend_fizz.
func watch_ad(item_name: String, id: String, cb: Callable) -> void:
	var a := {"name": item_name}
	if id != "":
		a.id = id
	_req("ad", a, func(ok, reason, data):
		if ok and id != "" and not (id in owned):
			owned.append(id)
			purchases_changed.emit()
		cb.call(ok, reason, data))


# ---------------------------------------------------------------- multiplayer
## cb(ok, reason, data). Reason may end in ":wait" when the app kept a friends invite (retry later).
func mp_join(opts: Dictionary, cb: Callable) -> void:
	_req("join", opts, cb)


func mp_counts(cb: Callable) -> void:
	_req("counts", {}, cb)


func mp_send(data, as_seat := -1) -> void:
	var a := {"d": data}
	if as_seat >= 0:
		a["as"] = as_seat
	_call("send", a)


func mp_claim(id: String, value = null, as_seat := -1) -> void:
	var a := {"id": id}
	if value != null:
		a.v = value
	if as_seat >= 0:
		a["as"] = as_seat
	_call("claim", a)


func mp_pick(data, unique := "") -> void:
	var a := {"d": data}
	if unique != "":
		a.u = unique
	_call("pick", a)


func mp_leave() -> void:
	_call("leave")


func mp_again() -> void:
	_call("again")


func mp_ready(on := true) -> void:
	_call("ready", on)


func mp_start() -> void:
	_call("start")


func mp_settings(data: Dictionary) -> void:
	_call("settings", data)


# ---------------------------------------------------------------- graphics
## Auto graphics level in the game's own numbering (0 High, 1 Medium, 2 Low): the app's tier first, then the
## browser's hints, then Medium. Off the web this returns -1 so the game keeps its native GPU heuristic.
func auto_level() -> int:
	match tier:
		"high":
			return 0
		"medium":
			return 1
		"low":
			return 2
	if not web:
		return -1
	if (device_memory > 0.0 and device_memory <= 3.0) or (device_cores > 0 and device_cores <= 4):
		return 2
	if device_memory >= 8.0 and device_cores >= 8:
		return 0
	return 1
