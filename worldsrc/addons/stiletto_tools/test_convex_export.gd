extends SceneTree
const Exporter = preload("exporter.gd")
const World = preload("nodes/world.gd")
const ConvexShape = preload("nodes/convex_shape.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := World.new()
	world.map_name = "convex_export_probe"
	root.add_child(world)
	var body := StaticBody3D.new()
	world.add_child(body)
	var volume := CollisionShape3D.new()
	body.add_child(volume)
	var shape := ConvexShape.new()
	var planes: Array[Plane] = []
	for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
		for sign_value in [-1,1]: planes.append(Plane(axis*sign_value,1.0))
	shape.planes = planes
	volume.shape = shape
	volume.position = Vector3(3,4,5)
	volume.rotation = Vector3(0,0.37,0)
	volume.scale = Vector3(-2,1,0.5)
	var compiler := Exporter.new()
	var destination := ProjectSettings.globalize_path("res://build/convex-export-test")
	var result: Dictionary = compiler.export_world(world,destination)
	if not result.ok or result.colliders != 1: failures.append("Transformed convex shape failed to export: " + str(result))
	else:
		var center := compiler.position(volume.global_position)
		var normal: Vector3
		for plane in compiler.colliders[0].planes:
			normal = Vector3(plane[0],plane[1],plane[2])
			if absf(normal.length()-1) > 0.00001: failures.append("Non-unit transformed plane.")
			if normal.dot(center) > plane[3]-0.001: failures.append("Transformed center is outside the convex volume.")
			for p in shape.points:
				if normal.dot(compiler.position(volume.global_transform*p)) > plane[3]+0.002:
					failures.append("Transformed corner is outside the collision hull.")
	volume.disabled = true
	result = compiler.export_world(world,destination)
	if not result.ok or result.colliders != 0: failures.append("Disabled collider must be omitted.")
	volume.disabled = false
	var good_bytes := FileAccess.get_file_as_bytes(destination.path_join("maps/convex_export_probe.ftew"))
	shape.planes = []
	result = compiler.export_world(world,destination)
	if result.ok: failures.append("Empty planes must reject export.")
	if good_bytes != FileAccess.get_file_as_bytes(destination.path_join("maps/convex_export_probe.ftew")):
		failures.append("Failed convex export overwrote the previous map.")
	world.free()
	print(JSON.stringify({"ok":failures.is_empty(),"errors":failures}))
	quit(0 if failures.is_empty() else 1)
