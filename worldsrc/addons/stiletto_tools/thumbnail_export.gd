@tool
extends RefCounted
## Render an authored overview independently of editor cameras and gizmos.
const SIZE = Vector2i(1044, 350)
const DIRECTORY = "data/web/lobby-menu/thumbnails"

static func prepare(node: Node) -> void:
	# Duplicating without scripts avoids running map/editor logic during capture.
	# Audio autoplay is a built-in property and must be disabled separately.
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		node.autoplay = false
	for child in node.get_children(): prepare(child)

static func capture(scene: Node3D, host: Node, output_dir: String) -> Dictionary:
	var cameras := scene.find_children("OverviewCamera", "Camera3D", true, false)
	if cameras.is_empty():
		return {"ok":true,"skipped":true,"reason":"No OverviewCamera; existing lobby thumbnail kept."}
	if cameras.size() != 1:
		return {"ok":false,"error":"Use exactly one Camera3D named OverviewCamera for the lobby thumbnail."}
	if DisplayServer.get_name() == "headless":
		return {"ok":false,"error":"Lobby thumbnail needs a rendering display. Export from the Godot editor."}
	var map_name: String = scene.map_name
	if not map_name.is_valid_identifier() or map_name.length() > 32:
		return {"ok":false,"error":"Invalid map name for lobby thumbnail."}
	var camera_path := scene.get_path_to(cameras[0])
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var copy := scene.duplicate(0) as Node3D
	copy.process_mode = Node.PROCESS_MODE_DISABLED
	prepare(copy)
	host.add_child(viewport)
	viewport.add_child(copy)
	var camera := copy.get_node(camera_path) as Camera3D
	camera.make_current()
	# Allow visual instances, environment, and shaders to reach the renderer.
	for i in range(4): await host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.free()
	if image == null or image.is_empty():
		return {"ok":false,"error":"OverviewCamera returned no thumbnail pixels."}
	var relative := DIRECTORY.path_join(map_name + ".png")
	var destination := output_dir.path_join(relative)
	if DirAccess.make_dir_recursive_absolute(destination.get_base_dir()) != OK:
		return {"ok":false,"error":"Cannot create lobby thumbnail directory."}
	# Keep the last good image if capture or publication fails.
	var temporary := destination + ".tmp.png"
	var saved := image.save_png(temporary)
	if saved == OK: saved = DirAccess.rename_absolute(temporary,destination)
	if saved != OK:
		if FileAccess.file_exists(temporary): DirAccess.remove_absolute(temporary)
		return {"ok":false,"error":"Cannot save lobby thumbnail: " + error_string(saved)}
	# WinCairo's embedded image loader reliably decodes in-document data URLs.
	# Keep a per-map script pack so new exports need no lobby bundle rebuild.
	var data_path := DIRECTORY.path_join(map_name + ".js")
	var data_destination := output_dir.path_join(data_path)
	var data_file := FileAccess.open(data_destination + ".tmp",FileAccess.WRITE)
	if data_file == null: return {"ok":false,"error":"Cannot write lobby thumbnail image data."}
	var image_data := "data:image/png;base64," + Marshalls.raw_to_base64(image.save_png_to_buffer())
	data_file.store_string("window.FTE_LOBBY_THUMBNAILS = window.FTE_LOBBY_THUMBNAILS || {};\nwindow.FTE_LOBBY_THUMBNAILS[%s] = %s;\n" % [JSON.stringify(map_name),JSON.stringify(image_data)])
	data_file.close()
	saved = DirAccess.rename_absolute(data_destination + ".tmp",data_destination)
	if saved != OK:
		DirAccess.remove_absolute(data_destination + ".tmp")
		return {"ok":false,"error":"Cannot publish lobby thumbnail image data: " + error_string(saved)}
	return {"ok":true,"path":relative,"data_path":data_path,"width":SIZE.x,"height":SIZE.y}
