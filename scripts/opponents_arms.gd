extends RefCounted

# Skin the authored geometry once, not substitute hands. Cuffs, repairs, nails
# and fingers share the same five bones per arm, with no second visible mesh.
var skeleton: Skeleton3D
var shoulders: Array[Vector3] = []
var elbows: Array[Vector3] = []
var palms: Array[Vector3] = []
var rest_palms: Array[Vector3] = []
var _skin: Skin
var _heavy := false


func setup(root: Node3D, meshes: Array[MeshInstance3D], shoulder_points: Array[Vector3],
		elbow_points: Array[Vector3], palm_points: Array[Vector3], heavy: bool) -> void:
	shoulders = shoulder_points
	elbows = elbow_points
	palms = palm_points
	# Rest outside both scrolls' far rollers and the central diorama corridor.
	# Keep authored bind points intact: changing them would change skin weights.
	rest_palms.clear()
	for side in 2:
		rest_palms.append(Vector3(-0.67 if side == 0 else 0.67, palms[side].y + 0.002, -0.94))
	_heavy = heavy
	skeleton = Skeleton3D.new()
	skeleton.name = "LivingArmature"
	skeleton.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(skeleton)
	for side in 2:
		var points: Array[Vector3] = [shoulders[side], elbows[side], palms[side],
				palms[side] + Vector3(0, 0.004, 0.045),
				palms[side] + Vector3(0.045 if side == 0 else -0.045, 0.010, -0.005)]
		for part in points.size():
			var bone := skeleton.add_bone("%s_%s" % [
					"Left" if side == 0 else "Right", ["Shoulder", "Elbow", "Palm", "Fingers", "Thumb"][part]])
			skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, points[part]))
	skeleton.reset_bone_poses()
	_skin = skeleton.create_skin_from_rest_transforms()
	for mesh in meshes:
		_bind_mesh(mesh)


func _bind_mesh(instance: MeshInstance3D) -> void:
	var transform := skeleton.global_transform.affine_inverse() * instance.global_transform
	var normal_basis := transform.basis.inverse().transposed()
	var source := instance.mesh
	var mesh := ArrayMesh.new()
	var materials: Array[Material] = []
	for surface in source.get_surface_count():
		materials.append(instance.get_active_material(surface))
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] \
				if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(vertices.size() * 4)
		weights.resize(vertices.size() * 4)
		for index in vertices.size():
			vertices[index] = transform * vertices[index]
			normals[index] = (normal_basis * normals[index]).normalized()
			if not tangents.is_empty():
				var tangent := (transform.basis * Vector3(tangents[index * 4],
						tangents[index * 4 + 1], tangents[index * 4 + 2])).normalized()
				tangents[index * 4] = tangent.x
				tangents[index * 4 + 1] = tangent.y
				tangents[index * 4 + 2] = tangent.z
			_vertex_weights(vertices[index], index * 4, bones, weights)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents if not tangents.is_empty() else null
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays)
		mesh.surface_set_material(surface, materials[-1])
	# Reuse the original node (including references held by portrait lights).
	instance.reparent(skeleton, false)
	instance.transform = Transform3D.IDENTITY
	instance.material_override = null
	instance.mesh = mesh
	for surface in materials.size():
		instance.set_surface_override_material(surface, materials[surface])
	instance.skeleton = instance.get_path_to(skeleton)
	instance.skin = _skin
	instance.custom_aabb = AABB(Vector3(-1.35, 0.70, -2.25), Vector3(2.7, 1.7, 2.85))


func _vertex_weights(point: Vector3, offset: int, bones: PackedInt32Array,
		weights: PackedFloat32Array) -> void:
	var side := 0 if point.x < 0.0 else 1
	var palm := palms[side]
	var base := side * 5
	var first := 0
	var second := 1
	var weight := 0.0
	if point.y > elbows[side].y and point.z < elbows[side].z + 0.10:
		var axis := elbows[side] - shoulders[side]
		var t := (point - shoulders[side]).dot(axis) / axis.length_squared()
		weight = smoothstep(0.73, 1.13, t)
	else:
		first = 1
		second = 2
		var axis := palm - elbows[side]
		var t := (point - elbows[side]).dot(axis) / axis.length_squared()
		weight = smoothstep(0.25, 0.75, t)
	if point.z > palm.z - 0.035:
		first = 2
		second = 3
		weight = smoothstep(0.025, 0.078, point.z - palm.z)
		var inward := (point.x - palm.x) * (1.0 if side == 0 else -1.0)
		var thumb := smoothstep(0.045 if not _heavy else 0.058,
				0.070 if not _heavy else 0.090, inward)
		thumb *= 1.0 - smoothstep(0.040, 0.095, point.z - palm.z)
		if thumb > 0.0:
			bones[offset + 2] = base + 4
			weights[offset + 2] = thumb
			weight *= 1.0 - thumb
			weights[offset] = (1.0 - weight - thumb)
		else:
			weights[offset] = 1.0 - weight
	else:
		weights[offset] = 1.0 - weight
	bones[offset] = base + first
	bones[offset + 1] = base + second
	weights[offset + 1] = weight


func pose(side: int, target: Vector3, orientation: Basis, shoulder: Vector3,
		finger_curl := 0.0, thumb_curl := 0.0) -> void:
	var a := shoulders[side]
	var b := elbows[side]
	var c := palms[side]
	var upper_length := a.distance_to(b)
	var lower_length := b.distance_to(c)
	var direction := target - shoulder
	var distance := clampf(direction.length(), absf(upper_length - lower_length) + 0.001,
			upper_length + lower_length - 0.001)
	direction = direction.normalized()
	# Transport the authored elbow plane, so the exact rest pose is unchanged.
	var rest_axis := (c - a).normalized()
	var pole := ((b - a) - rest_axis * (b - a).dot(rest_axis)).normalized()
	pole = Quaternion(rest_axis, direction) * pole
	var along := (upper_length * upper_length - lower_length * lower_length + distance * distance) \
			/ (2.0 * distance)
	var height := sqrt(maxf(0.0, upper_length * upper_length - along * along))
	var elbow := shoulder + direction * along + pole * height
	var hand := shoulder + direction * distance
	var upper := Basis(Quaternion((b - a).normalized(), (elbow - shoulder).normalized()))
	var lower := Basis(Quaternion((c - b).normalized(), (hand - elbow).normalized()))
	_pose_bone(side * 5, upper, shoulder)
	_pose_bone(side * 5 + 1, lower, elbow)
	_pose_bone(side * 5 + 2, orientation, hand)
	var fingers := orientation * Basis(Vector3.RIGHT, finger_curl)
	var thumb := orientation * Basis(Vector3.RIGHT, thumb_curl)
	_pose_bone(side * 5 + 3, fingers, hand + orientation * Vector3(0, 0.004, 0.045))
	_pose_bone(side * 5 + 4, thumb, hand + orientation * Vector3(
			0.045 if side == 0 else -0.045, 0.010, -0.005))


func _pose_bone(bone: int, basis: Basis, point: Vector3) -> void:
	skeleton.set_bone_pose_position(bone, point)
	skeleton.set_bone_pose_rotation(bone, basis.get_rotation_quaternion())
