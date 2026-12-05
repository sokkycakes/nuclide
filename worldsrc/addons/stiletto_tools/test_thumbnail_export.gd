extends SceneTree
const Thumbnail = preload("thumbnail_export.gd")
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
	var output := ProjectSettings.globalize_path("res://build/thumbnail-export")
	var result: Dictionary = await Thumbnail.capture(scene,root,output)
	check(result.get("ok",false) and result.has("path"),"Overview capture failed: " + str(result))
	var path := output.path_join(Thumbnail.DIRECTORY).path_join("duel_alley.png")
	var first := FileAccess.get_file_as_bytes(path)
	var image := Image.load_from_file(path)
	check(image != null and image.get_size() == Thumbnail.SIZE,"Thumbnail dimensions must match the lobby panel.")
	check(camera.transform == original and camera.current,"Capture must leave the source camera unchanged.")
	camera.rotate_y(0.3)
	result = await Thumbnail.capture(scene,root,output)
	check(result.get("ok",false),"Second capture failed.")
	check(first != FileAccess.get_file_as_bytes(path),"Changing OverviewCamera must change the image.")
	camera.transform = original
	camera.name = "OtherCamera"
	var previous := FileAccess.get_file_as_bytes(path)
	result = await Thumbnail.capture(scene,root,output)
	check(result.get("ok",false) and result.get("skipped",false),"Maps without OverviewCamera should skip thumbnail export.")
	check(previous == FileAccess.get_file_as_bytes(path),"Missing camera must preserve the previous thumbnail.")
	camera.name = "OverviewCamera"
	var group := Node3D.new();scene.add_child(group)
	var duplicate_camera := Camera3D.new();duplicate_camera.name = "OverviewCamera";group.add_child(duplicate_camera)
	result = await Thumbnail.capture(scene,root,output)
	check(not result.get("ok",true),"Ambiguous overview cameras must not choose an arbitrary shot.")
	check(previous == FileAccess.get_file_as_bytes(path),"Failed capture must preserve the previous thumbnail.")
	group.free()
	result = await Thumbnail.capture(scene,root,output)
	check(result.get("ok",false),"Restored camera failed to capture.")
	if failures.is_empty() and OS.get_cmdline_user_args().has("--publish"):
		result = await Thumbnail.capture(scene,root,ProjectSettings.globalize_path("res://../base"))
		check(result.get("ok",false),"Publishing the Alley lobby thumbnail failed.")
	print(JSON.stringify({"ok":failures.is_empty(),"errors":failures,"thumbnail":result}))
	var report := FileAccess.open(output.path_join("result.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"ok":failures.is_empty(),"errors":failures,"thumbnail":result},"  "));report.close()
	scene.free();quit(0 if failures.is_empty() else 1)
