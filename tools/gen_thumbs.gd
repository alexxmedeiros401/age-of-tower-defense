extends SceneTree
## Render the actual path and scenery, without a hero, enemies or the HUD.
## Run through tools/gen_thumbs.py in an imported project using a graphical Godot binary.

const SIZE := Vector2i(960, 512)
const FIELD_WIDTH := 40.0

func _init() -> void:
	# Block the startup save before the Progress autoload's _ready runs.
	node_added.connect(_on_node_added)
	call_deferred("_capture")


func _on_node_added(node: Node) -> void:
	if node.name == &"Progress" and node.get_parent() == root:
		node.set("_save_blocked", true)
		node_added.disconnect(_on_node_added)


func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	var progress = root.get_node("Progress")
	if args.size() < 3 or args[0] != "--shoot-thumbnails" or not progress._save_blocked:
		push_error("Run tools/gen_thumbs.py to provide an output directory and map IDs")
		quit(1)
		return
	if DisplayServer.get_name() == "headless":
		push_error("Map thumbnails need a graphics device")
		quit(1)
		return
	progress.data.settings.gfx = 0
	progress.data.settings.glow = true
	progress.data.settings.ui_scale = 1.0
	progress.data.settings.music = 0.0
	progress.data.settings.sfx = 0.0
	progress.data.hero = "ugo"
	progress.data.new_age = ""
	progress.save_notice = ""
	var scene := load("res://main.tscn") as PackedScene
	for mid in args.slice(2):
		seed(531 + mid.hash())
		progress.current_map = mid
		var game = scene.instantiate()
		root.add_child(game)
		game._end_preview()
		game.ui_root.hide()
		game.music.stop()
		# Remove the sidebar offset while preserving the same elevation as the play camera.
		var cam: Camera3D = game.cam
		var vp := root.get_visible_rect().size
		cam.size = FIELD_WIDTH * vp.y / vp.x
		cam.position = Vector3(1.3, 0, 0) + cam.basis.z * 60.0
		game.cam_base = cam.position
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var area := Rect2i((frame.get_size() - SIZE * 2) / 2, SIZE * 2)
		if not Rect2i(Vector2i.ZERO, frame.get_size()).encloses(area):
			push_error("Expected a 1920 x 1080 framebuffer. Got %s" % frame.get_size())
			quit(1)
			return
		var card := frame.get_region(area)
		card.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		if card.save_jpg(args[1].path_join("thumb_%s.jpg" % mid), 0.94) != OK:
			push_error("Cannot write thumbnail for " + mid)
			quit(1)
			return
		print("Rendered ", mid)
		game.music.stream = null
		game.queue_free()
		await process_frame
		await process_frame
	quit()
