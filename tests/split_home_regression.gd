## Run with the exported core, a desktop engine, and -- --packs=/path/to/packs.
extends SceneTree

var failures := 0
var saves_blocked := false


func _init() -> void:
	node_added.connect(_on_added)
	call_deferred("_run")


func _on_added(node: Node) -> void:
	if node.name == &"Progress" and node.get_parent() == root:
		node.set("_save_blocked", true)
		saves_blocked = true
		node_added.disconnect(_on_added)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)


func _run() -> void:
	var progress = root.get_node("Progress")
	var packs = root.get_node("Packs")
	if not saves_blocked or not packs.split or not packs._local or not await packs.boot():
		printerr("Requires a split export and --packs pointing at its packs directory")
		quit(2)
		return
	progress.data.settings.music = 0.0
	progress.data.hero = "ugo"
	progress.data.cleared = []
	progress.data.new_age = ""
	var order := []
	var ages := {}
	var maps = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json")).maps
	for meta in maps:
		order.append(meta.id)
		if ages.has(meta.era):
			continue
		ages[meta.era] = true
		var mid: String = meta.id
		progress.data.unlocked = order.duplicate()
		progress.current_map = ""
		packs.mounted.clear()
		progress.sound_cache.clear()
		change_scene_to_file("res://game/loading.tscn")
		for step in 12:
			await process_frame
		var home = current_scene
		if not home or not home.get("menu_only"):
			printerr("Home didn't load for ", mid)
			quit(3)
			return
		_check(home.map_id == mid and home.title_art != null and home.title_art.texture != null and home.cam == null, mid + " illustrated Home")
		_check(packs.mounted.is_empty() and home.music.stream == null, mid + " muted Home needs no battle packs")
		progress.data.settings.music = 0.3
		home._apply_settings()
		for step in 4:
			await process_frame
		_check(home.music.stream != null and packs.mounted.size() == 1 and str(packs.mounted.keys()[0]).begins_with("music_"), mid + " music only")
		if ages.size() == 1:
			for id in ["ugo", "ada", "zero"]:
				var viewer = home._hero_viewer(id, Vector2(300, 340))
				home.ui_root.add_child(viewer)
				for step in 3:
					await process_frame
				_check(viewer.get_child_count() > 0 and viewer.get_child(0) is SubViewport, id + " preview")
				_check(not home._res_cache.has("res://assets/heroes/" + id + ".glb"), id + " preview outside battle cache")
				viewer.queue_free()
				await process_frame
		progress.data.settings.music = 0.0
		progress.current_map = mid
		packs.travel()
		for step in 12:
			await process_frame
		var battle = current_scene
		_check(battle and battle.get("started") and battle.map_id == mid and battle.cam != null, mid + " Play")
		_check(packs.missing(packs.for_map(mid, "ugo")).is_empty(), mid + " battle assets")
	_check(ages.size() == 10, "all ten ages")
	unload_current_scene()
	for step in 15:
		await process_frame
	print("Split Home ages: %d, failures: %d" % [ages.size(), failures])
	quit(1 if failures else 0)
