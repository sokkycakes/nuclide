extends SceneTree
## Reconstruct the shipped FTEW, without reading the original MAP or BSP.
## Run headlessly with --path worldsrc --script res://addons/stiletto_tools/import_duel_alley.gd.
const World = preload("nodes/world.gd")
const WorldMesh = preload("nodes/mesh.gd")
const Entity = preload("nodes/entity.gd")
const ConvexShape = preload("nodes/convex_shape.gd")
const Exporter = preload("exporter.gd")
const SOURCE = "res://../base/maps/duel_alley.ftew"
const DEST = "res://maps/duel_alley.tscn"
const ASSETS = "res://maps/duel_alley_assets"
const OUTPUT = "res://build/duel_alley_godot"
var scale_units := 32.0
var world: Node3D
var sections: Dictionary = {}
var native_materials: Array[String] = []
var mesh_resources: Array[ArrayMesh] = []
var mesh_materials: Array[int] = []
var model_entities: Dictionary = {}
var failure := ""

func _initialize() -> void:
	call_deferred("run")

func error(message: String) -> void:
	if failure.is_empty(): failure = message

func vector(s: StreamPeerBuffer) -> Vector3:
	return Vector3(s.get_float(),s.get_float(),s.get_float())

func godot_vector(v: Vector3) -> Vector3:
	return Vector3(v.x,v.z,-v.y)

func point(v: Vector3) -> Vector3:
	return godot_vector(v) / scale_units

func section(tag: String) -> StreamPeerBuffer:
	var s := StreamPeerBuffer.new()
	s.data_array = sections[tag].bytes
	return s

func attach(parent: Node, node: Node, label: String) -> void:
	node.name = label
	parent.add_child(node)
	node.owner = world

func read_header(bytes: PackedByteArray) -> bool:
	if bytes.size() < 96 or bytes.slice(0,4).get_string_from_ascii() != "FTEW": return false
	var s := StreamPeerBuffer.new()
	s.data_array = bytes;s.seek(4)
	if s.get_u32() != 1 or s.get_u32() != bytes.size() or s.get_u32() != 3: return false
	var offset := 96
	for tag in ["MATL","MESH","INST","COLL","ENTS"]:
		if s.get_data(4)[1].get_string_from_ascii() != tag: return false
		var start := s.get_u32()
		var length := s.get_u32()
		var count := s.get_u32()
		if start != offset or start+length > bytes.size(): return false
		sections[tag] = {"bytes":bytes.slice(start,start+length),"count":count}
		offset += length
	return offset == bytes.size()

func read_entities() -> void:
	var lump: PackedByteArray = sections.ENTS.bytes
	if lump.is_empty() or lump[-1] != 0: error("Unterminated entity lump.");return
	var blocks := RegEx.new()
	blocks.compile("\\{([^{}]*)\\}")
	var pairs := RegEx.new()
	pairs.compile('"([^"\\n]+)"\\s+"([^"\\n]*)"')
	var records := blocks.search_all(lump.slice(0,-1).get_string_from_utf8())
	if records.size() != 5: error("Expected worldspawn, two spawns, and two ladders.");return
	var entity_group := Node3D.new()
	attach(world,entity_group,"Entities")
	for i in range(records.size()):
		var props: Dictionary[String,String] = {}
		for match_pair in pairs.search_all(records[i].get_string(1)):
			props[match_pair.get_string(1)] = match_pair.get_string(2)
		var classname := props.get("classname","") as String
		if i == 0:
			if classname != "worldspawn": error("Missing worldspawn.");return
			world.world_properties = props
			world.title = props.get("message","Alley")
			world.native_sky = props.get("skyname",props.get("sky",""))
			continue
		if classname not in ["info_player_deathmatch","func_ladder"]:
			error("Unsupported Alley entity: " + classname);return
		var node := Entity.new()
		node.classname = classname
		node.entity_id = props.get("targetname", "alley_entity_%d" % i)
		var origin_parts: PackedFloat64Array = props.get("origin","0 0 0").split_floats(" ",false)
		node.position = point(Vector3(origin_parts[0],origin_parts[1],origin_parts[2]))
		var yaw := float(props.get("angle","0"))
		if props.has("angles"):
			var angles := props.angles.split_floats(" ",false)
			if angles[0] != 0 or angles[2] != 0: error("Unexpected pitched/rolled Alley entity.");return
			yaw = angles[1]
		node.rotation.y = deg_to_rad(yaw - 90.0)
		if props.has("model"):
			var model := int(props.model.trim_prefix("*"))
			if model not in [1,2]: error("Unexpected inline model.");return
			model_entities[model] = node
			node.rotation = Vector3.ZERO
		for key in ["classname","origin","angle","angles","model","targetname"]: props.erase(key)
		node.properties = props
		attach(entity_group,node,("SpawnRed" if i == 1 else "SpawnBlue") if classname == "info_player_deathmatch" else "Ladder%d" % (i-2))

func read_materials() -> Array[StandardMaterial3D]:
	var results: Array[StandardMaterial3D] = []
	var s := section("MATL")
	var diffuse := RegEx.new()
	diffuse.compile("(?im)^\\s*diffusemap\\s+(\\S+)")
	for i in range(sections.MATL.count):
		var length := s.get_u32()
		var path: String = s.get_data(length)[1].get_string_from_ascii()
		if not path.begins_with("textures/fteworld/duel_alley/") or path.contains(".."):
			error("Unexpected native material path.");return results
		native_materials.append(path)
		var text := FileAccess.get_file_as_string("res://../base/" + path + ".mat")
		var matched := diffuse.search(text)
		if matched == null: error("Missing diffuse texture for " + path);return results
		var texture_path := matched.get_string(1)
		if texture_path.contains("..") or not texture_path.begins_with("textures/"):
			error("Invalid diffuse texture path.");return results
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://../base/" + texture_path))
		if img == null: error("Unreadable texture: " + texture_path);return results
		img.generate_mipmaps()
		var texture := ImageTexture.create_from_image(img)
		var asset := ASSETS.path_join("%02d_%s.res" % [i,texture_path.get_file().get_basename()])
		if ResourceSaver.save(texture,asset,ResourceSaver.FLAG_COMPRESS) != OK:
			error("Could not save editor texture.");return results
		var material := StandardMaterial3D.new()
		material.resource_name = texture_path.get_file().get_basename()
		material.albedo_texture = load(asset)
		material.vertex_color_use_as_albedo = true
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if text.contains("MASK=0.5"):
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold = 0.5
		results.append(material)
	return results

func read_meshes(materials: Array[StandardMaterial3D]) -> void:
	var s := section("MESH")
	for i in range(sections.MESH.count):
		var mat := s.get_u32()
		var nv := s.get_u32()
		var ni := s.get_u32()
		var vertices := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		var normals := PackedVector3Array()
		for j in range(nv):
			vertices.append(point(vector(s)))
			uvs.append(Vector2(s.get_float(),s.get_float()))
			colors.append(Color(s.get_float(),s.get_float(),s.get_float(),s.get_float()))
			normals.append(Vector3.ZERO)
		var indices := PackedInt32Array()
		for j in range(ni): indices.append(s.get_u32())
		for j in range(0,ni,3):
			var a := indices[j];var b := indices[j+1];var c := indices[j+2]
			var n := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a]).normalized()
			for k in [a,b,c]: normals[k] += n
		for j in range(nv): normals[j] = normals[j].normalized()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices;arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colors;arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(0,materials[mat])
		mesh_resources.append(mesh);mesh_materials.append(mat)
	var group := Node3D.new()
	attach(world,group,"Geometry")
	s = section("INST")
	for i in range(sections.INST.count):
		var mesh_id := s.get_u32();var model := s.get_u32();var flags := s.get_u32()
		if model != 0: error("Alley import expects visible geometry in world model zero.");return
		var x := vector(s);var y := vector(s);var z := vector(s);var origin := vector(s)
		var transform := Transform3D(Basis(godot_vector(x),godot_vector(z),-godot_vector(y)),point(origin))
		var node := WorldMesh.new()
		node.mesh = mesh_resources[mesh_id]
		node.fte_material = native_materials[mesh_materials[mesh_id]]
		node.export_mode = {1:1,2:2,3:0}[flags]
		node.transform = transform
		attach(group,node,"Surface_%02d_%s" % [i,node.mesh.surface_get_material(0).resource_name])

func read_colliders() -> void:
	var group := StaticBody3D.new()
	attach(world,group,"SolidCollision")
	var s := section("COLL")
	for i in range(sections.COLL.count):
		var model := s.get_u32();var contents := s.get_u32()
		var mins := vector(s);var maxs := vector(s)
		var count := s.get_u32()
		if contents != 1 or count < 4 or count > 64: error("Invalid convex collider.");return
		# Center individual volumes so their editor transform handles are useful.
		var center := point((mins+maxs)*0.5)
		var planes: Array[Plane] = []
		for j in range(count):
			var n := godot_vector(vector(s))
			planes.append(Plane(n,s.get_float()/scale_units - n.dot(center)))
		var shape := ConvexShape.new()
		shape.planes = planes
		if shape.points.size() < 4: error("Collider %d produced no convex hull." % i);return
		var node := CollisionShape3D.new()
		node.shape = shape;node.position = center
		attach(group if model == 0 else model_entities[model],node,"Volume_%03d" % i)

func run() -> void:
	if FileAccess.file_exists(DEST):
		push_error("Scene already exists; preserve editor changes. Remove/rename it explicitly before reconverting.")
		quit(1);return
	scale_units = float(ProjectSettings.get_setting("stiletto/units_per_meter",32.0))
	if not read_header(FileAccess.get_file_as_bytes(SOURCE)):
		push_error("Invalid or unexpected Alley FTEW header.");quit(1);return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ASSETS))
	world = World.new();world.name = "DuelAlley";world.map_name = "duel_alley"
	root.add_child(world)
	read_entities()
	if failure.is_empty():
		var materials := read_materials()
		if failure.is_empty(): read_meshes(materials)
	if failure.is_empty(): read_colliders()
	if not failure.is_empty(): push_error(failure);world.free();quit(1);return
	var environment_node := WorldEnvironment.new()
	environment_node.environment = Environment.new()
	environment_node.environment.background_mode = Environment.BG_COLOR
	environment_node.environment.background_color = Color(0.15,0.18,0.22)
	environment_node.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	attach(world,environment_node,"EditorEnvironment")
	var camera := Camera3D.new()
	attach(world,camera,"OverviewCamera")
	camera.position = point(Vector3(1000,-1700,1100))
	camera.look_at(point(Vector3(0,48,-500)),Vector3.UP)
	camera.current = true;camera.far = 500.0
	var packed := PackedScene.new()
	if packed.pack(world) != OK or ResourceSaver.save(packed,DEST) != OK:
		push_error("Could not save Alley scene.");world.free();quit(1);return
	world.free()
	# Reload from disk: catches resource ownership/serialization problems.
	world = (load(DEST) as PackedScene).instantiate();root.add_child(world)
	await process_frame
	var result: Dictionary = Exporter.new().export_world(world,ProjectSettings.globalize_path(OUTPUT))
	print(JSON.stringify(result))
	var report := FileAccess.open(OUTPUT.path_join("import-report.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify(result,"  "));report.close()
	world.free();quit(0 if result.get("ok",false) else 1)
