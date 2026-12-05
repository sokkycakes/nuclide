@tool
extends Node2D
## Original section-4 animation. The owner supplies age and world placement.
@export var age_ticks: float = 0.0:
	set(value):
		age_ticks = value
		queue_redraw()
@export var source_scale: float = 0.15:
	set(value):
		source_scale = value
		queue_redraw()
@export_range(-1, 3) var layer_filter: int = -1:
	set(value):
		layer_filter = value
		queue_redraw()
var sequence: Dictionary
var atlas: ImageTexture

func _ready() -> void:
	var folder: String = get_script().resource_path.get_base_dir()
	sequence = JSON.parse_string(FileAccess.get_file_as_string(folder + "/sequence.json"))
	var image := Image.new()
	assert(image.load_png_from_buffer(FileAccess.get_file_as_bytes(folder + "/atlas_raw.png")) == OK)
	atlas = ImageTexture.create_from_image(image)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded, blend_add;
varying vec4 gs_tint;
void vertex() { gs_tint = COLOR; }
void fragment() {
    vec4 texel = texture(TEXTURE, UV);
    COLOR.rgb = clamp(texel.rgb * gs_tint.rgb * (255.0 / 128.0), vec3(0.0), vec3(1.0));
    COLOR.a = texel.a * gs_tint.a * (255.0 * 255.0 / (128.0 * 128.0));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()

func current_frame() -> Dictionary:
	if sequence.is_empty() or age_ticks < 0.0 or age_ticks >= float(sequence.duration):
		return {}
	for frame: Dictionary in sequence.frames:
		if age_ticks < float(frame.end):
			return frame
	return {}

func _draw() -> void:
	var frame := current_frame()
	if frame.is_empty() or atlas == null:
		return
	for layer: int in range(frame.quads.size()):
		if layer_filter >= 0 and layer_filter != layer:
			continue
		var q: Dictionary = frame.quads[layer]
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		for i: int in [0, 1, 3, 2]:
			points.append(Vector2(q.xy[i][0], q.xy[i][1]) * source_scale)
			uvs.append(Vector2(q.uv[i][0], q.uv[i][1]))
			colors.append(Color(q.rgba[0]/255.0, q.rgba[1]/255.0, q.rgba[2]/255.0, q.rgba[3]/255.0))
		draw_polygon(points, colors, uvs, atlas)
