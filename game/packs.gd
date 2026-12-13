## Autoload: fetches and mounts the art packs a map needs, on builds that ship their art as packs.
##
## The web build for Homebrew Arcade keeps only the core (code, data, UI, sounds) in its start chunk. The art
## sits beside the game as packs/<age>/<pack>.pck (tools/web/build_web.py makes them; packs/index.json lists
## them and says which a map needs). Before a map loads, game/loading.gd asks this node for that map's packs:
## each is fetched from the game's own folder by relative URL, saved, and mounted with
## ProjectSettings.load_resource_pack(). Packs of ages the player has left are dropped again, so the browser
## holds about what is on screen and not the whole game.
##
## Windows and Android ship everything in one piece: there `split` is false and every call here passes
## straight through.
extends Node

signal pack_done(id: String, ok: bool)

const LOADING_SCENE := "res://game/loading.tscn"
const MAX_AT_ONCE := 3
const TRIES := 3
const STALL_MS := 15000

var split := false            # this build keeps its art in packs (the web presets' custom feature "packs")
var booted := false
var error := ""               # why the last fetch failed, in words for the player
var index := {}               # packs/index.json
var mounted := {}             # pack id -> true: its file is here and its paths are registered
var _base := ""               # web: the URL of the game's folder. Test runs (--packs=DIR): that folder
var _local := false           # packs are read straight from a folder on disk (test runs)
var _store := ""              # where fetched packs are kept
var _jobs := {}               # pack id -> a fetch in flight (see _start)
var _queue: Array = []
var _failed := {}
var _registered := {}
var _required: Array = []
var _preview_users := {}
var _recent := ""


func _ready() -> void:
	split = OS.has_feature("packs")
	set_process(false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--packs="):                 # test runs on a PC: read the packs from this folder
			split = true
			_local = true
			_base = a.trim_prefix("--packs=").trim_suffix("/") + "/"


## Everything the game needs to load `map_id` with `hero_id` on the field.
func for_map(map_id: String, hero_id: String) -> Array:
	var out: Array = (index.get("maps", {}).get(map_id, []) as Array).duplicate()
	if index.get("packs", {}).has("hero_" + hero_id):
		out.append("hero_" + hero_id)
	# an online match: every hero on the field
	var net = get_node_or_null("/root/Net")
	if net != null and net.current != null and str(net.current.map_id) == map_id:
		for h in net.current.heroes:
			var pid := "hero_" + str(h)
			if index.get("packs", {}).has(pid) and not (pid in out):
				out.append(pid)
	return out


## The pack that holds a model, ground or music file ("" when it's in the core, or nothing is split).
func pack_of(path: String) -> String:
	return str(index.get("roots", {}).get(path, "")) if split else ""


## Can `path` be loaded right now?
func has(path: String) -> bool:
	var id := pack_of(path)
	return ResourceLoader.exists(path) if id == "" else mounted.has(id)


## The map the game scene will show next (game.gd picks it the same way): the one about to be played, else
## the newest map the player has unlocked (the Home screen's backdrop).
func target_map() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			return a.trim_prefix("--map=")
	if Progress.current_map != "":
		return Progress.current_map
	var best := "mammoth_valley"
	for m in Defs.map_list():
		if Progress.is_unlocked(str(m.id)):
			best = str(m.id)
	return best


func target_hero() -> String:
	var heroes: Dictionary = Defs.load_heroes().heroes
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hero=") and heroes.has(a.trim_prefix("--hero=")):
			return a.trim_prefix("--hero=")
	var hid := Progress.hero()
	if not heroes.has(hid) or not Progress.hero_unlocked(heroes[hid]):
		hid = "ugo"
	return hid


## On split builds the illustrated Home screen and all map cards live in
## the core. Only gameplay and automated battle captures need a world.
func home_only() -> bool:
	if not split or not Progress.current_map.is_empty():
		return false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map=") or arg.begins_with("--shoot") or arg in ["--demo", "--autowin"]:
			return false
	var mid := target_map()
	for meta in Defs.map_list():
		if meta.id == mid:
			return has("res://assets/ui/titles/%s.webp" % str(meta.era).to_snake_case())
	return false


## Use in place of get_tree().reload_current_scene(): goes through the loading screen when art may be missing.
func travel() -> void:
	if split:
		get_tree().change_scene_to_file(LOADING_SCENE)
	else:
		get_tree().reload_current_scene()


## The manifest comes from the same immutable build as the core. Reject a
## mismatched file set before using its paths, sizes or resource identifiers.
func _parse_index(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var doc: Dictionary = json.data
	if doc.get("version") != ProjectSettings.get_setting("application/config/version"):
		return {}
	for field in ["packs", "maps", "roots", "uids"]:
		if not doc.get(field) is Dictionary:
			return {}
	if doc.packs.is_empty() or doc.maps.is_empty():
		return {}
	for id in doc.packs:
		var pack = doc.packs[id]
		if not id.is_valid_ascii_identifier() or not pack is Dictionary:
			return {}
		var path = pack.get("file")
		var size = pack.get("bytes")
		var sha = pack.get("sha")
		if not path is String or not path.get_base_dir().is_valid_ascii_identifier() or path.get_file() != id + ".pck" or path != path.get_base_dir() + "/" + id + ".pck":
			return {}
		if not (size is int or size is float) or size <= 0 or size > 64 * 1024 * 1024 or size != int(size):
			return {}
		if not sha is String or sha.length() not in [16, 64] or not sha.is_valid_hex_number(false) or sha[0] in ["-", "+"] or sha != sha.to_lower():
			return {}
	for deps in doc.maps.values():
		if not deps is Array or deps.is_empty():
			return {}
		for id in deps:
			if not id is String or not doc.packs.has(id):
				return {}
	for id in doc.roots.values():
		if not id is String or not doc.packs.has(id):
			return {}
	for id in doc.uids:
		if not doc.packs.has(id) or not doc.uids[id] is Dictionary:
			return {}
		for uid in doc.uids[id].values():
			if not uid is String or not uid.is_valid_int():
				return {}
	return doc


func _fetch_index() -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	req.body_size_limit = 2 * 1024 * 1024
	add_child(req)
	var result := {}
	for i in TRIES:
		if i > 0:
			await get_tree().create_timer(0.6 * i).timeout
		if req.request(_base + "index.json") != OK:
			continue
		var res: Array = await req.request_completed
		if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
			result = _parse_index((res[3] as PackedByteArray).get_string_from_utf8())
			if not result.is_empty():
				break
	req.queue_free()
	return result


func boot() -> bool:
	if booted or not split:
		return true
	if _local:
		index = _parse_index(FileAccess.get_file_as_string(_base + "index.json"))
		_store = _base
	else:
		_base = str(JavaScriptBridge.eval("new URL('packs/', document.baseURI).href", true)) if OS.has_feature("web") else ""
		if not (_base.begins_with("https://") or _base.begins_with("http://")):
			error = "Couldn't locate the game files. Reopen the game in the Arcade."
			return false
		_store = _pick_store()
		if _store.is_empty():
			error = "Can't save game files. Free some space and try again."
			return false
		index = await _fetch_index()
	if index.is_empty():
		error = "Couldn't load the game file list. Check your connection and try again."
		return false
	booted = true
	error = ""
	return true


## A folder for fetched packs that the browser doesn't also write to disk. user:// would work, but on the web
## it is mirrored into the browser's database: every pack would be stored a second time (the arcade already
## keeps the installed game) and read back into memory on the next start. Falls back to user:// if needed.
func _pick_store() -> String:
	for dir in ["/tmp/aotd_packs/", "user://packs/"]:
		if DirAccess.make_dir_recursive_absolute(dir) == OK or DirAccess.dir_exists_absolute(dir):
			var probe := FileAccess.open(dir + ".probe", FileAccess.WRITE)
			if probe != null:
				probe.close()
				DirAccess.remove_absolute(dir + ".probe")
				if dir.begins_with("user://"):
					_sweep(dir)
				return dir
	return ""


## Packs left in user:// by an earlier session would be loaded into memory at every start: remove them.
func _sweep(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".pck"):
			DirAccess.remove_absolute(dir + f)


func missing(ids: Array) -> Array:
	return ids.filter(func(id): return not mounted.has(id)) if split else []


## [bytes here, bytes in all] for these packs, for the loading bar.
func progress(ids: Array) -> Array:
	var done := 0
	var total := 0
	for id in ids:
		var size := int(index.packs.get(id, {}).get("bytes", 0))
		total += size
		if mounted.has(id):
			done += size
		elif _jobs.has(id):
			done += mini(size, int(_jobs[id].done))
	return [done, total]


## Fetches and mounts every pack in `ids` that isn't here yet. True when all of them are usable.
func ensure(ids: Array) -> bool:
	if not split:
		return true
	if not await boot():
		return false
	var waiting := missing(ids)
	for id in waiting:
		if not index.packs.has(id):
			error = "The game's file list doesn't know the pack \"%s\"." % id
			return false
	for id in waiting:
		_failed.erase(id)
		if not _jobs.has(id) and not _queued(id):
			_queue.append([id, 1, 0])
	_pump()
	while true:
		var left := false
		for id in waiting:
			if _failed.has(id):
				return false
			if not mounted.has(id):
				left = true
		if not left:
			return true
		await pack_done
	return false


## The current battlefield always owns its packs. Detail views borrow other
## packs only while visible. Keep the last completed preview for a quick reopen.
func watch_preview(id: String, viewer: Node) -> void:
	if not split or _local or id.is_empty() or id in _required:
		return
	_preview_users[id] = int(_preview_users.get(id, 0)) + 1
	viewer.tree_exiting.connect(_end_preview.bind(id), CONNECT_ONE_SHOT)


func _end_preview(id: String) -> void:
	if not _preview_users.has(id):
		return
	_preview_users[id] -= 1
	if _preview_users[id] > 0:
		return
	_preview_users.erase(id)
	if id in _required:
		return
	if mounted.has(id):
		if _recent != "" and _recent != id and not _preview_users.has(_recent) and _recent not in _required:
			_drop(_recent)
		_recent = id
	else:
		_cancel(id)
		_pump()


func _drop(id: String) -> void:
	if mounted.has(id):
		if DirAccess.remove_absolute(_store + id + ".pck") == OK or not FileAccess.file_exists(_store + id + ".pck"):
			mounted.erase(id)


func _cancel(id: String) -> void:
	if _jobs.has(id):
		_close_job(id)
		DirAccess.remove_absolute(_store + id + ".pck")
	elif _queued(id):
		for i in range(_queue.size() - 1, -1, -1):
			if _queue[i][0] == id:
				_queue.remove_at(i)
	else:
		return
	_failed[id] = true
	pack_done.emit(id, false)


func release_except(keep: Array) -> void:
	if not split or _local:
		return
	_required = keep.duplicate()
	_recent = ""
	_preview_users.clear()
	var pending := _jobs.keys()
	for q in _queue:
		pending.append(q[0])
	for id in pending:
		if id not in keep:
			_cancel(id)
	for id in mounted.keys():
		if id not in keep:
			_drop(id)
	_pump()


func _queued(id: String) -> bool:
	return _queue.any(func(q): return str(q[0]) == id)


# Only start retries whose backoff has expired. A different pack finishing
# must not accidentally bypass the delay or strand a queued transfer.
func _pump() -> void:
	while _jobs.size() < MAX_AT_ONCE and not _queue.is_empty():
		var now := Time.get_ticks_msec()
		var pos := _queue.find_custom(func(q): return q[2] <= now)
		if pos < 0:
			break
		var q: Array = _queue.pop_at(pos)
		_start(str(q[0]), int(q[1]))
	set_process(not _jobs.is_empty() or not _queue.is_empty())


func _start(id: String, attempt: int) -> void:
	if _local:
		if not _mount(id, _base + str(index.packs[id].file)):
			_fail_pack(id, "invalid pack")
		return
	# HTTPClient, read a piece at a time straight into the file. (HTTPRequest.download_file can't be used:
	# on the web Godot never learns the body's length, takes the download for unfinished and deletes the file.)
	var url := _split_url(_base + str(index.packs[id].file))
	var client := HTTPClient.new()
	client.read_chunk_size = 1 << 18
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	var job := {"hash": hash, "active": Time.get_ticks_msec(), "client": client, "try": attempt, "done": 0, "state": "connect", "file": null,
		"path": _store + id + ".pck", "url": str(url.path)}
	_jobs[id] = job
	if client.connect_to_host(str(url.host), int(url.port), TLSOptions.client() if url.tls else null) != OK:
		_fetched(id, false, "no connection")


## "https://host:8443/a/b.pck" -> {tls, host, port, path}
func _split_url(u: String) -> Dictionary:
	var tls := u.begins_with("https://")
	var rest := u.get_slice("://", 1)
	var cut := rest.find("/")
	var host := rest.substr(0, cut) if cut >= 0 else rest
	var port := -1
	if ":" in host:
		port = int(host.get_slice(":", 1))
		host = host.get_slice(":", 0)
	return {"tls": tls, "host": host, "port": port, "path": rest.substr(cut) if cut >= 0 else "/"}


func _process(_dt: float) -> void:
	if not _queue.is_empty():
		_pump()
	var until := Time.get_ticks_msec() + 5
	for id in _jobs.keys():
		if not _jobs.has(id):
			continue
		var job: Dictionary = _jobs[id]
		var client: HTTPClient = job.client
		# Check for actual data first after a background tab resumes.
		while _jobs.get(id) == job:
			client.poll()
			var st := client.get_status()
			if st == HTTPClient.STATUS_CONNECTED and job.state == "connect":
				if client.request(HTTPClient.METHOD_GET, str(job.url), PackedStringArray()) != OK:
					_fetched(id, false, "request refused")
					break
				job.state = "sent"
				job.active = Time.get_ticks_msec()
			elif st == HTTPClient.STATUS_BODY:
				if job.state != "body":
					if client.get_response_code() != 200:
						_fetched(id, false, "HTTP %d" % client.get_response_code())
						break
					job.file = FileAccess.open(str(job.path), FileAccess.WRITE)
					# Preallocate once, especially on WebAssembly where growth overallocates.
					if job.file == null or job.file.resize(int(index.packs[id].bytes)) != OK:
						_fetched(id, false, "storage")
						break
					job.state = "body"
				var chunk := client.read_response_body_chunk()
				if not chunk.is_empty():
					if job.done + chunk.size() > int(index.packs[id].bytes):
						_fetched(id, false, "oversized file")
						break
					if not job.file.store_buffer(chunk) or job.file.get_error() != OK:
						_fetched(id, false, "storage")
						break
					job.hash.update(chunk)
					job.done += chunk.size()
					job.active = Time.get_ticks_msec()
					# With Connection: close the next poll can report an error even
					# after the final byte. Honor the end of the body before polling.
					if client.get_status() in [HTTPClient.STATUS_CONNECTED, HTTPClient.STATUS_DISCONNECTED]:
						_fetched(id, true, "")
						break
					if Time.get_ticks_msec() < until:
						continue
			elif st == HTTPClient.STATUS_CONNECTED or st == HTTPClient.STATUS_DISCONNECTED:
				if job.state == "body":
					_fetched(id, true, "")
				elif job.state == "sent" and st == HTTPClient.STATUS_CONNECTED and client.has_response():
					_fetched(id, false, "HTTP %d" % client.get_response_code())
				elif st == HTTPClient.STATUS_DISCONNECTED:
					_fetched(id, false, "connection lost")
			elif st in [HTTPClient.STATUS_CANT_RESOLVE, HTTPClient.STATUS_CANT_CONNECT, HTTPClient.STATUS_CONNECTION_ERROR,
					HTTPClient.STATUS_TLS_HANDSHAKE_ERROR]:
				_fetched(id, job.state == "body" and job.done == int(index.packs[id].bytes), "connection error")
			if _jobs.get(id) == job and Time.get_ticks_msec() - int(job.active) >= STALL_MS:
				_fetched(id, false, "timed out")
			break


func _close_job(id: String) -> Dictionary:
	var job: Dictionary = _jobs[id]
	_jobs.erase(id)
	if job.file != null:
		(job.file as FileAccess).close()
	(job.client as HTTPClient).close()
	return job


func _fetched(id: String, ok: bool, why: String) -> void:
	var job := _close_job(id)
	var want := int(index.packs[id].bytes)
	if ok and int(job.done) != want:
		ok = false
		why = "%d of %d bytes" % [int(job.done), want]
	if ok and not job.hash.finish().hex_encode().begins_with(index.packs[id].sha):
		ok = false
		why = "checksum mismatch"
	if ok and not _mount(id, str(job.path)):
		ok = false
		why = "invalid pack"
	if not ok:
		DirAccess.remove_absolute(str(job.path))
		if int(job["try"]) < TRIES and why != "storage":
			_queue.append([id, int(job["try"]) + 1, Time.get_ticks_msec() + 800 * int(job["try"])])
		else:
			_fail_pack(id, why)
	_pump()


func _fail_pack(id: String, why: String) -> void:
	var name := id.replace("_", " ")
	if why == "storage":
		error = "Couldn't save %s. Free some space and try again." % name
	else:
		error = "Couldn't load %s (%s). Try again." % [name, why]
	push_warning("Packs: %s failed: %s" % [id, why])
	_failed[id] = true
	pack_done.emit(id, false)


func _mount(id: String, path: String) -> bool:
	# replace_files off: every pack also carries Godot's own boilerplate (project.binary, the autoload script);
	# the core's copies must stay in charge.
	if not ProjectSettings.load_resource_pack(path, false):
		return false
	if not _registered.has(id):
		_registered[id] = true
		var uids: Dictionary = index.get("uids", {}).get(id, {})
		for res in uids:            # so a model finds its textures by id, as it does in a one-piece build
			var uid := str(uids[res]).to_int()
			if not ResourceUID.has_id(uid):
				ResourceUID.add_id(uid, str(res))
	mounted[id] = true
	pack_done.emit(id, true)
	return true
