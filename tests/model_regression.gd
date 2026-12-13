## Run after import with godot --headless --script res://tests/model_regression.gd.
## Check Godot's resampled tracks rather than the authored keyframes alone.
extends SceneTree

const NO_EYELIDS := ["laser_turret", "glitch", "zero"]
const GRIP_TOLERANCE := 0.0001

var failures := 0
var sockets := 0
var contact_samples := 0
var samples := 0
var interruptions := 0
var largest_gap := 0.0


func _init() -> void:
	# Guard against a startup save as well as writes during the checks.
	node_added.connect(_on_node_added)
	call_deferred("_run")


func _on_node_added(node: Node) -> void:
	if node.name == &"Progress" and node.get_parent() == root:
		node.set("_save_blocked", true)
		node_added.disconnect(_on_node_added)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)


func _run() -> void:
	var heroes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json")).heroes
	var towers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/towers.json"))
	for id in towers:
		_check_actor(id, "towers")
	for id in heroes:
		_check_actor(id, "heroes")
	# Missing bones must not turn the entire test into an empty loop.
	if sockets < 44 or interruptions < 600 or contact_samples < 77:
		_fail("Incomplete grip, ability contact or blink coverage")
	print("Models ", towers.size() + heroes.size(), ", grips ", sockets, ", samples ", samples,
			", peak gap ", largest_gap, ", interrupted blinks ", interruptions,
			", freeze contact samples ", contact_samples, ", failures ", failures)
	quit(1 if failures else 0)


func _check_actor(id: String, folder: String) -> void:
	var path := "res://assets/%s/%s.glb" % [folder, id]
	var scene := load(path) as PackedScene
	if scene == null:
		_fail("Missing model " + path)
		return
	var actor := scene.instantiate()
	root.add_child(actor)
	var rigs := actor.find_children("*", "Skeleton3D", true, false)
	var players := actor.find_children("*", "AnimationPlayer", true, false)
	if rigs.is_empty() or players.is_empty():
		_fail(id + " needs a skeleton and animation player")
	else:
		var player: AnimationPlayer = players[0]
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_check_grips(id, rigs[0], player)
		if id == "glitch":
			_check_freeze(actor, rigs[0], player)
		if id not in NO_EYELIDS:
			_check_blinks(id, rigs[0], player)
	actor.free()


func _check_grips(id: String, rig: Skeleton3D, player: AnimationPlayer) -> void:
	var links := []
	for side in [".L", ".R"]:
		var palm := rig.find_bone("palm" + side)
		var grasp := rig.find_bone("grasp" + side)
		# Jim's palm bones animate separate pieces of the glove.
		if (palm < 0 and grasp < 0) or id == "jim":
			continue
		var hand := rig.find_bone("hand" + side)
		if palm < 0 or grasp < 0 or hand < 0 or rig.get_bone_parent(hand) != grasp or rig.get_bone_parent(grasp) != palm:
			_fail(id + side + " has a broken palm / grasp / hand chain")
			continue
		links.append([palm, grasp, hand])
		sockets += 1
	if links.is_empty():
		return
	for clip in player.get_animation_list():
		if clip == "RESET":
			continue
		player.play(clip, 0.0)
		var duration := player.current_animation_length
		for tick in 161:
			player.seek(duration * tick / 160.0, true)
			for link in links:
				var palm := rig.get_bone_global_pose(link[0])
				var pivot := rig.get_bone_global_pose(link[1]).origin
				var hand := rig.get_bone_global_pose(link[2])
				var local := rig.get_bone_pose_position(link[1])
				# Both sides of the wrist joint should map its grip point to the same place.
				var gap := maxf((palm * local).distance_to(pivot), (hand * local).distance_to(pivot))
				if not is_finite(gap) or gap > GRIP_TOLERANCE:
					_fail("%s %s separated at sample %d (gap %s)" % [id, clip, tick, gap])
					return
				largest_gap = maxf(largest_gap, gap)
				samples += 1


func _lid_offset(rig: Skeleton3D, lids: Array) -> float:
	var amount := 0.0
	for k in lids:
		amount = maxf(amount, rig.get_bone_pose_position(k).distance_to(rig.get_bone_rest(k).origin))
	return amount


func _check_blinks(id: String, rig: Skeleton3D, player: AnimationPlayer) -> void:
	var lids := []
	for k in rig.get_bone_count():
		if rig.get_bone_name(k).begins_with("lid."):
			lids.append(k)
	if lids.size() != 4:
		_fail(id + " needs upper and lower eyelids on both eyes")
		return
	for mode in ["Portrait", "Idle"]:
		if not player.has_animation(mode) or player.get_animation(mode).length < 1.62:
			continue
		# Find a genuinely closed pose without hard-coding the actor's blink phase.
		player.stop()
		rig.reset_bone_poses()
		player.play(mode)
		var peak := 0.0
		var blink_time := 0.0
		for k in 121:
			var t := k * player.current_animation_length / 120.0
			player.seek(t, true)
			var offset := _lid_offset(rig, lids)
			if offset > peak:
				peak = offset
				blink_time = t
		if not is_finite(peak) or peak < 0.002:
			_fail(id + " never blinks during " + mode)
			continue
		for action in player.get_animation_list():
			if action in ["RESET", "Portrait", "Idle"]:
				continue
			for fade in [0.0, 0.05]:
				player.stop()
				rig.reset_bone_poses()
				player.play(mode)
				player.seek(blink_time, true)
				player.advance(0.0)
				var closed := _lid_offset(rig, lids)
				player.play(action, fade)
				player.seek(0.0, true)
				for frame in 7:
					player.advance(1.0 / 60.0)
				var remaining := _lid_offset(rig, lids)
				if closed < 0.002 or not is_finite(remaining) or remaining > 0.00005:
					_fail("%s eyelids after %s to %s (fade %s)" % [id, mode, action, fade])
				interruptions += 1


# Follow the knuckle pad in Yaw space, the same space used by the floor flash.
# The contact point is just under the middle knuckle of the closed glove.
func _check_freeze(actor: Node, rig: Skeleton3D, player: AnimationPlayer) -> void:
	var yaw := actor.find_child("Yaw", true, false) as Node3D
	var hand := rig.find_bone("hand.R")
	if yaw == null or hand < 0 or not player.has_animation("Ability"):
		_fail("Glitch is missing the System Freeze hand, turn pivot or clip")
		return
	var config := (load("res://game/game.gd") as Script).get_script_constant_map()
	var fps: float = config.CLIP_FPS
	var cue: int = config.GLITCH_SIGNAL
	var port: Vector3 = config.GLITCH_FIST
	var contact := Vector3(-0.0017, 0.1581, -0.0462)
	player.play("Ability", 0.0)
	var end := 4 * (42 - cue)
	# Quarter frames catch interpolation at the edges of a held pose.
	for sample in range(-4, end + 9):
		player.seek((cue + sample / 4.0) / fps, true)
		var wrist := rig.get_bone_global_pose(hand)
		var pad := yaw.to_local(rig.to_global(wrist * contact))
		if not pad.is_finite():
			_fail("Glitch has an invalid signal pose")
			return
		if sample >= 0 and sample <= end:
			if pad.distance_to(port) > 0.018:
				_fail("Glitch moved off the port at frame %s" % (cue + sample / 4.0))
				return
			contact_samples += 1
		elif (sample == -4 or sample == end + 8) and pad.y < port.y + 0.016:
			_fail("Glitch no longer approaches and leaves the port")
			return
