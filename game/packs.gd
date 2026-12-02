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


## Use in place of get_tree().reload_current_scene(): goes through the loading screen when art may be missing.
func travel() -> void:
	if split:
		get_tree().change_scene_to_file(LOADING_SCENE)
	else:
		get_tree().reload_current_scene()


## Reads packs/index.json once. False when it can't be had (no connection): the loading screen offers a retry.
func boot() -> bool:
	if booted or not split:
		return true
	var text := ""
	if _local:
		text = FileAccess.get_file_as_string(_base + "index.json")
		_store = _base
	else:
		_base = str(JavaScriptBridge.eval("new URL('packs/', document.baseURI).href", true)) if OS.has_feature("web") else ""
		if _base == "":
			error = "This build keeps its art in packs, and there is nowhere to fetch them from."
			return false
		_store = _pick_store()
		var req := HTTPRequest.new()
		add_child(req)
		for i in TRIES:
			if req.request(_base + "index.json") == OK:
				var res: Array = await req.request_completed
				if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
					text = (res[3] as PackedByteArray).get_string_from_utf8()
					break
			await get_tree().create_timer(0.6 * (i + 1)).timeout
		req.queue_free()
	var parsed = JSON.parse_string(text) if text != "" else null
	if not (parsed is Dictionary) or not parsed.has("packs"):
		error = "Couldn't reach the game's files. Check your connection."
		return false
	index = parsed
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
	return "user://"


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
		_failed.erase(id)
		if not index.packs.has(id):
			error = "The game's file list doesn't know the pack \"%s\"." % id
			return false
		if not _jobs.has(id) and not _queued(id):
			_queue.append([id, 1])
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


## Drops every mounted pack not in `keep`: its file is deleted, which is what gives the memory back. Godot has
## no call to unmount a pack; its file list stays known, so mounting the same pack again later just works.
func release_except(keep: Array) -> void:
	if not split or _local:
		return
	for id in mounted.keys():
		if not id in keep:
			DirAccess.remove_absolute(_store + str(id) + ".pck")
			mounted.erase(id)


func _queued(id: String) -> bool:
	return _queue.any(func(q): return str(q[0]) == id)


func _pump() -> void:
	while _jobs.size() < MAX_AT_ONCE and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		_start(str(q[0]), int(q[1]))


func _start(id: String, attempt: int) -> void:
	if _local:
		_mount(id, _base + str(index.packs[id].file))
		return
	# HTTPClient, read a piece at a time straight into the file. (HTTPRequest.download_file can't be used:
	# on the web Godot never learns the body's length, takes the download for unfinished and deletes the file.)
	var url := _split_url(_base + str(index.packs[id].file))
	var client := HTTPClient.new()
	client.read_chunk_size = 1 << 18
	var job := {"client": client, "try": attempt, "done": 0, "state": "connect", "file": null,
		"path": _store + id + ".pck", "url": str(url.path)}
	_jobs[id] = job
	if client.connect_to_host(str(url.host), int(url.port), TLSOptions.client() if url.tls else null) != OK:
		_fetched(id, false, "no connection")
	set_process(true)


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
	if _jobs.is_empty():
		set_process(false)
		return
	var until := Time.get_ticks_msec() + 10          # a few milliseconds of reading per frame keeps the bar moving
	for id in _jobs.keys():
		var job: Dictionary = _jobs[id]
		var client: HTTPClient = job.client
		while _jobs.has(id):
			client.poll()
			var st := client.get_status()
			if st == HTTPClient.STATUS_CONNECTED and job.state == "connect":
				if client.request(HTTPClient.METHOD_GET, str(job.url), PackedStringArray()) != OK:
					_fetched(id, false, "request refused")
				job.state = "sent"
			elif st == HTTPClient.STATUS_BODY:
				if job.state != "body":
					if client.get_response_code() != 200:
						_fetched(id, false, "HTTP %d" % client.get_response_code())
						break
					job.file = FileAccess.open(str(job.path), FileAccess.WRITE)
					if job.file == null:
						_fetched(id, false, "can't save the file")
						break
					# full size up front: in the browser a file that grows as it's written is over-allocated
					(job.file as FileAccess).resize(int(index.packs[id].bytes))
					job.state = "body"
				var chunk := client.read_response_body_chunk()
				if chunk.size() > 0:
					(job.file as FileAccess).store_buffer(chunk)
					job.done += chunk.size()
					if Time.get_ticks_msec() < until:
						continue
			elif st == HTTPClient.STATUS_CONNECTED or st == HTTPClient.STATUS_DISCONNECTED:
				if job.state == "body":                 # read to the end
					_fetched(id, true, "")
				elif job.state == "sent" and st == HTTPClient.STATUS_CONNECTED and client.has_response():
					_fetched(id, false, "HTTP %d" % client.get_response_code())
				elif st == HTTPClient.STATUS_DISCONNECTED:
					_fetched(id, false, "connection lost")
			elif st in [HTTPClient.STATUS_CANT_RESOLVE, HTTPClient.STATUS_CANT_CONNECT, HTTPClient.STATUS_CONNECTION_ERROR,
					HTTPClient.STATUS_TLS_HANDSHAKE_ERROR]:
				_fetched(id, false, "connection error")
			break


func _fetched(id: String, ok: bool, why: String) -> void:
	var job: Dictionary = _jobs[id]
	_jobs.erase(id)
	if job.file != null:
		(job.file as FileAccess).close()
	(job.client as HTTPClient).close()
	var want := int(index.packs[id].bytes)
	if ok and int(job.done) != want:
		ok = false
		why = "%d of %d bytes" % [int(job.done), want]
	if ok:
		_mount(id, str(job.path))
	else:
		DirAccess.remove_absolute(str(job.path))
		if int(job["try"]) < TRIES:
			_queue.push_front([id, int(job["try"]) + 1])
			get_tree().create_timer(0.8 * int(job["try"])).timeout.connect(_pump)
			return
		error = "A game file didn't arrive (%s). Check your connection." % id.replace("_", " ")
		push_warning("Packs: %s failed: %s" % [id, why])
		_failed[id] = true
		pack_done.emit(id, false)
	_pump()


func _mount(id: String, path: String) -> void:
	# replace_files off: every pack also carries Godot's own boilerplate (project.binary, the autoload script);
	# the core's copies must stay in charge.
	if not ProjectSettings.load_resource_pack(path, false):
		error = "A game file couldn't be opened (%s)." % id.replace("_", " ")
		_failed[id] = true
		pack_done.emit(id, false)
		return
	if not _registered.has(id):
		_registered[id] = true
		var uids: Dictionary = index.get("uids", {}).get(id, {})
		for res in uids:            # so a model finds its textures by id, as it does in a one-piece build
			var uid := str(uids[res]).to_int()
			if not ResourceUID.has_id(uid):
				ResourceUID.add_id(uid, str(res))
	mounted[id] = true
	pack_done.emit(id, true)
