## Apply the character finish once per imported resource. Keep the authored skeleton,
## socket transforms, clips, platforms and separate emissive effects intact.
extends RefCounted

const FINISH := preload("res://game/shaders/unit_finish.gdshader")
const HEAVY := ["club_warrior", "ugo", "tarek", "axe_warrior", "kael", "legionary",
	"knight", "aldric", "halberdier", "marco", "steam_brawler", "jim", "flamethrower"]
const ARMOURED := ["titan_mech", "mech_brawler", "glitch", "zero"]
var _skins := {}
var _finishes := {}


func apply(model: Node3D, id: String, low_detail: bool) -> void:
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if part.skin == null or part.mesh == null:
			continue
		var original := part.skin
		if not _skins.has(original):
			_skins[original] = _shape(original, id)
		part.skin = _skins[original]
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null or mat.emission_enabled:
				continue
			if not _finishes.has(mat):
				_finishes[mat] = _finish(mat, low_detail)
			part.set_surface_override_material(i, _finishes[mat])


func _shape(original: Skin, id: String) -> Skin:
	var skin := original.duplicate() as Skin
	var armour := id in ARMOURED
	var build := 1.06 if armour else (1.20 if id in HEAVY else 1.12)
	var face := 1.08 if armour else (1.16 if id in HEAVY else 1.19)
	for i in skin.get_bind_count():
		var bone := String(skin.get_bind_name(i)).get_slice(".", 0).get_slice("_", 0)
		var volume: Vector3
		# Local Y runs along a limb. Only broaden the cross-section so hands stay on props.
		match bone:
			"head": volume = Vector3(face, 1.0 + (face - 1.0) * 0.75, face)
			"neck": volume = Vector3(build, 1.0, build)
			"chest", "clavicle", "shoulder": volume = Vector3(lerpf(1.0, build, 0.66), 1.0, build)
			"upperarm", "forearm", "elbow": volume = Vector3(build, 1.0, build)
			"hand": volume = Vector3(1.06, 1.02, 1.06)
			_: continue
		var sculpt := Transform3D(Basis.from_scale(volume), Vector3.ZERO)
		skin.set_bind_pose(i, sculpt * original.get_bind_pose(i))
	return skin


func _finish(mat: BaseMaterial3D, low_detail: bool) -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = FINISH
	ink.set_shader_parameter("paint", mat.albedo_texture)
	ink.set_shader_parameter("orm", mat.roughness_texture)
	ink.set_shader_parameter("rough", mat.roughness)
	ink.set_shader_parameter("metal", mat.metallic)
	ink.set_shader_parameter("sheen", mat.metallic_specular)
	if mat.normal_enabled and mat.normal_texture != null and not low_detail:
		ink.set_shader_parameter("relief", mat.normal_texture)
		ink.set_shader_parameter("relief_depth", mat.normal_scale * 0.82)
	return ink
