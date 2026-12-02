@tool
## Post-import script for every game model (set by tools/art_budget.py): takes the normal map off the materials
## the art budget (tools/art_budget.json) says go without one. The model file and its textures are untouched:
## change the budget and re-import to bring a normal map back.
extends EditorScenePostImport

static var _rules: Array = []


func _post_import(scene: Node) -> Object:
	if _rules.is_empty():
		_load_rules()
	_strip(scene)
	return scene


func _load_rules() -> void:
	var budget: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art_budget.json"))
	var enemies: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
	var bosses := []
	for id in enemies:
		if enemies[id].get("boss", false):
			bosses.append(id)
	for r in budget.rules:
		var pats := [str(r.match)]
		if "{boss}" in str(r.match):
			pats = bosses.map(func(b): return str(r.match).replace("{boss}", b))
		for p in pats:
			_rules.append([p, bool(r.normal)])


## Does the budget keep this texture's normal map? (No rule: keep it.)
func _keeps_normal(tex_path: String) -> bool:
	var rel := tex_path.trim_prefix("res://")
	for r in _rules:
		if rel.matchn(str(r[0])):
			return bool(r[1])
	return true


func _strip(node: Node) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as BaseMaterial3D
			if mat != null and mat.normal_texture != null and not _keeps_normal(mat.normal_texture.resource_path):
				mat.normal_enabled = false
				mat.normal_texture = null
	for c in node.get_children():
		_strip(c)
