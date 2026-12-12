extends SubViewport

const Project = preload("res://src/anatomy_project.gd")
const ASSETS := "res://assets/anatomy/"
const WORLD_SCALE := 0.1
const FIRST := Vector3(0, 0, 1)

var scene := Node3D.new()
var rig := Skeleton3D.new()
var camera := Camera3D.new()
var floor_guides := MeshInstance3D.new()
var meshes := {}
var _surface: Shader
var attachments := {}
var joints := {}
var bone_indices := {}
var rest_heads := PackedVector3Array()
var rest_tails := PackedVector3Array()
var body_scale := Vector3.ONE
var base_height := 1.7
var _rest_floor := 0.0
var _appearance := {}
var _points_current := PackedVector3Array()
var _state := {}
var _study := false
var _for_render := false


static func anatomy_data() -> Dictionary:
	if Engine.has_meta("studio_anatomy"):
		return Engine.get_meta("studio_anatomy")
	var raw := FileAccess.get_file_as_bytes(ASSETS + "human.anatomy")
	var decoded := raw.decompress_dynamic(24 * 1024 * 1024, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	var value: Variant = JSON.parse_string(decoded)
	if not value is Dictionary or value.get("version") != 1:
		return {}
	var _data: Dictionary = value
	_data.base_points = _vectors(_data.points)
	for mesh: Dictionary in [_data.body] + _data.meshes.values():
		mesh.vertices = PackedInt32Array(mesh.vertices)
		mesh.faces = PackedInt32Array(mesh.faces)
		mesh.indices = PackedInt32Array(mesh.indices)
		mesh.bones = PackedInt32Array(mesh.bones)
		mesh.weights = PackedFloat32Array(mesh.weights)
		mesh.uv = _uvs(mesh.uv)
	Engine.set_meta("studio_anatomy", _data)
	return _data


static func _vectors(values: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	result.resize(values.size() / 3)
	for i in result.size():
		result[i] = Vector3(values[i * 3], values[i * 3 + 1], values[i * 3 + 2])
	return result


static func _uvs(values: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	result.resize(values.size() / 2)
	for i in result.size():
		result[i] = Vector2(values[i * 2], values[i * 2 + 1])
	return result


func _ready() -> void:
	world_3d = World3D.new()
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(scene)
	scene.add_child(rig)
	scene.add_child(camera)
	camera.current = true
	camera.near = 0.005
	camera.far = 25.0
	scene.add_child(floor_guides)
	floor_guides.mesh = _grid()
	var data := anatomy_data()
	if data.is_empty():
		return
	_surface = load("res://src/anatomy_surface.gdshader")
	for i in data.bones.size():
		var row: Array = data.bones[i]
		bone_indices[row[0]] = i
		rig.add_bone(row[0])
		rig.set_bone_parent(i, int(row[1]))
	rest_heads.resize(data.bones.size())
	rest_tails.resize(data.bones.size())


func show_character(value: Dictionary, study: bool, capture := false, angle_override := INF, pose_override: Variant = null) -> bool:
	var data := anatomy_data()
	if data.is_empty() or not is_node_ready():
		return false
	_state = value
	_for_render = capture
	_study = study
	var shape := {"foundation": value.foundation, "body": value.body, "outfit": value.outfit, "hair": value.hair,
		"shoes": value.shoes, "hat": value.hat, "helmet": value.helmet, "study": study}
	if _appearance != shape:
		_appearance = shape.duplicate(true)
		_rebuild(data, value)
	_apply_materials()
	_apply_attachments()
	apply_pose(value.pose if pose_override == null else pose_override)
	place_camera(angle_override)
	floor_guides.visible = value.view.guides and not capture
	render_target_update_mode = SubViewport.UPDATE_ONCE
	return true


func _rebuild(data: Dictionary, value: Dictionary) -> void:
	for node: Node in meshes.values():
		node.free()
	meshes.clear()
	_points_current = data.base_points.duplicate()
	var foundation := "female" if value.foundation == 1 else "male"
	for region in ["african", "asian", "caucasian"]:
		_target(data.macros["%s-%s-young" % [region, foundation]], 1.0 / 3.0)
	var build: float = value.body.get("weight", 0.0)
	var muscle: float = value.body.get("muscle", 0.0)
	var weight_pair := _blend_macro(build)
	var muscle_pair := _blend_macro(muscle)
	for form in muscle_pair:
		for mass in weight_pair:
			_target(data.macros["%s-young-%smuscle-%sweight" % [foundation, form, mass]], muscle_pair[form] * weight_pair[mass])
	for key in data.shapes:
		var amount: float = value.body.get(key, 0.0)
		if absf(amount) > 0.001:
			_target(data.shapes[key][int(amount > 0)], absf(amount) * (0.58 if key.ends_with("_arm") or key.ends_with("_leg") else 0.8))
	var min_y := INF
	var max_y := -INF
	for vertex in data.body.vertices:
		min_y = minf(min_y, _points_current[vertex].y)
		max_y = maxf(max_y, _points_current[vertex].y)
	_rest_floor = min_y
	body_scale = Vector3(1.0, 1.0 + float(value.body.get("height", 0.0)) * 0.16, 1.0)
	base_height = (max_y - min_y) * WORLD_SCALE * body_scale.y
	for i in data.bones.size():
		var row: Array = data.bones[i]
		rest_heads[i] = _world_point(_average(row[2]))
		rest_tails[i] = _world_point(_average(row[3]))
		var parent := rig.get_bone_parent(i)
		var offset := rest_heads[i] - (rest_heads[parent] if parent >= 0 else Vector3.ZERO)
		rig.set_bone_rest(i, Transform3D(Basis.IDENTITY, offset))
		rig.set_bone_pose_position(i, offset)
	var skin := rig.create_skin_from_rest_transforms()
	var visible_meshes: Array = ["eyes", "brows"]
	if value.hair != "none" and (not value.helmet or _study):
		visible_meshes.append(value.hair)
	if not _study:
		visible_meshes.append(value.outfit)
		if value.shoes:
			visible_meshes.append("shoes")
		if value.hat and not value.helmet:
			visible_meshes.append("hat")
	var hidden := {}
	for name in visible_meshes:
		for index in data.meshes[name].hidden:
			hidden[int(index)] = true
	meshes.body = _create_mesh(data.body, _points_current, skin, hidden)
	for name in visible_meshes:
		var proxy: Dictionary = data.meshes[name]
		meshes[name] = _create_mesh(proxy, _fit_proxy(proxy), skin)
		if proxy.has("texture"):
			var material: ShaderMaterial = meshes[name].material_override
			material.set_shader_parameter("artwork", load(ASSETS + proxy.texture))
			material.set_shader_parameter("textured", true)


static func _blend_macro(value: float) -> Dictionary:
	var blend := absf(value)
	var result := {"average": 1.0 - blend}
	if blend > 0.001:
		result["min" if value < 0.0 else "max"] = blend
	return result


func _target(rows: Array, strength: float) -> void:
	if strength <= 0.001:
		return
	for i in range(0, rows.size(), 4):
		var index := int(rows[i])
		_points_current[index] += Vector3(rows[i + 1], rows[i + 2], rows[i + 3]) * strength


func _average(indices: Array) -> Vector3:
	var result := Vector3.ZERO
	for index in indices:
		result += _points_current[int(index)]
	return result / maxf(1.0, indices.size())


func _world_point(point: Vector3) -> Vector3:
	return (point - Vector3(0, _rest_floor, 0)) * WORLD_SCALE * body_scale


func _fit_proxy(proxy: Dictionary) -> PackedVector3Array:
	var scale := Vector3.ONE
	for axis in 3:
		var entry: Array = proxy.scales[axis]
		if entry.size() == 3:
			scale[axis] = absf(_points_current[int(entry[0])][axis] - _points_current[int(entry[1])][axis]) / maxf(0.00001, entry[2])
	var result := PackedVector3Array()
	var refs: Array = proxy.refs
	result.resize(refs.size() / 9)
	for index in result.size():
		var i := index * 9
		result[index] = (_points_current[int(refs[i])] * float(refs[i + 3])
			+ _points_current[int(refs[i + 1])] * float(refs[i + 4])
			+ _points_current[int(refs[i + 2])] * float(refs[i + 5])
			+ scale * Vector3(refs[i + 6], refs[i + 7], refs[i + 8]))
	return result


func _create_mesh(data: Dictionary, points: PackedVector3Array, skin: Skin, hidden := {}) -> MeshInstance3D:
	var vertex_normals := PackedVector3Array()
	vertex_normals.resize(points.size())
	var indices := PackedInt32Array()
	var faces: PackedInt32Array = data.faces
	var imported_indices: PackedInt32Array = data.indices
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var normal := ((points[b] - points[a]) * body_scale).cross((points[c] - points[a]) * body_scale)
		vertex_normals[a] += normal
		vertex_normals[b] += normal
		vertex_normals[c] += normal
		if not (hidden.has(a) and hidden.has(b) and hidden.has(c)):
			indices.append(imported_indices[i])
			indices.append(imported_indices[i + 2])
			indices.append(imported_indices[i + 1])
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var rest_points := PackedColorArray()
	var originals: PackedInt32Array = data.vertices
	vertices.resize(originals.size())
	normals.resize(originals.size())
	rest_points.resize(originals.size())
	for i in originals.size():
		var vertex := originals[i]
		var p := points[vertex]
		vertices[i] = _world_point(p)
		normals[i] = vertex_normals[vertex].normalized()
		rest_points[i] = Color(0.5 + p.x * 0.075, (p.y - _rest_floor) * 0.053, 0.5 + p.z * 0.11, 1)
	var channels := []
	channels.resize(Mesh.ARRAY_MAX)
	channels[Mesh.ARRAY_VERTEX] = vertices
	channels[Mesh.ARRAY_NORMAL] = normals
	channels[Mesh.ARRAY_TEX_UV] = data.uv
	channels[Mesh.ARRAY_COLOR] = rest_points
	channels[Mesh.ARRAY_BONES] = data.bones
	channels[Mesh.ARRAY_WEIGHTS] = data.weights
	channels[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, channels)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = _surface
	node.material_override = material
	node.skin = skin
	node.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 5, 4))
	rig.add_child(node)
	node.skeleton = NodePath("..")
	return node


func apply_pose(pose: Dictionary, lift := 0.0) -> void:
	if rest_heads.is_empty():
		return
	rig.position.y = 0
	for index in rig.get_bone_count():
		var bone_name := rig.get_bone_name(index)
		var angles: Array = pose.get(bone_name, [0, 0, 0])
		var euler := Vector3(deg_to_rad(angles[0]), deg_to_rad(angles[1]), deg_to_rad(angles[2]))
		rig.set_bone_pose_rotation(index, Basis.from_euler(euler).get_rotation_quaternion())
	rig.force_update_all_bone_transforms()
	var floor_y := 0.0
	if not pose.is_empty():
		floor_y = INF
		for key in ["foot.L", "foot.R", "toe1-1.L", "toe1-1.R", "toe5-1.L", "toe5-1.R"]:
			var index: int = bone_indices[key]
			var transform_at := rig.get_bone_global_pose(index)
			var ground := (transform_at * Vector3(0, -rest_heads[index].y, 0)).y
			floor_y = minf(floor_y, ground)
	rig.position.y = -floor_y + lift
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _apply_materials() -> void:
	var light := deg_to_rad(float(_state.render.light))
	var direction := Vector3(sin(light) * 0.75, 0.76, cos(light) * 0.75)
	for name: String in meshes:
		var material: ShaderMaterial = meshes[name].material_override
		material.set_shader_parameter("light_direction", direction)
		material.set_shader_parameter("light_energy", float(_state.render.energy))
		material.set_shader_parameter("shadow_steps", int(_state.render.shadows) if _for_render else 0)
		if name == "body":
			material.set_shader_parameter("material_kind", 3)
			material.set_shader_parameter("pigment", Color(_state.skin))
			material.set_shader_parameter("freckles", float(_state.freckles))
			material.set_shader_parameter("scar", float(_state.scar))
			material.set_shader_parameter("beard", float(_state.facial_hair))
		elif name == "eyes":
			material.set_shader_parameter("material_kind", 1)
			material.set_shader_parameter("pigment", Color(_state.eyes))
		elif name in Project.HAIR or name == "brows":
			material.set_shader_parameter("material_kind", 2)
			material.set_shader_parameter("pigment", Color(_state.hair_color))


func place_camera(angle_override := INF) -> void:
	var view: Dictionary = _state.view
	var yaw := deg_to_rad(float(view.angle) if is_inf(angle_override) else angle_override)
	var tilt := deg_to_rad(float(view.tilt))
	var facing := Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var center := Vector3(0, base_height * 0.51 + float(view.shift_y), 0) + right * float(view.shift_x)
	var fixed_scale := 1.85 if _for_render else maxf(1.65, base_height)
	var image_scale := float(_state.render.size) if _for_render else 0.81
	var extent := fixed_scale / (maxf(0.1, image_scale) * float(view.zoom))
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE if view.perspective else Camera3D.PROJECTION_ORTHOGONAL
	camera.fov = 29.0
	camera.size = extent
	camera.position = center + facing * (extent * 0.5 / tan(deg_to_rad(camera.fov * 0.5)) if view.perspective else 4.5)
	camera.look_at(center)
	render_target_update_mode = SubViewport.UPDATE_ONCE


func projected_joint(name: String) -> Vector2:
	if not bone_indices.has(name):
		return Vector2(-100, -100)
	return camera.unproject_position(rig.to_global(rig.get_bone_global_pose(bone_indices[name]).origin))


func _apply_attachments() -> void:
	var picked := {"staff": Color("#71523b"), "lantern": Color("#d69b4d"), "sword": Color("#a6b5c1"), "band": Color("#aa5940")}
	for side in ["L", "R"]:
		var prefix := "left" if side == "L" else "right"
		for slot in ["hand", "band"]:
			var key: String = prefix + "_" + slot
			var selected: String = str(_state[key]) if slot == "hand" else ("band" if _state[key] else "none")
			if _study:
				selected = "none"
			var current: BoneAttachment3D = attachments.get(key)
			if current and current.has_meta("style") and current.get_meta("style") == selected:
				continue
			if current:
				current.free()
				attachments.erase(key)
			if selected == "none":
				continue
			var mount := BoneAttachment3D.new()
			mount.name = key
			mount.set_meta("style", selected)
			mount.bone_name = "wrist." + side
			rig.add_child(mount, true)
			attachments[key] = mount
			var mesh := MeshInstance3D.new()
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = picked[selected]
			mesh.material_override = material
			match selected:
				"staff":
					var shape := CylinderMesh.new()
					shape.top_radius = 0.017
					shape.bottom_radius = 0.016
					shape.height = 1.35
					shape.radial_segments = 12
					mesh.mesh = shape
				"lantern":
					var shape := PrismMesh.new()
					shape.size = Vector3(0.11, 0.13, 0.09)
					mesh.mesh = shape
					mesh.position.y = -0.14
				"sword":
					var shape := PrismMesh.new()
					shape.size = Vector3(0.065, 0.64, 0.023)
					mesh.mesh = shape
					mesh.position.y = 0.31
				"band":
					var shape := TorusMesh.new()
					shape.inner_radius = 0.023
					shape.outer_radius = 0.041
					shape.rings = 16
					shape.ring_segments = 9
					mesh.mesh = shape
					mesh.rotation.z = PI * 0.26 * (-1.0 if side == "L" else 1.0)
			if slot == "hand":
				mesh.position += Vector3(0.055 * (1.0 if side == "L" else -1.0), -0.06, 0.015)
			mount.add_child(mesh)
	for item in [
		["helmet", "head", Vector3(0.15, 0.12, 0.15), Vector3(0, 0.095, 0.012), Color("#637686")],
		["armor", "spine03", Vector3(0.23, 0.28, 0.10), Vector3(0, 0.04, 0.155), Color("#667983")],
		["belt", "spine01", Vector3(0.31, 0.036, 0.21), Vector3(0, -0.015, 0.026), Color("#694e3c")],
		["pendant", "neck01", Vector3(0.025, 0.057, 0.02), Vector3(0, -0.045, 0.12), Color("#d1ad67")],
		["left_glove", "wrist.L", Vector3(0.072, 0.11, 0.06), Vector3(0.021, -0.046, 0.032), Color("#4d443f")],
		["right_glove", "wrist.R", Vector3(0.072, 0.11, 0.06), Vector3(-0.021, -0.046, 0.032), Color("#4d443f")],
	]:
		_fitted_gear(item)


func _fitted_gear(item: Array) -> void:
	var key: String = item[0]
	var shown: bool = _state[key] and not _study
	var previous: BoneAttachment3D = attachments.get(key)
	if previous and not shown:
		previous.free()
		attachments.erase(key)
	if not shown or previous:
		return
	var mount := BoneAttachment3D.new()
	mount.name = key
	mount.bone_name = item[1]
	rig.add_child(mount, true)
	attachments[key] = mount
	var model_part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = item[4]
	model_part.material_override = material
	var scale: Vector3 = item[2]
	if key == "helmet":
		var dome := SphereMesh.new()
		dome.is_hemisphere = true
		dome.radius = scale.x * 0.51
		dome.height = scale.y * 0.6
		dome.radial_segments = 20
		dome.rings = 10
		model_part.mesh = dome
	elif key == "belt":
		var ribbon := TorusMesh.new()
		ribbon.inner_radius = 0.13
		ribbon.outer_radius = 0.155
		ribbon.rings = 28
		ribbon.ring_segments = 12
		model_part.mesh = ribbon
		model_part.scale = Vector3(1.0, 1.45, 0.72)
	else:
		var piece := SphereMesh.new()
		piece.radius = 0.5
		piece.height = 1
		piece.radial_segments = 16
		piece.rings = 9
		model_part.mesh = piece
		model_part.scale = scale
	model_part.position = item[3]
	mount.add_child(model_part)


func _grid() -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for tick in range(-8, 9):
		var distance := float(tick) * 0.16
		mesh.surface_set_color(Color("#718398") if tick == 0 else Color("#34465a"))
		mesh.surface_add_vertex(Vector3(distance, -0.009, -1.28))
		mesh.surface_add_vertex(Vector3(distance, -0.009, 1.28))
		mesh.surface_add_vertex(Vector3(-1.28, -0.009, distance))
		mesh.surface_add_vertex(Vector3(1.28, -0.009, distance))
	mesh.surface_set_color(Color("#425c77"))
	mesh.surface_add_vertex(Vector3(0, 0, -0.35))
	mesh.surface_add_vertex(Vector3(0, 2.08, -0.35))
	mesh.surface_end()
	return mesh
