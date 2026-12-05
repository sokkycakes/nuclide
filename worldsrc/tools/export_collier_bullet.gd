extends SceneTree
## Bake Godot primitive geometry and procedural textures for FTE's IQM importer.
const BODY_LENGTH := 49.706616
const VISUAL_SCALE := 0.6
var meshes: Array[MeshInstance3D] = []

func fte(v: Vector3) -> Vector3:
	# Reverse the visual 180 degrees around vertical, including its flare.
	return Vector3(v.z, v.x, v.y)

func collect(node: Node) -> void:
	if node is MeshInstance3D: meshes.append(node)
	for child in node.get_children(): collect(child)

func _initialize() -> void:
	call_deferred("export_scene")

func export_scene() -> void:
	var scene := load("res://assets/bullet.tscn").instantiate() as Node3D
	root.add_child(scene)
	collect(scene)
	await process_frame
	var output := ProjectSettings.globalize_path("res://../base/models/projectiles/collier_bullet")
	DirAccess.make_dir_recursive_absolute(output)
	var build := ProjectSettings.globalize_path("res://build/collier_bullet")
	DirAccess.make_dir_recursive_absolute(build)
	var body_min := Vector3(INF, INF, INF)
	var body_max := Vector3(-INF, -INF, -INF)
	for mesh in meshes:
		if not mesh.mesh is CapsuleMesh: continue
		for surface in range(mesh.mesh.get_surface_count()):
			for vertex in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var p := fte(mesh.global_transform * vertex)
				body_min = body_min.min(p)
				body_max = body_max.max(p)
	assert(body_max.x > body_min.x, "Scene needs a capsule body")
	var factor := BODY_LENGTH * VISUAL_SCALE / (body_max.x - body_min.x)
	# Shrink around the existing hull center without moving gameplay collision.
	var offset := Vector3(BODY_LENGTH * 0.5, 0, 0) - (body_min + body_max) * 0.5 * factor
	var iqe := FileAccess.open(build.path_join("bullet.iqe"), FileAccess.WRITE)
	iqe.store_line("# Inter-Quake Export")
	var shaders := "// Generated from worldsrc/assets/bullet.tscn.\n"
	var vertex_total := 0
	var triangle_total := 0
	for mesh_index in range(meshes.size()):
		var node := meshes[mesh_index]
		for surface in range(node.mesh.get_surface_count()):
			var material := node.get_active_material(surface) as StandardMaterial3D
			assert(material != null and material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
			var name := "body" if node.mesh is CapsuleMesh else "flare"
			var shader := "models/projectiles/collier_bullet/" + name
			var image: Image
			if material.albedo_texture is GradientTexture2D:
				# Bake the procedural gradient without a GPU readback in headless mode.
				var texture := material.albedo_texture as GradientTexture2D
				assert(texture.fill == GradientTexture2D.FILL_LINEAR and texture.repeat == GradientTexture2D.REPEAT_NONE)
				image = Image.create(texture.width, texture.height, false, Image.FORMAT_RGBA8)
				var direction := texture.fill_to - texture.fill_from
				for y in range(texture.height):
					for x in range(texture.width):
						var uv := Vector2(float(x) / (texture.width-1), float(y) / (texture.height-1))
						var t := clampf((uv-texture.fill_from).dot(direction) / direction.length_squared(), 0, 1)
						image.set_pixel(x, y, texture.gradient.sample(t))
			elif material.albedo_texture:
				image = material.albedo_texture.get_image()
			else:
				image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
				image.fill(Color.WHITE)
			assert(image != null and not image.is_empty(), "Procedural texture bake failed")
			image.convert(Image.FORMAT_RGBA8)
			for y in range(image.get_height()):
				for x in range(image.get_width()):
					image.set_pixel(x, y, image.get_pixel(x, y) * material.albedo_color)
			assert(image.save_png(output.path_join(name + ".png")) == OK)
			shaders += shader + "\n{\n"
			if material.cull_mode == BaseMaterial3D.CULL_DISABLED: shaders += "    cull disable\n"
			if material.blend_mode == BaseMaterial3D.BLEND_MODE_ADD: shaders += "    sort additive\n"
			shaders += "    {\n        map " + shader + ".png\n        rgbGen identity\n"
			if material.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
				shaders += "        blendFunc GL_SRC_ALPHA GL_ONE\n"
			else:
				shaders += "        depthWrite\n"
			shaders += "    }\n}\n\n"
			iqe.store_line("mesh \"%s\"\nmaterial \"%s\"" % [name, shader])
			var arrays := node.mesh.surface_get_arrays(surface)
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(positions.size()):
				var p := fte(node.global_transform * positions[i]) * factor + offset
				var n := fte(node.global_transform.basis.inverse().transposed() * normals[i]).normalized()
				var uv := uvs[i] * Vector2(material.uv1_scale.x, material.uv1_scale.y) + Vector2(material.uv1_offset.x, material.uv1_offset.y)
				iqe.store_line("vp %.9f %.9f %.9f\nvt %.9f %.9f\nvn %.9f %.9f %.9f" % [p.x,p.y,p.z,uv.x,uv.y,n.x,n.y,n.z])
			for i in range(0, indices.size(), 3):
				# Godot triangles are clockwise; IQM uses counterclockwise winding.
				iqe.store_line("fm %d %d %d" % [indices[i], indices[i+2], indices[i+1]])
			vertex_total += positions.size()
			triangle_total += indices.size() / 3
	iqe.close()
	var shader_file := FileAccess.open(output.get_base_dir().get_base_dir().get_base_dir().path_join("scripts/collier_bullet.shader"), FileAccess.WRITE)
	shader_file.store_string(shaders)
	shader_file.close()
	var lo := body_min * factor + offset
	var hi := body_max * factor + offset
	var manifest := {"source":"worldsrc/assets/bullet.tscn", "body_length":BODY_LENGTH * VISUAL_SCALE,
		"visual_scale":VISUAL_SCALE, "visual_yaw_correction":180,
		"scale":factor, "mins":[lo.x,lo.y,lo.z], "maxs":[hi.x,hi.y,hi.z],
		"vertices":vertex_total, "triangles":triangle_total, "surfaces":meshes.size()}
	var report := FileAccess.open(build.path_join("manifest.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(manifest, "\t"))
	report.close()
	print("COLLIER_BULLET_EXPORT: ", JSON.stringify(manifest))
	scene.free()
	quit()
