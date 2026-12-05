extends SceneTree
const Exporter = preload("exporter.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition: failures.append(message)

func run() -> void:
	var scene := (load("res://maps/duel_alley.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var camera := scene.get_node("OverviewCamera") as Camera3D
	var original := camera.transform
	var compiler := Exporter.new()
	var output := ProjectSettings.globalize_path("res://build/overview-camera")
	for rotation_value in [camera.rotation, Vector3(0.3, -0.8, 0.5), Vector3(PI/2, 0, 0), Vector3(-PI/2, 0.7, -0.4)]:
		camera.rotation = rotation_value
		var result: Dictionary = compiler.export_world(scene,output)
		check(result.ok,"Export failed: " + str(result))
		var records := compiler.entities.filter(func(e): return e.classname == "info_intermission")
		check(records.size() == 1,"Expected one native waiting camera.")
		if records.size() != 1: continue
		var parts: PackedStringArray = records[0].angles.split(" ")
		var p := deg_to_rad(float(parts[0]));var y := deg_to_rad(float(parts[1]));var r := deg_to_rad(float(parts[2]))
		# Quake AngleVectors: verify both forward and up, including camera roll.
		var forward := Vector3(cos(p)*cos(y),cos(p)*sin(y),-sin(p))
		var up := Vector3(cos(r)*sin(p)*cos(y)+sin(r)*sin(y),cos(r)*sin(p)*sin(y)-sin(r)*cos(y),cos(r)*cos(p))
		check(forward.distance_to(compiler.position(-camera.global_basis.z).normalized())<0.00001,"Camera forward changed.")
		check(up.distance_to(compiler.position(camera.global_basis.y).normalized())<0.00001,"Camera roll changed.")
		check(records[0].origin == compiler.vec_text(compiler.position(camera.global_position)),"Camera position changed.")
	camera.transform = original
	camera.name = "OtherCamera"
	compiler.export_world(scene,output)
	check(compiler.entities.filter(func(e): return e.classname == "info_intermission").is_empty(),"Ordinary preview cameras must not become waiting cameras.")
	camera.name = "OverviewCamera"
	var group := Node3D.new();scene.add_child(group)
	var duplicate_camera := Camera3D.new();duplicate_camera.name="OverviewCamera";group.add_child(duplicate_camera)
	var previous := FileAccess.get_file_as_bytes(output.path_join("maps/duel_alley.ftew"))
	check(not compiler.export_world(scene,output).ok,"Ambiguous cameras must reject export.")
	check(previous == FileAccess.get_file_as_bytes(output.path_join("maps/duel_alley.ftew")),"Failed export replaced the existing map.")
	group.set_meta("fte_ignore",true)
	check(compiler.export_world(scene,output).ok,"Ignored cameras should not make the view ambiguous.")
	group.free()
	check(compiler.export_world(scene,ProjectSettings.globalize_path("res://build/duel_alley_godot")).ok,"Alley staging export failed.")
	if failures.is_empty() and OS.get_cmdline_user_args().has("--publish"):
		check(compiler.export_world(scene,ProjectSettings.globalize_path("res://../base")).ok,"Alley publish failed.")
	print(JSON.stringify({"ok":failures.is_empty(),"errors":failures}))
	scene.free();quit(0 if failures.is_empty() else 1)
