## Run after import with godot --headless --script res://tests/terrain_regression.gd.
## Running with a display also checks the actual shadow texture readback.
extends SceneTree

var failures := 0
var labels := 0
var blocked_saves := false


func _init() -> void:
	node_added.connect(_on_added)
	call_deferred("_run")


func _on_added(node: Node) -> void:
	if node.name == &"Progress" and node.get_parent() == root:
		node.set("_save_blocked", true)
		blocked_saves = true
		node_added.disconnect(_on_added)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _run() -> void:
	var progress := root.get_node("Progress")
	if not blocked_saves or not progress.get("_save_blocked"):
		push_error("Player save guard missing")
		quit(2)
		return
	var scene: PackedScene = load("res://main.tscn")
	var expected := {"downtown": 9, "cleanroom": 8, "the_core": 10}
	progress.data.new_age = ""
	progress.data.settings.gfx = 0
	progress.data.settings.ui_scale = 1.0
	for mid in expected:
		progress.current_map = mid
		# Load the real map without starting an audio stream or first-visit popup.
		progress.open_map_select = true
		var game = scene.instantiate()
		game.muted = true
		root.add_child(game)
		game.map_select.hide()
		game.set_process(false)
		await process_frame
		await process_frame
		if mid == "downtown":
			_check_tree(game)
		game._path_preview(true)
		_check(game.preview.labels.size() == expected[mid], mid + " lost a route label")
		var baseline := []
		for factor in [1.0, 1.3, 1.0]:
			root.content_scale_factor = factor
			await process_frame
			await process_frame
			game._frame_camera()
			_check_guide(game)
			var positions := []
			for label in game.preview.labels:
				positions.append(label.position)
			if baseline.is_empty():
				baseline = positions
			elif factor == 1.0:
				_check(positions == baseline, mid + " label drift after resize")
		game._end_preview()
		game._frame_camera()
		game.queue_free()
		await process_frame
		await process_frame
	_check(labels == 81, "Incomplete guide coverage")
	print("Route labels ", labels, ", failures ", failures)
	quit(1 if failures else 0)


func _check_tree(game) -> void:
	# The elevated canopy projects across the lane even though its trunk is
	# more than three world units away from this legal tower position.
	var tree: Node3D
	var distant: Node3D
	for node in game._yard_marks:
		if node.position.is_equal_approx(Vector3(6.3, 0.0, 3.55)):
			tree = node
		elif node.position.is_equal_approx(Vector3(-0.2, 0.0, 4.05)):
			distant = node
	_check(tree != null and distant != null, "Downtown landmark fixtures missing")
	if tree == null or distant == null:
		return
	var terrain = game._yard_terrain
	var fixed: PackedByteArray = terrain._pixels.duplicate()
	var display := DisplayServer.get_name() != "headless"
	var image: Image = terrain._footprints.get_image() if display else null
	game.sim.gold += 5000
	var spot := Vector2(6.25, 0.0)
	var id: int = game.sim.place_tower("emp_tower", spot)
	_check(id >= 0, "Downtown placement rejected")
	game._handle_events()
	_check(tree.is_queued_for_deletion(), "Tree still covers the tower")
	_check(not distant.is_queued_for_deletion(), "Unrelated scenery removed")
	_check(terrain._pixels == fixed, "Placement changed the static field")
	if display:
		var updated: Image = terrain._footprints.get_image()
		_check(image.get_data() != updated.get_data(), "Removable shadow did not clear")
		terrain.paint_landmarks(game._yard_marks)
		_check(updated.get_data() == terrain._footprints.get_image().get_data(), "Shadow rebuild drifted")
	if id >= 0:
		_check(game.sim.get_tower(id).pos == spot, "Tower moved during scenery clearance")


func _check_guide(game) -> void:
	var view := root.get_visible_rect().size
	var board := Rect2(0.0, 0.0, view.x - game.SIDEBAR_W, view.y)
	var px: float = view.y / game.cam.size
	var occupied: Array[Rect2] = [game.hud_top.get_global_rect(), game.btn_pause.get_global_rect()]
	for portal in game.portal_nodes.values():
		var center: Vector2 = game.cam.unproject_position(portal.position + Vector3.UP * 1.55)
		occupied.append(Rect2(center - Vector2(1.5, 0.75) * px, Vector2(3.0, 1.5) * px))
	for rift in game.rift_nodes.values():
		var center: Vector2 = game.cam.unproject_position(rift.position + Vector3.UP * 1.05)
		occupied.append(Rect2(center - Vector2(0.95, 0.54) * px, Vector2(1.9, 1.08) * px))
	for label: Label3D in game.preview.labels:
		var c: Vector2 = game.cam.unproject_position(label.position)
		var w := label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
		var size := Vector2(w + 16.0, 64.0) * label.pixel_size * px
		var rect := Rect2(c - size * 0.5, size)
		_check(board.encloses(rect), game.map_id + " clipped " + label.text)
		for other in occupied:
			_check(not other.intersects(rect), game.map_id + " overlap at " + label.text)
		occupied.append(rect)
		labels += 1
