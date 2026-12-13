## Cache the original texture bindings separately for map lighting and close-ups.
extends RefCounted

const FINISH := preload("res://game/shaders/unit_finish.gdshader")
const CONTACT := preload("res://game/shaders/unit_contact.gdshader")
const STUDIO := preload("res://game/shaders/unit_studio.gdshader")
# Portrait framing in local rig units. Yaw in degrees, shot height, vertical offset from the head.
# Full-body framing is independent of these values so long props still fit.
const PORTRAITS := {
	"rock_slinger": Vector3(-21, 1.618, -0.079),
	"club_warrior": Vector3(-23, 1.902, 0.063),
	"boulder_catapult": Vector3(-19, 1.804, -0.131),
	"tar_shaman": Vector3(-29, 2.022, 0.09),
	"ugo": Vector3(-26, 1.62, 0.033),
	"mara": Vector3(-28, 1.86, 0.033),
	"bronze_archer": Vector3(-3, 1.238, 0.105),
	"spear_guard": Vector3(-44, 1.581, 0.16),
	"torsion_catapult": Vector3(-49, 1.549, -0.12),
	"sun_priest": Vector3(-22, 1.31, 0.139),
	"kira": Vector3(1, 1.035, 0.134),
	"tarek": Vector3(-33, 1.013, 0.013),
	"javelin_thrower": Vector3(-11, 1.18, 0.104),
	"axe_warrior": Vector3(-13, 1.124, -0.064),
	"ballista": Vector3(-72, 1.639, -0.135),
	"druid": Vector3(-12, 1.261, 0.042),
	"brenna": Vector3(-31, 1.035, 0.059),
	"kael": Vector3(-17, 1.119, 0.11),
	"cretan_archer": Vector3(-37, 1.19, 0.047),
	"legionary": Vector3(-22, 1.216, 0.08),
	"onager": Vector3(-59, 1.673, 0.011),
	"oracle": Vector3(-24, 1.175, 0.02),
	"cassia": Vector3(-31, 1.164, 0.155),
	"theron": Vector3(-13, 1.23, 0.064),
	"crossbowman": Vector3(-15, 1.283, -0.126),
	"knight": Vector3(-5, 1.54, 0.191),
	"trebuchet": Vector3(-71, 1.565, -0.132),
	"alchemist": Vector3(-7, 1.074, -0.103),
	"aldric": Vector3(-32, 1.021, 0),
	"wren": Vector3(-11, 0.936, 0.055),
	"musketeer": Vector3(-28, 1.549, 0.171),
	"halberdier": Vector3(-15, 1.747, 0.162),
	"cannon": Vector3(-53, 1.751, 0.034),
	"war_drummer": Vector3(-24, 1.662, 0.068),
	"isla": Vector3(-25, 1.178, 0.091),
	"marco": Vector3(-23, 1.168, 0.121),
	"rifleman": Vector3(-31, 1.185, 0.101),
	"steam_brawler": Vector3(-22, 1.406, -0.177),
	"field_gun": Vector3(-31, 1.545, -0.124),
	"tesla_coil": Vector3(-28, 2.15, 0.138),
	"ada": Vector3(-30, 0.904, 0.078),
	"jim": Vector3(-2.8, 0.938, 0.012),
	"sniper": Vector3(-14, 1.282, 0.104),
	"flamethrower": Vector3(-49, 1.258, -0.042),
	"missile_launcher": Vector3(-32, 1.52, -0.137),
	"emp_tower": Vector3(-13, 1.815, -0.038),
	"maya": Vector3(-28, 0.846, 0.116),
	"ken": Vector3(-31, 0.999, 0.086),
	"laser_turret": Vector3(-20, 1.749, -0.111),
	"mech_brawler": Vector3(-19, 1.89, -0.151),
	"plasma_mortar": Vector3(-26, 1.633, -0.081),
	"cryo_field": Vector3(-3, 2.151, -0.205),
	"nova": Vector3(-22, 0.923, 0.083),
	"glitch": Vector3(-23, 0.939, 0.093),
	"arc_cannon": Vector3(-20, 1.676, -0.138),
	"titan_mech": Vector3(-1, 1.955, 0.095),
	"nova_artillery": Vector3(-35, 1.721, -0.138),
	"firewall": Vector3(-6.55, 1.992, -0.148),
	"vega": Vector3(-35, 1.041, 0.071),
	"zero": Vector3(-15, 1.067, 0.066),
}
# Horizontal offsets in world units keep raised hands in frame.
const OFFSET_X := {
	"wren": -0.006,
	"oracle": 0.018,
	"cretan_archer": -0.019,
	"kael": 0.006,
	"kira": 0.034,
	"rock_slinger": -0.095,
	"club_warrior": -0.076,
	"ugo": -0.09,
	"mara": -0.101,
	"spear_guard": 0.064,
	"boulder_catapult": -0.114,
	"tar_shaman": -0.081,
	"torsion_catapult": -0.042,
	"sun_priest": -0.115,
	"tarek": -0.092,
	"bronze_archer": -0.056,
	"javelin_thrower": -0.071,
	"druid": -0.172,
	"ballista": -0.034,
	"axe_warrior": -0.069,
	"brenna": -0.079,
	"legionary": 0.022,
	"onager": 0.019,
	"cassia": -0.024,
	"theron": -0.122,
	"knight": 0.047,
	"trebuchet": 0.038,
	"alchemist": -0.138,
	"aldric": 0.008,
	"crossbowman": 0.054,
	"musketeer": 0.065,
	"halberdier": -0.138,
	"cannon": 0.123,
	"war_drummer": -0.041,
	"isla": 0.04,
	"marco": 0.02,
	"rifleman": -0.048,
	"steam_brawler": -0.06,
	"field_gun": 0.064,
	"tesla_coil": 0.099,
	"ada": -0.051,
	"jim": -0.021,
	"flamethrower": 0.027,
	"sniper": -0.044,
	"missile_launcher": 0.139,
	"emp_tower": 0.207,
	"ken": -0.111,
	"maya": -0.019,
	"mech_brawler": -0.132,
	"laser_turret": -0.133,
	"glitch": -0.003,
	"zero": -0.019,
	"nova": -0.053,
	"vega": -0.061,
	"firewall": 0.068,
	"cryo_field": 0.007,
	"arc_cannon": -0.151,
	"nova_artillery": 0.067,
	"plasma_mortar": 0.037,
}
# Extra height for deep brims and tall crests, in camera distances.
const ELEVATION := {
	"cassia": -0.018,
	"wren": 0.064,
	"isla": 0.119,
	"musketeer": 0.094,
	"rifleman": 0.211,
	"field_gun": 0.088,
	"jim": 0.025,
	"steam_brawler": 0.111,
	"tesla_coil": 0.258,
	"ada": 0.075,
	"maya": 0.106,
	"ken": 0.01,
	"flamethrower": 0.207,
	"missile_launcher": 0.195,
	"emp_tower": 0.176,
	"sniper": 0.146,
	"laser_turret": 0.027,
	"zero": 0.086,
	"glitch": 0.088,
	"mech_brawler": 0.105,
	"titan_mech": 0.152,
	"nova": 0.094,
	"vega": 0.091,
	"plasma_mortar": 0.083,
	"nova_artillery": 0.167,
	"arc_cannon": 0.18,
	"cryo_field": 0.209,
	"firewall": 0.226,
}

var _finishes := [{}, {}]


func apply(model: Node3D, low_detail: bool, showcase: bool) -> void:
	var robot := model.scene_file_path.begins_with("res://assets/robots/")
	# Share materials within a preview, but release its textures when the viewer closes.
	var materials: Dictionary = {} if showcase else _finishes[int(low_detail)]
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if part.mesh == null:
			continue
		# Both the platform and the character cover only a few dozen pixels
		# in battle. Reserve the full geometry for the inspection camera.
		if not showcase:
			part.lod_bias = 0.35 if low_detail else 0.5
		if part.skin == null:
			continue
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null or mat.emission_enabled:
				continue
			if not materials.has(mat):
				materials[mat] = _finish(mat, low_detail, showcase, robot)
			part.set_surface_override_material(i, materials[mat])


func _finish(mat: BaseMaterial3D, low_detail: bool, showcase: bool, robot: bool) -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = STUDIO if showcase else FINISH
	if robot:
		ink.set_shader_parameter("enamel", 1.0)
	ink.set_shader_parameter("paint", mat.albedo_texture)
	ink.set_shader_parameter("orm", mat.roughness_texture)
	ink.set_shader_parameter("rough", mat.roughness)
	ink.set_shader_parameter("metal", mat.metallic)
	ink.set_shader_parameter("sheen", mat.metallic_specular)
	if mat.normal_enabled and mat.normal_texture != null and not low_detail:
		ink.set_shader_parameter("relief", mat.normal_texture)
		ink.set_shader_parameter("relief_depth", mat.normal_scale * (0.47 if showcase else 0.68))
	return ink


## Viewer only. Follow both boots on the actual platform surface, even while
## the upper turntable rotates. Keep the material private to this viewer.
func ground_feet(holder: Node3D, rig: Skeleton3D, id: String) -> void:
	var deck := holder.find_child("Base", true, false) as MeshInstance3D
	var left := rig.find_bone("foot.L")
	var right := rig.find_bone("foot.R")
	if deck == null or left < 0 or right < 0 or deck.material_overlay != null:
		return
	var contact := ShaderMaterial.new()
	contact.shader = CONTACT
	var size := 1.0
	# Foot-bone +Y points down the sole. The taller suits have a deeper heel.
	var offsets := Vector3(0.122, 0.128, -0.048)
	match id:
		"club_warrior", "spear_guard", "crossbowman": offsets = Vector3(0.18, 0.177, -0.036)
		"tar_shaman": offsets = Vector3(0.238, 0.28, -0.05)
		"halberdier": offsets = Vector3(0.023, 0.15, -0.065)
		"sniper": offsets = Vector3(0.10, 0.232, -0.033)
		"cryo_field", "arc_cannon": offsets = Vector3(0.075, 0.075, -0.065)
		"titan_mech":
			offsets = Vector3(0.163, 0.163, -0.19)
			size = 1.92
		"mech_brawler":
			offsets = Vector3(0.169, 0.169, -0.133)
			size = 1.64
		"firewall", "zero":
			offsets = Vector3(0.10, 0.10, -0.134)
			size = 1.43
	contact.set_shader_parameter("boot_size", size)
	deck.material_overlay = contact
	var follow := func():
		if not deck.is_inside_tree() or not deck.visible:
			return
		var local := deck.global_transform.affine_inverse() * rig.global_transform
		var l := local * rig.get_bone_global_pose(left)
		var r := local * rig.get_bone_global_pose(right)
		l.origin = l * Vector3(0, offsets.x, offsets.z)
		r.origin = r * Vector3(0, offsets.y, offsets.z)
		contact.set_shader_parameter("left_boot", l)
		contact.set_shader_parameter("right_boot", r)
	rig.skeleton_updated.connect(follow)
	follow.call()
