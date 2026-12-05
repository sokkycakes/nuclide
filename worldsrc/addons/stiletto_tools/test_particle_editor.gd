extends SceneTree
const Document = preload("particle_document.gd")
const Editor = preload("particle_editor.gd")
var failed := false
var editor: Control
var output_dir := ""

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, reason: String) -> void:
	if not condition:
		failed = true
		push_error("PARTICLE_EDITOR_TEST: " + reason)

func run() -> void:
	output_dir = ProjectSettings.globalize_path("res://build/particle_editor")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var original := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../base/particles/vfx_zoo.cfg"))
	var doc := Document.new()
	check(doc.parse(original), "zoo parses")
	check(doc.effects().size() == 4 and doc.blocks.size() == 15, "all four effects and all layers parsed")
	check(doc.text == original, "unmodified round trip preserves every byte of decoded text")
	var complex := "// leading\nr_part test\n{\n rgbf 1 0 0 // color\n mystery_keep 23\n shader custom\n {\n  { map foo } // nested\n }\n}\n// tail\nr_part +test\n{\n count 2\n}\nr_part +test\n{\n count 3\n}\n"
	check(doc.parse(complex), "nested shader parses")
	doc.set_line(0, 1, "rgbf 0 1 0")
	check(doc.text.contains("rgbf 0 1 0 // color") and doc.text.contains("mystery_keep 23") and doc.text.contains("{ map foo }"), "editing preserves comments and unsupported content")
	doc.remove_layer(0)
	check(doc.blocks[0].name == "test" and doc.blocks[1].name == "+test", "removing base promotes only next layer")
	check(not doc.parse("r_part broken\n{\n count 1\n"), "unbalanced block rejected")
	check(doc.parse("/*\nr_part fake\n{\n}\n*/\nr_part real\n{\n count 1\n}\n") and doc.blocks.size() == 1, "commented effects are not imported")
	check(doc.parse("exec other.cfg\nr_part test\n{\n count 1\n}\n") and doc.preview_script("test", "test").is_empty(), "unsupported top-level commands are reported rather than approximated")
	root.size = Vector2i(1420, 940)
	editor = Editor.new()
	root.add_child(editor)
	editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	editor.select_effect("energy")
	check(editor.layers_list.item_count == 4, "effect selection populates its layers")
	editor.duplicate_layer()
	check(editor.document.layers("energy").size() == 5, "duplicate UI action")
	editor.undo()
	check(editor.document.text == original, "undo restores original zoo without saving")
	editor.redo()
	check(editor.document.layers("energy").size() == 5, "redo restores layer")
	editor.undo()
	editor.select_effect("fire")
	editor.interval_control.value = 0.055
	editor.group_choice.select(4)
	editor.rebuild_properties()
	editor.start_preview()
	check(editor.preview.is_running(), "native preview launched: " + editor.message.text)
	if editor.preview.is_running():
		var competing := preload("particle_preview.gd").new()
		check(not competing.start("r_part bad {}\n"), "another editor cannot overwrite a live preview session")
		var deadline := Time.get_ticks_msec() + 30000
		while editor.preview.captured < 12 and Time.get_ticks_msec() < deadline:
			await create_timer(0.1).timeout
		check(editor.preview.captured >= 12, "native frame transport arrived")
		if editor.preview_image.texture != null:
			editor.preview_image.texture.get_image().save_png(output_dir.path_join("fire_native.png"))
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output_dir.path_join("editor.png"))
		# Deliberately simple stationary effects give a decisive native color test.
		editor.document.parse("r_part probe\n{\n type normal\n texture textures/vfx_zoo/glow\n blend add\n count 1\n scale 220\n scalefactor 1\n die 0.15\n rgbf 1 0 0\n alpha 1\n}\n")
		editor.effect = "probe"
		editor.layer = 0
		editor.raw_dirty = false
		editor.preview.interval = 0.05
		editor.rebuild()
		editor.update_preview()
		await create_timer(2).timeout
		var red := image_channel(0)
		var color_line := 0
		var lines: PackedStringArray = editor.document.blocks[0].body.split("\n")
		for i in lines.size():
			if lines[i].strip_edges().begins_with("rgbf "): color_line = i
		editor.group_choice.select(0)
		editor.rebuild_properties()
		var pickers: Array[Node] = editor.properties.find_children("*", "ColorPickerButton", true, false)
		check(pickers.size() == 1, "native color field has a visual picker")
		if not pickers.is_empty(): pickers[0].color_changed.emit(Color(0,1,0))
		await create_timer(2).timeout
		var green := image_channel(1)
		check(red > 0.05 and green > 0.05, "live edit reaches native renderer (red=%f green=%f)" % [red, green])
		# The control file also reaches the client without relaunching it.
		editor.preview.emitting = false
		editor.control_changed()
		await create_timer(1).timeout
		check(image_channel(1) < green * 0.5, "stop emission lets live particles expire")
		# A native OBJ fixture exercises the separate model/temporary-entity path.
		var model_path: String = editor.preview.runtime.path_join("base/data/stiletto_particle_preview/model_probe.obj")
		var model_file := FileAccess.open(model_path, FileAccess.WRITE)
		model_file.store_string("v -20 -20 -20\nv 20 -20 -20\nv 20 20 -20\nv -20 20 -20\nv -20 -20 20\nv 20 -20 20\nv 20 20 20\nv -20 20 20\nvt 0.5 0.5\nusemtl textures/vfx_zoo/glow\nf 1/1 4/1 3/1 2/1\nf 5/1 6/1 7/1 8/1\nf 1/1 2/1 6/1 5/1\nf 2/1 3/1 7/1 6/1\nf 3/1 4/1 8/1 7/1\nf 4/1 1/1 5/1 8/1\n")
		model_file.close()
		editor.document.parse("r_part model_probe\n{\n count 1\n model \"data/stiletto_particle_preview/model_probe.obj\" frame=0 framerate=1 scalemin=1 scalemax=1 alpha=1 r=1 g=0 b=0 fullbright\n}\n")
		editor.effect = "model_probe"
		editor.layer = 0
		editor.group_choice.select(editor.group_choice.item_count-1)
		editor.rebuild()
		editor.preview.emitting = true
		editor.interval_control.value = 0.15
		editor.update_preview()
		await create_timer(2).timeout
		var small_count := model_pixels()
		check(small_count > 40, "native model particle is visible, not just sprite particles")
		var model_fields: Array[Node] = editor.properties.find_children("*", "SpinBox", true, false)
		for field in model_fields:
			if field.get_meta("model_option", "") in ["scalemin", "scalemax"]: field.value = 1.8
		await create_timer(2).timeout
		var large_count := model_pixels()
		check(large_count > small_count * 1.8, "model scale controls reach native renderer (%d -> %d pixels)" % [small_count, large_count])
		if editor.preview_image.texture != null: editor.preview_image.texture.get_image().save_png(output_dir.path_join("model_native.png"))
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output_dir.path_join("model_editor.png"))
		editor.stop_preview()
		check(not editor.preview.is_running(), "Stop terminates owned renderer")
	# Save and external-change protection exercise actual disk publication.
	var saved_path: String = output_dir.path_join("test_effects.cfg")
	editor.save_to(saved_path)
	check(FileAccess.get_file_as_string(saved_path) == editor.document.text and not editor.dirty, "save publishes exact native document")
	var external := FileAccess.open(saved_path, FileAccess.WRITE)
	external.store_string("// external change\n")
	external.close()
	editor.save_file()
	check(FileAccess.get_file_as_string(saved_path) == "// external change\n", "external changes are not overwritten")
	var result := {"ok": not failed, "native_frames": editor.preview.captured, "zoo_unchanged": FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../base/particles/vfx_zoo.cfg")) == original}
	check(result.zoo_unchanged, "preview never writes original zoo file")
	result.ok = not failed
	var report := FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(result, "  "))
	report.close()
	print("PARTICLE_EDITOR_TEST: " + JSON.stringify(result))
	editor.queue_free()
	await process_frame
	quit(1 if failed else 0)

func image_channel(channel: int) -> float:
	if editor.preview_image.texture == null: return 0
	var im: Image = editor.preview_image.texture.get_image()
	im.save_png(output_dir.path_join("probe_%d_%d.png" % [channel, int(editor.preview.emitting)]))
	var total := 0.0
	for y in range(im.get_height()/2-25, im.get_height()/2+25):
		for x in range(im.get_width()/2-25, im.get_width()/2+25):
			var color := im.get_pixel(x, y)
			total += color[channel] - color[2]
	return total / 2500.0

func model_pixels() -> int:
	if editor.preview_image.texture == null: return 0
	var im: Image = editor.preview_image.texture.get_image()
	var pixels := 0
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x,y)
			if c.r > 0.15 and c.r > c.g*1.8 and c.r > c.b*1.8: pixels += 1
	return pixels
