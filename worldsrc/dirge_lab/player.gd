@tool
extends Node3D
## Selected reconstructed FED windows. This node is a Godot research fixture,
## not an FTEWorldMesh export or a complete FED interpreter.

@export_range(0, 3) var sample_index: int = 0
@export var preview_tick: int = 48
var data: Dictionary = {}
var sample: Dictionary = {}
var meshes: Array[MeshInstance3D] = []
var rig: Node3D
var camera: Camera3D
var clock_tick: float = 0.0
var playing: bool = true
var repeat_preview: bool = true
var rate: float = 30.0
var tick_slider: HSlider
var status_label: Label
var note_label: Label
var orbit: float = 0.0
var elevation: float = 1.0
var sample_picker: OptionButton

const SHADER_BODY = """
uniform sampler2D source_texture : filter_linear, REPEAT_MODE;
uniform vec4 unit_rgba = vec4(128.0);
uniform vec2 uv_scroll = vec2(0.0);
varying vec4 gs_vertex;
void vertex() {
    gs_vertex = floor(clamp(COLOR * 255.0 * unit_rgba / 128.0, vec4(0.0), vec4(255.0)));
}
void fragment() {
    vec4 texel = texture(source_texture, UV + uv_scroll);
    vec3 rgb = clamp(texel.rgb * gs_vertex.rgb / 128.0, vec3(0.0), vec3(1.0));
    float alpha = texel.a * gs_vertex.a / 128.0;
    if (alpha <= 0.0) discard;
    OUTPUT_COLOR
}
"""

func _ready() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://assets/dirge_lab/effects.json"))
	if not parsed is Dictionary:
		push_error("Missing or invalid recovered effect data")
		return
	data = parsed
	rig = Node3D.new()
	rig.name = "RecoveredEffect"
	add_child(rig)
	camera = Camera3D.new()
	camera.name = "StudyCamera"
	camera.position = Vector3(0, 1.2, 4.5)
	camera.near = 0.01
	add_child(camera)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	if not Engine.is_editor_hint():
		_build_controls()
	select_sample(sample_index)
	apply_tick(mini(preview_tick, int(sample.duration)-1))
	if "--dirge-qa" in OS.get_cmdline_user_args():
		playing = false
		call_deferred("_capture_qa")

func _build_controls() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 24
	panel.offset_top = 20
	panel.offset_right = -24
	layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = "DIRGE  /  Recovered effect lab"
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	var picker := OptionButton.new()
	sample_picker = picker
	for entry in data.samples:
		picker.add_item(entry.label)
	picker.selected = sample_index
	picker.item_selected.connect(select_sample)
	row.add_child(picker)
	var play := Button.new()
	play.text = "Pause"
	play.pressed.connect(func():
		playing = not playing
		play.text = "Pause" if playing else "Play"
	)
	row.add_child(play)
	var restart := Button.new()
	restart.text = "Restart"
	restart.pressed.connect(func(): clock_tick = 0.0; apply_tick(0))
	row.add_child(restart)
	var repeat := CheckButton.new()
	repeat.text = "Repeat preview"
	repeat.button_pressed = true
	repeat.toggled.connect(func(value: bool): repeat_preview = value)
	row.add_child(repeat)
	var rate_label := Label.new()
	rate_label.text = "Preview ticks/sec"
	row.add_child(rate_label)
	var speed := SpinBox.new()
	speed.min_value = 1; speed.max_value = 120; speed.value = rate
	speed.value_changed.connect(func(value: float): rate = value)
	row.add_child(speed)
	tick_slider = HSlider.new()
	tick_slider.step = 1
	tick_slider.custom_minimum_size.y = 24
	tick_slider.value_changed.connect(func(value: float): clock_tick = value; apply_tick(int(value)))
	column.add_child(tick_slider)
	status_label = Label.new()
	column.add_child(status_label)
	note_label = Label.new()
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.custom_minimum_size.x = 700
	column.add_child(note_label)
	var footer := Label.new()
	footer.text = "Drag to orbit · Wheel to zoom   |   Static reconstruction · No original-game frame comparison"
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	footer.position = Vector2(24, -40)
	layer.add_child(footer)

func select_sample(index: int) -> void:
	sample_index = index
	sample = data.samples[index]
	clock_tick = 0
	for old in meshes:
		rig.remove_child(old)
		old.queue_free()
	meshes.clear()
	for batch in sample.batches:
		var vertices := PackedVector3Array()
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		for v in batch.vertices: vertices.append(_vec3(v))
		for c in batch.colors: colors.append(Color(c[0]/255.0, c[1]/255.0, c[2]/255.0, c[3]/255.0))
		for uv in batch.uvs: uvs.append(Vector2(uv[0], uv[1]))
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := ShaderMaterial.new()
		var shader := Shader.new()
		var blend := "blend_add" if sample.blend == "additive" else "blend_mix"
		var depth := "depth_draw_always" if sample.depth_write else "depth_draw_never"
		var body := SHADER_BODY.replace("REPEAT_MODE", "repeat_enable" if sample.repeat_texture else "repeat_disable")
		body = body.replace("OUTPUT_COLOR", "ALBEDO = rgb * alpha; ALPHA = 1.0;" if sample.blend == "additive" else "ALBEDO = rgb; ALPHA = clamp(alpha, 0.0, 1.0);")
		shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled, %s, %s;\n" % [blend, depth] + body
		material.shader = shader
		# Exact PNG payload accompanies its provenance in the JSON. This avoids
		# import-cache dependencies and preserves the extracted palette bytes.
		var image := Image.new()
		var decode_error := image.load_png_from_buffer(Marshalls.base64_to_raw(batch.png_base64))
		if decode_error != OK or image.is_empty():
			push_error("Could not decode recovered texture: " + batch.texture)
			return
		material.set_shader_parameter("source_texture", ImageTexture.create_from_image(image))
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(instance)
		meshes.append(instance)
	var lo := _vec3(sample.bounds_min)
	var hi := _vec3(sample.bounds_max)
	var size := hi - lo
	var display_scale := 4.6 / maxf(size.length(), 0.001)
	rig.scale = Vector3.ONE * display_scale
	rig.position = -(lo + hi) * 0.5 * display_scale + Vector3(0, -0.25, 0)
	# Planar meshes can be edge-on from the usual Z view. Face their thinnest axis.
	if size.x < size.y * 0.2 and size.x < size.z * 0.2:
		orbit = PI * 0.5
	else:
		orbit = 0.25
	elevation = 3.2 if size.y < size.x * 0.3 and size.y < size.z * 0.3 else 1.0
	_camera_orbit()
	if tick_slider:
		sample_picker.selected = index
		tick_slider.max_value = int(sample.duration)-1
		tick_slider.set_value_no_signal(0)
		note_label.text = sample.note + "  Scene placement omitted; each effect fitted to view. Chosen seed: 1."
	apply_tick(0)

func apply_tick(tick: int) -> void:
	if sample.is_empty(): return
	tick = clampi(tick, 0, int(sample.duration)-1)
	var frame: Dictionary = sample.frames[tick]
	for item in meshes: item.visible = not frame.draws.is_empty()
	if not frame.draws.is_empty():
		var draw: Dictionary = frame.draws[0]
		var cols: Array = draw.basis
		var transform_value := Transform3D(Basis(_vec3(cols[0]), _vec3(cols[1]), _vec3(cols[2])), _vec3(draw.position))
		for i in meshes.size():
			meshes[i].transform = transform_value
			var c: Array = draw.rgba
			meshes[i].material_override.set_shader_parameter("unit_rgba", Vector4(c[0],c[1],c[2],c[3]))
			meshes[i].material_override.set_shader_parameter("uv_scroll", Vector2(draw.uv_offsets[i][0],draw.uv_offsets[i][1]))
	if tick_slider:
		tick_slider.set_value_no_signal(tick)
		status_label.text = "Tick %d / %d   ·   %s   ·   %s" % [tick, int(sample.duration)-1, sample.blend.replace("_", " "), "Waiting / finished" if frame.draws.is_empty() else "Drawing"]

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or sample.is_empty() or not playing: return
	clock_tick += delta * rate
	if clock_tick >= float(sample.duration):
		if repeat_preview: clock_tick = fmod(clock_tick, float(sample.duration))
		else: clock_tick = float(sample.duration)-1; playing = false
	apply_tick(int(clock_tick))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		orbit -= event.relative.x * 0.01
		_camera_orbit()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: camera.position *= 0.9
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: camera.position *= 1.1

func _camera_orbit() -> void:
	camera.position = Vector3(sin(orbit)*4.0, elevation, cos(orbit)*4.0)
	camera.look_at(Vector3.ZERO)

func _vec3(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])

func _capture_qa() -> void:
	var args := OS.get_cmdline_user_args()
	var output := args[args.find("--dirge-qa")+1]
	DirAccess.make_dir_recursive_absolute(output)
	for i in data.samples.size():
		select_sample(i)
		for tick in [5, 20, 48, 90]:
			if tick >= int(sample.duration): continue
			apply_tick(tick)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var error := get_viewport().get_texture().get_image().save_png(output.path_join("%s-%03d.png" % [sample.id,tick]))
			if error != OK: push_error("Could not save render")
	print("DIRGE_RENDER_QA_COMPLETE")
	get_tree().quit()
