## Autoload: Homebrew Arcade. Fizz purchases through the arcade's bridge (window.homebrew), what each one gives, and
## which ones this player already owns. Outside the arcade (Windows, Android, a plain web page) `on` is false and the
## game shows no Fizz anywhere.
##
## What is sold (prices in Fizz; 1,000 Fizz is about $1):
##   Second Wind      150    once per match: the base stands again and the lost wave starts over      (one-time)
##   Age Kit          300    once per age: that age's Scrap for its first two tower unlocks           (kit_<age>)
##   A hero           220 to 1,030: three quarters of its Time Shard price. The hero, for good        (hero_<id>)
##   Time Shards      100 / 450 / 2,000 for 100 / 500 / 2,500                                         (one-time)
##   Supporter Pack   1,500  once: Mara Stonecaller, 1,000 Time Shards and the Supporter mark         (supporter)
## Permanent items carry an id; the arcade remembers them, so they come back on a new device (see restore).
## Nothing here changes damage, lives or score, and nothing is random.
##
## Test runs:  --fake-arcade            every purchase goes through after a moment (no browser needed)
##             --fake-arcade=<reason>   every purchase fails with insufficient | cancelled | error
extends Node

const SECOND_WIND_FIZZ := 150
const SECOND_WIND_LIVES := 50
const KIT_FIZZ := 300
const SUPPORTER_FIZZ := 1500
const SUPPORTER_SHARDS := 1000
const SUPPORTER_HERO := "mara"
const SHARD_PACKS := [
	{"fizz": 100, "shards": 100, "name": "Pouch of Time Shards"},
	{"fizz": 450, "shards": 500, "name": "Sack of Time Shards"},
	{"fizz": 2000, "shards": 2500, "name": "Vault of Time Shards"},
]
# A hero's Fizz price is this share of its Time Shard price, rounded down to a ten. It has to stay under the cheapest
# Fizz per Time Shard in SHARD_PACKS (the Vault: 0.8), so buying a hero directly always beats buying the shards for it.
const HERO_FIZZ_PER_SHARD := 0.75

signal _done(token: int, result: Dictionary)

var on := false                 # running inside Homebrew Arcade (or a fake one, for tests)
var test_build := false         # an arcade test build: Fizz spends succeed without charging
var _fake := ""                 # "" = the real bridge; else "ok" or the reason every purchase fails with
var _cb                         # the JavaScript callback the bridge answers through (kept so it isn't collected)
var _seq := 0
var _owned: Array = []          # permanent items this player owns: the arcade's list, plus what was bought since


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--fake-arcade"):
			_fake = str(a).trim_prefix("--fake-arcade").trim_prefix("=")
			if _fake == "":
				_fake = "ok"
			on = true
			test_build = true
	if _fake == "" and OS.has_feature("web"):
		on = bool(JavaScriptBridge.eval("!!(window.homebrew && typeof window.homebrew.spendFizz === 'function')", true))
		if on:
			test_build = bool(JavaScriptBridge.eval("!!window.homebrew.testBuild", true))
			_cb = JavaScriptBridge.create_callback(_on_js)
			JavaScriptBridge.get_interface("window").aotdFizzDone = _cb
	if on:
		_owned = purchases()
		restore()


## The arcade's own Fizz flask picture when it hands one over (window.homebrew.fizzIcon, as an image data: address);
## null otherwise, and the game draws its own small green flask.
var _icon_tex: Texture2D
var _icon_asked := false

func icon() -> Texture2D:
	if _icon_asked or _fake != "" or not on:
		return _icon_tex
	_icon_asked = true
	var s := str(JavaScriptBridge.eval("(function(){try{var v=window.homebrew.fizzIcon;return typeof v==='string'?v:'';}catch(e){return '';}})()", true))
	var comma := s.find(";base64,")
	if not s.begins_with("data:image/") or comma < 0:
		return null
	var kind := s.substr(11, comma - 11)
	var raw := Marshalls.base64_to_raw(s.substr(comma + 8))
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	match kind:
		"png": err = img.load_png_from_buffer(raw)
		"jpeg", "jpg": err = img.load_jpg_from_buffer(raw)
		"webp": err = img.load_webp_from_buffer(raw)
		"svg+xml": err = img.load_svg_from_buffer(raw, 4.0)
	if err == OK and not img.is_empty():
		_icon_tex = ImageTexture.create_from_image(img)
	return _icon_tex


# ---------------------------------------------------------------- the bridge
func _on_js(args: Array) -> void:
	var r = JSON.parse_string(str(args[1])) if args.size() > 1 else null
	_done.emit(int(args[0]) if args.size() > 0 else 0, r if r is Dictionary else {"ok": false, "reason": "error"})


## Asks the arcade to take `amount` Fizz for `item`. The app asks the player to confirm. With `id` the item is
## permanent and sells once. Returns {ok} or {ok: false, reason: cancelled | insufficient | owned | error}.
func spend(amount: int, item: String, id := "") -> Dictionary:
	if not on or amount < 1:
		return {"ok": false, "reason": "error"}
	var res: Dictionary = await _ask(amount, item, id)
	if id != "" and (bool(res.get("ok", false)) or str(res.get("reason", "")) == "owned") and not id in _owned:
		_owned.append(id)
	return res


func _ask(amount: int, item: String, id: String) -> Dictionary:
	if _fake != "":
		await get_tree().create_timer(0.3).timeout
		return {"ok": true} if _fake == "ok" else {"ok": false, "reason": _fake}
	_seq += 1
	var token := _seq
	var opts := ("{id:%s,permanent:true}" % JSON.stringify(id)) if id != "" else "undefined"
	var fail := "window.aotdFizzDone(t,JSON.stringify({ok:false,reason:'error'}));"
	JavaScriptBridge.eval("(function(){var t=%d;try{window.homebrew.spendFizz(%d,%s,%s).then(function(r){window.aotdFizzDone(t,JSON.stringify(r||{}));},function(){%s});}catch(e){%s}})();"
		% [token, amount, JSON.stringify(item), opts, fail, fail], true)
	while true:
		var res: Array = await _done
		if int(res[0]) == token:
			return res[1]
	return {"ok": false, "reason": "error"}


## Does the player own this permanent item? The arcade's own record decides, never the save.
func owns(id: String) -> bool:
	return id in _owned


## Ids of the permanent items the arcade says this player owns in this game.
func purchases() -> Array:
	if _fake != "" or not on:
		return []
	var parsed = JSON.parse_string(str(JavaScriptBridge.eval("(function(){try{return JSON.stringify(window.homebrew.purchases());}catch(e){return '[]';}})()", true)))
	return parsed if parsed is Array else []


# ---------------------------------------------------------------- what things cost and give
func _eras() -> Array:
	var out := []
	for m in Defs.map_list():
		if not str(m.era) in out:
			out.append(str(m.era))
	return out


## "The Data Center" -> "data_center", "Stone Age" -> "stone": the part of an item id that names an age.
func era_slug(era: String) -> String:
	return era.to_lower().trim_prefix("the ").trim_suffix(" age").strip_edges().replace(" ", "_")


func kit_id(era: String) -> String:
	return "kit_" + era_slug(era)


## An Age Kit's Scrap: what that age's first two tower unlocks cost.
func kit_scrap() -> int:
	var w: Dictionary = Progress.workshop
	var total := 0
	var n := 0
	for i in range(int(w.free), (w.order as Array).size()):
		if n < 2:
			total += int(w.cost.get(str(w.order[i]), 0))
			n += 1
	return total


func kit_owned(era: String) -> bool:
	return owns(kit_id(era))


func hero_id(hid: String) -> String:
	return "hero_" + hid


func hero_fizz(hero_def: Dictionary, heroes: Dictionary) -> int:
	return maxi(10, int(floor(Progress.hero_cost(hero_def, heroes) * HERO_FIZZ_PER_SHARD / 10.0)) * 10)


func supporter() -> bool:
	return owns("supporter")


## Permanent items already handed over on this save, so a purchase is never given twice. (Not a record of what is
## owned: that is owns(), from the arcade.)
func applied() -> Array:
	return Progress.data.get("fizz_applied", [])


## Hands over what a permanent item gives. Safe to call again: the second time does nothing.
func grant(id: String) -> void:
	if id in applied():
		return
	var d: Dictionary = Progress.data
	if not d.has("owned_heroes"):
		d.owned_heroes = []
	if id.begins_with("hero_"):
		var hid := id.trim_prefix("hero_")
		if not hid in d.owned_heroes:
			(d.owned_heroes as Array).append(hid)
	elif id.begins_with("kit_"):
		for era in _eras():
			if kit_id(era) == id:
				if not d.has("scrap"):
					d.scrap = {}
				d.scrap[era] = Progress.scrap(era) + kit_scrap()
	elif id == "supporter":
		var extra := 0
		if Progress.hero_owned(SUPPORTER_HERO):
			extra = int(Progress.workshop.shards.hero_cost.base) + int(Progress.workshop.shards.hero_cost.second)   # already has Mara: her price in Time Shards instead
		else:
			(d.owned_heroes as Array).append(SUPPORTER_HERO)
		d.shards = Progress.shards() + SUPPORTER_SHARDS + extra
	else:
		return
	if not d.has("fizz_applied"):
		d.fizz_applied = []
	(d.fizz_applied as Array).append(id)
	Progress.save()


## A new device, a lost save or a wiped one: give back every permanent item the arcade remembers.
func restore() -> void:
	for id in _owned:
		grant(str(id))


## A new timeline empties every age's Scrap and tower unlocks. An Age Kit is bought once and kept: its Scrap comes back.
func regrant_kits() -> void:
	var d: Dictionary = Progress.data
	for era in _eras():
		if kit_owned(era):
			if not d.has("scrap"):
				d.scrap = {}
			d.scrap[era] = Progress.scrap(era) + kit_scrap()
