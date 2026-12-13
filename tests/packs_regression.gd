## Run on a desktop after import with --headless --script res://tests/packs_regression.gd.
## Local loopback only. No Homebrew account, network access or existing save required.
extends SceneTree

var packs
var server := TCPServer.new()
var peers: Array[StreamPeerTCP] = []
var requests := {}
var attempts := {}
var saves_blocked := false
var check_count := 0
var failures := 0
var doc := {}
var payload := PackedByteArray()
var folder: String
var completed := {}
var start := Time.get_ticks_msec()


func _init() -> void:
	node_added.connect(_on_added)
	call_deferred("_run")


func _on_added(node: Node) -> void:
	if node.name == &"Progress" and node.get_parent() == root:
		node.set("_save_blocked", true)
		saves_blocked = true
		node_added.disconnect(_on_added)


func check(ok: bool, what: String) -> void:
	check_count += 1
	if not ok:
		failures += 1
		printerr("FAIL ", what)


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - start > 35000:
		printerr("Timeout during pack check ", attempts)
		quit(2)
		return true
	if not server.is_listening():
		return false
	while server.is_connection_available():
		var peer := server.take_connection()
		peers.append(peer)
		requests[peer] = ""
	for peer in peers.duplicate():
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_close(peer)
			continue
		if peer.get_available_bytes() == 0:
			continue
		requests[peer] += peer.get_utf8_string(peer.get_available_bytes())
		if not "\r\n\r\n" in requests[peer]:
			continue
		var name: String = requests[peer].get_slice(" ", 1).get_file().get_basename()
		var n := int(attempts.get(name, 0)) + 1
		attempts[name] = n
		var code := "200 OK"
		var bytes := payload.duplicate()
		if name == "index":
			bytes = ("{}" if n == 1 else JSON.stringify(doc)).to_utf8_buffer()
		elif (name == "wrong" and n <= packs.TRIES) or (name == "corrupt" and n == 1):
			bytes[bytes.size() - 1] ^= 1
		elif name == "long" and n == 1:
			bytes.append(0)
		elif name == "short" and n == 1:
			bytes.resize(11)
		elif name == "offline" and n == 1:
			code = "503 Busy"
		elif name == "suspend" or (name == "stall" and n == 1):
			if name == "stall":
				# Force the last-byte deadline past without sleeping 15 seconds.
				packs._jobs[name].active -= packs.STALL_MS + 1
			continue
		peer.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [code, bytes.size()]).to_ascii_buffer())
		peer.put_data(bytes)
		_close(peer)
	return false


func _close(peer: StreamPeerTCP) -> void:
	peer.disconnect_from_host()
	requests.erase(peer)
	peers.erase(peer)


func _await_pack(id: String, label: String) -> void:
	completed[label] = await packs.ensure([id])


func _run() -> void:
	packs = root.get_node("Packs")
	if not saves_blocked or server.listen(0, "127.0.0.1") != OK:
		printerr("No loopback port")
		quit(2)
		return
	folder = "user://pack_test_%d/" % Time.get_ticks_usec()
	if DirAccess.make_dir_absolute(folder) != OK:
		printerr("Check folder unavailable")
		quit(2)
		return
	var file := FileAccess.open(folder + "fixture.txt", FileAccess.WRITE)
	file.store_string("fixture")
	file.close()
	var writer := PCKPacker.new()
	check(writer.pck_start(folder + "fixture.pck") == OK, "create test pack")
	check(writer.add_file("res://fixture/pack_test.txt", folder + "fixture.txt") == OK, "add fixture")
	check(writer.flush() == OK, "finish test pack")
	payload = FileAccess.get_file_as_bytes(folder + "fixture.pck")
	var digest := FileAccess.get_sha256(folder + "fixture.pck")
	doc = {"version": ProjectSettings.get_setting("application/config/version"), "packs": {},
		"maps": {"test": ["first"]}, "roots": {"res://fixture/pack_test.txt":"first"}, "uids": {}}
	for name in ["first", "long", "short", "offline", "corrupt", "wrong", "stall", "suspend", "second", "third", "storage"]:
		doc.packs[name] = {"file":"stone/" + name + ".pck", "bytes":payload.size(), "sha":digest}
	doc.packs.first.sha = digest.left(16)
	check(not packs._parse_index(JSON.stringify(doc)).is_empty(), "new and legacy hashes")
	for bad in [{"file":"../first.pck"}, {"file":"stone/other.pck"}, {"bytes":-1}, {"bytes":0.5}, {"sha":"xyz"}, {"sha":"-123456789012345"}]:
		var copy := doc.duplicate(true)
		copy.packs.first.merge(bad, true)
		check(packs._parse_index(JSON.stringify(copy)).is_empty(), "reject " + str(bad))
	for bad in [{"version":"outdated"}, {"maps":{"test":["missing"]}}, {"uids":{"first":4}}, {"roots":{"a":"absent"}}]:
		var copy := doc.duplicate(true)
		copy.merge(bad, true)
		check(packs._parse_index(JSON.stringify(copy)).is_empty(), "bad index field " + str(bad.keys()))
	packs._store = folder
	packs._base = "http://127.0.0.1:%d/" % server.get_local_port()
	packs.split = true
	packs.index = await packs._fetch_index()
	check(not packs.index.is_empty() and attempts.get("index") == 2, "retry invalid manifest")
	packs.booted = true
	packs.release_except(["first"])
	_await_pack("first", "shared")
	check(await packs.ensure(["first", "long", "short", "offline", "corrupt", "stall"]), "recover downloads")
	check(attempts.get("first") == 1 and completed.get("shared", false), "coalesce simultaneous requests")
	for id in ["long","short","offline","corrupt","stall"]:
		check(attempts.get(id) == 2, id + " retried once")
		check(FileAccess.get_sha256(folder + id + ".pck") == digest, id + " correct contents")
	check(not await packs.ensure(["wrong"]), "reject corrupt content")
	check(attempts.get("wrong") == packs.TRIES and not FileAccess.file_exists(folder + "wrong.pck"), "exhaust retries and clean up")
	check(packs.mounted.has("first"), "keep good downloads after failure")
	check(await packs.ensure(["wrong", "first"]), "manual retry after the connection returns")
	check(attempts.first == 1 and attempts.wrong == packs.TRIES + 1, "retry skips completed downloads")
	packs._store = folder + "missing/"
	check(not await packs.ensure(["storage"]), "report storage failure")
	check(attempts.get("storage") == 1 and "space" in packs.error, "no network retry for storage error")
	packs._store = folder
	packs.release_except(["first"])
	var queued := Node.new()
	root.add_child(queued)
	packs.watch_preview("third", queued)
	packs._queue.append(["third", 2, Time.get_ticks_msec() + 5000])
	_await_pack("third", "queued")
	queued.free()
	check(not packs._queued("third") and not attempts.has("third") and completed.get("queued") == false, "cancel pending retry")
	var a := Node.new()
	var b := Node.new()
	root.add_child(a)
	root.add_child(b)
	packs.watch_preview("suspend", a)
	packs.watch_preview("suspend", b)
	_await_pack("suspend", "cancelled")
	await process_frame
	a.free()
	check(packs._jobs.has("suspend"), "other viewer still needs transfer")
	b.free()
	check(not packs._jobs.has("suspend") and completed.get("cancelled") == false, "last viewer released")
	for id in ["second", "third", "second"]:
		var v := Node.new()
		root.add_child(v)
		packs.watch_preview(id, v)
		check(await packs.ensure([id]), "load preview " + id)
		v.free()
		check(packs.mounted.size() == 2 and packs.mounted.has("first"), "one recent preview and required map")
	packs.release_except(["first"])
	check(packs.mounted.size() == 1 and packs._jobs.is_empty() and packs._queue.is_empty(), "release unrelated downloads")
	check(not await packs.ensure(["third", "unknown"]), "unknown pack rejected before scheduling")
	check(packs._queue.is_empty(), "no orphaned work after invalid request")
	var again := Node.new()
	root.add_child(again)
	packs.watch_preview("suspend", again)
	_await_pack("suspend", "travel")
	packs.release_except(["first"])
	check(completed.get("travel") == false and not packs._jobs.has("suspend"), "travel cancels unneeded transfer")
	again.free()
	packs.release_except([])
	for peer in peers.duplicate():
		_close(peer)
	server.stop()
	for path in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + path)
	DirAccess.remove_absolute(folder)
	print("Pack checks: %d, failures: %d" % [check_count, failures])
	quit(1 if failures else 0)
