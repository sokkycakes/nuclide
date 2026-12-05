extends SceneTree

const Exporter = preload("exporter.gd")
const World = preload("nodes/world.gd")
const Entity = preload("nodes/entity.gd")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func add_box(world: Node3D, node_name: String, material: StandardMaterial3D, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	world.add_child(node)
	return node

func run() -> void:
	var world := World.new()
	world.map_name = "ftew_alpha_export_test"
	root.add_child(world)
	var pixels := Image.create(2,2,false,Image.FORMAT_RGBA8)
	for i in range(4): pixels.set_pixel(i%2,i/2,Color(.5,.75,1,[0.0,.25,.5,1.0][i]))
	var texture := ImageTexture.create_from_image(pixels)
	var original := texture.get_image().get_data()
	var alpha := StandardMaterial3D.new()
	alpha.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	alpha.albedo_color = Color(.8,.6,1,.5)
	alpha.albedo_texture = texture
	var opaque: StandardMaterial3D = alpha.duplicate()
	opaque.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	var unlit: StandardMaterial3D = alpha.duplicate()
	unlit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_box(world,"Alpha",alpha,Vector3.ZERO,Vector3.ONE)
	add_box(world,"Opaque",opaque,Vector3(3,0,0),Vector3.ONE)
	add_box(world,"UnlitAlpha",unlit,Vector3(6,0,0),Vector3.ONE)
	var body := StaticBody3D.new()
	world.add_child(body)
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	body.add_child(collision)
	var exporter := Exporter.new()
	var destination := ProjectSettings.globalize_path("res://build/alpha-export")
	var result: Dictionary = exporter.export_world(world,destination)
	check(result.ok,"Alpha/opaque/unlit fixture failed: "+str(result))
	check(exporter.materials.size()==3,"Opaque and alpha with identical pixels must have distinct native materials.")
	check(exporter.colliders.size()==1,"Visual transparency removed the authored solid box.")
	if result.ok:
		var lit_path: String = exporter.materials[0]
		var opaque_path: String = exporter.materials[1]
		var unlit_path: String = exporter.materials[2]
		var lit_shader: String = exporter.files[lit_path+".mat"].get_string_from_utf8()
		var opaque_shader: String = exporter.files[opaque_path+".mat"].get_string_from_utf8()
		var unlit_shader: String = exporter.files[unlit_path+".mat"].get_string_from_utf8()
		check(lit_shader.contains("blendfunc gl_src_alpha gl_one_minus_src_alpha") and lit_shader.contains("sort blend"),"Alpha material lacks native straight-alpha blending/sorting.")
		check(lit_shader.contains("program defaultwall#VERTEXLIT") and not lit_shader.contains("depthwrite"),"Lit alpha must retain lighting without opaque depth writes.")
		check(unlit_shader.contains("program unlit") and unlit_shader.contains("blendfunc"),"Unlit alpha must have an explicit blended pass.")
		check(not opaque_shader.contains("blendfunc") and not opaque_shader.contains("sort blend"),"Alpha support changed the opaque material's render mode.")
		check(not lit_shader.contains("nonsolid"),"Glass transparency must not imply nonsolid collision.")
		var exported := Image.new()
		check(exported.load_png_from_buffer(exporter.files[lit_path+".png"])==OK,"Generated alpha PNG cannot be decoded.")
		for i in range(4):
			var expected := pixels.get_pixel(i%2,i/2)*alpha.albedo_color
			var actual := exported.get_pixel(i%2,i/2)
			check(absf(actual.a-expected.a)<.005,"Texture and tint alpha were not multiplied exactly once at pixel "+str(i))
		check(original==texture.get_image().get_data(),"Export mutated the source image.")
		var prior_map := FileAccess.get_file_as_bytes(destination+"/maps/ftew_alpha_export_test.ftew")
		var prior_hash: String = result.sha256
		result = exporter.export_world(world,destination)
		check(result.ok and result.sha256==prior_hash,"Repeating an export changed the material/mesh data.")
		alpha.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
		result = exporter.export_world(world,destination)
		check(not result.ok and str(result.errors).contains("scissor, hash or depth pre-pass"),"Unsupported alpha mode was silently treated as glass.")
		check(prior_map==FileAccess.get_file_as_bytes(destination+"/maps/ftew_alpha_export_test.ftew"),"Failed material validation overwrote the good map.")
		alpha.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		alpha.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		result = exporter.export_world(world,destination)
		check(not result.ok and str(result.errors).contains("Blend Mode Mix"),"Unsupported blend mode was silently flattened.")
		alpha.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		alpha.albedo_texture = null
		alpha.albedo_color = Color(1,1,1,.53333336)
		result = exporter.export_world(world,destination)
		check(result.ok,"Untextured tinted glass failed.")
		if result.ok:
			exported.load_png_from_buffer(exporter.files[exporter.materials[0]+".png"])
			check(absf(exported.get_pixel(0,0).a-.53333336)<.005,"Untextured glass lost tint opacity.")
	world.free()
	if failures.is_empty() and OS.get_cmdline_user_args().has("--runtime-fixture"):
		runtime_fixture()
	print(JSON.stringify({"ok":failures.is_empty(),"checks":checks,"errors":failures}))
	quit(0 if failures.is_empty() else 1)

func runtime_fixture() -> void:
	var world := World.new()
	world.map_name = "ftew_alpha_probe"
	root.add_child(world)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(.15,.15,.15)
	floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_box(world,"Floor",floor_mat,Vector3(0,-.5,2),Vector3(30,1,30))
	# Four blue panes in front of matching red backgrounds: opaque, 50% lit,
	# 50% unlit, and 0% alpha. Vertex-white lighting makes the comparison simple.
	for i in range(4):
		var x: float = (i-1.5)*5
		var back := StandardMaterial3D.new()
		back.albedo_color = Color(1,0,0)
		back.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		add_box(world,"Background"+str(i),back,Vector3(x,3,-4),Vector3(4,6,.5))
		var pane := StandardMaterial3D.new()
		pane.albedo_color = Color(0,0,1,0 if i==3 else .5)
		pane.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if i==0 else BaseMaterial3D.TRANSPARENCY_ALPHA
		if i>=2: pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		add_box(world,"Pane"+str(i),pane,Vector3(x,3,0),Vector3(4,6,.25))
	var start := Entity.new()
	start.classname = "info_player_start"
	start.position = Vector3(0,1.5,15)
	world.add_child(start)
	start.look_at(Vector3(0,1.5,0))
	var result: Dictionary = Exporter.new().export_world(world,ProjectSettings.globalize_path("res://../base"))
	check(result.ok,"Runtime material fixture failed to export: "+str(result))
	world.free()
