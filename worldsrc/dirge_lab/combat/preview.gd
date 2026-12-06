extends Node3D
var data: Dictionary
var sample: Dictionary
var rig: Node3D
var camera: Camera3D
var resources: Array = []
var picker: OptionButton
var slider: HSlider
var status: Label
var notes: Label
var tick := 0.0
var playing := true
var rate := 30.0
var last_tick := -1
var orbit := 0.0
var elevation := 1.0
var current_sample := 0
const BODY = """
uniform sampler2D source_texture : filter_linear, WRAP;
uniform vec4 unit_rgba = vec4(128.0);
uniform vec2 uv_scroll = vec2(0.0);
varying vec4 gs_vertex;
void vertex() { gs_vertex=floor(clamp(COLOR*255.0*unit_rgba/128.0,vec4(0.0),vec4(255.0))); }
void fragment() {
    vec4 texel=texture(source_texture,UV+uv_scroll);
    vec3 rgb=clamp(texel.rgb*gs_vertex.rgb/128.0,vec3(0.0),vec3(1.0));
    float alpha=texel.a*255.0*gs_vertex.a/(128.0*128.0);
    ALBEDO=rgb*alpha;
    ALPHA=1.0;
}
"""

func v3(a: Array) -> Vector3: return Vector3(a[0],a[1],a[2])

func _ready() -> void:
	var folder: String = get_script().resource_path.get_base_dir()
	data=JSON.parse_string(FileAccess.get_file_as_string(folder+"/effects.json"))
	RenderingServer.set_default_clear_color(Color("090e14"))
	for g: Dictionary in data.geometries:
		var group: Array=[]
		for b: Dictionary in g.batches:
			assert(b.blend=="additive")
			var verts:=PackedVector3Array()
			var colors:=PackedColorArray()
			var uvs:=PackedVector2Array()
			for v: Array in b.vertices: verts.append(v3(v))
			for c: Array in b.colors: colors.append(Color(c[0]/255.0,c[1]/255.0,c[2]/255.0,c[3]/255.0))
			for uv: Array in b.uvs: uvs.append(Vector2(uv[0],uv[1]))
			var arrays: Array=[]
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=verts
			arrays[Mesh.ARRAY_COLOR]=colors
			arrays[Mesh.ARRAY_TEX_UV]=uvs
			var mesh:=ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			var shader:=Shader.new()
			shader.code="shader_type spatial;\nrender_mode unshaded,cull_disabled,fog_disabled,blend_add,"+("depth_draw_always" if b.depth_write else "depth_draw_never")+";\n"+BODY.replace("WRAP","repeat_enable" if b.repeat else "repeat_disable")
			var mat:=ShaderMaterial.new()
			mat.shader=shader
			var image:=Image.new()
			assert(image.load_png_from_buffer(FileAccess.get_file_as_bytes(folder+"/textures/"+b.texture+".png"))==OK)
			mat.set_shader_parameter("source_texture",ImageTexture.create_from_image(image))
			group.append({"mesh":mesh,"material":mat})
		resources.append(group)
	rig=Node3D.new()
	add_child(rig)
	camera=Camera3D.new()
	camera.near=0.001
	add_child(camera)
	camera.current=true
	controls()
	select_sample(0)
	var args:=OS.get_cmdline_user_args()
	if "--combat-validate" in args:
		playing=false
		for i: int in data.samples.size():
			select_sample(i)
			for t: int in sample.duration: apply_tick(t)
		print("COMBAT_VALIDATED: %d source-derived components, all frames" % data.samples.size())
		get_tree().quit()
	if "--combat-capture" in args:
		playing=false
		call_deferred("capture",args[args.find("--combat-capture")+1])

func controls() -> void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	var panel:=VBoxContainer.new()
	panel.position=Vector2(24,18)
	panel.size=Vector2(1050,200)
	layer.add_child(panel)
	var title:=Label.new()
	title.text="Dirge — combat effects"
	title.add_theme_font_size_override("font_size",28)
	panel.add_child(title)
	var row:=HBoxContainer.new()
	panel.add_child(row)
	picker=OptionButton.new()
	for s: Dictionary in data.samples: picker.add_item(s.title)
	picker.item_selected.connect(select_sample)
	row.add_child(picker)
	var pause:=Button.new()
	pause.text="Pause / Play"
	pause.pressed.connect(func(): playing=not playing)
	row.add_child(pause)
	var reset:=Button.new()
	reset.text="Restart"
	reset.pressed.connect(func(): tick=0.0; apply_tick(0))
	row.add_child(reset)
	var speed:=OptionButton.new()
	for t: String in ["0.1×","0.25×","0.5×","1×"]: speed.add_item(t)
	speed.select(3)
	speed.item_selected.connect(func(i: int): rate=[3.0,7.5,15.0,30.0][i])
	row.add_child(speed)
	slider=HSlider.new()
	slider.step=1
	slider.value_changed.connect(func(t: float): tick=t; playing=false; apply_tick(int(t)))
	panel.add_child(slider)
	status=Label.new()
	panel.add_child(status)
	notes=Label.new()
	notes.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	notes.custom_minimum_size=Vector2(1000,65)
	panel.add_child(notes)
	var footer:=Label.new()
	footer.position=Vector2(24,650)
	footer.text="Drag to orbit · Wheel to zoom · Source timing, colors, textures and geometry\n30 ticks/s is a preview setting. Local scene placement; no runtime parity claim."
	layer.add_child(footer)

func select_sample(i: int) -> void:
	current_sample=i
	sample=data.samples[i]
	picker.select(i)
	tick=0
	last_tick=-1
	slider.max_value=int(sample.duration)-1
	var lo:=v3(sample.bounds_min)
	var hi:=v3(sample.bounds_max)
	var size:=hi-lo
	var fit:=4.5/maxf(size.length(),0.001)
	rig.scale=Vector3.ONE*fit
	rig.position=-(lo+hi)*0.5*fit+Vector3(0,-0.35,0)
	orbit=PI*0.5 if size.x<size.y*0.2 and size.x<size.z*0.2 else 0.25
	if size.z>maxf(size.x,size.y)*4.0: orbit=PI*0.5
	elevation=3.2 if size.y<size.x*0.3 and size.y<size.z*0.3 else 1.0
	view_camera()
	notes.text=sample.labels[0]+"\n"+("Full visual definition." if sample.omitted_units.is_empty() else "Flash/dust component. The weapon event's separate procedural sparks and lights are not included.")
	apply_tick(0)

func apply_tick(t: int) -> void:
	if t==last_tick: return
	last_tick=t
	for child: Node in rig.get_children():
		rig.remove_child(child)
		child.queue_free()
	var draws: Array=sample.frames[clampi(t,0,int(sample.duration)-1)].draws
	for d: Dictionary in draws:
		var groups: Array=resources[int(d.geometry)]
		for j: int in groups.size():
			var instance:=MeshInstance3D.new()
			instance.mesh=groups[j].mesh
			var mat: ShaderMaterial=groups[j].material.duplicate()
			mat.set_shader_parameter("unit_rgba",Vector4(d.rgba[0],d.rgba[1],d.rgba[2],d.rgba[3]))
			mat.set_shader_parameter("uv_scroll",Vector2(d.uv_offsets[j][0],d.uv_offsets[j][1]))
			instance.material_override=mat
			instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rig.add_child(instance)
			instance.transform=Transform3D(Basis(v3(d.basis[0]),v3(d.basis[1]),v3(d.basis[2])),v3(d.position))
	slider.set_value_no_signal(t)
	status.text="Tick %d / %d · %d active units · source draws at ticks %d–%d" % [t,int(sample.duration)-1,draws.size(),sample.active_ticks[0],sample.active_ticks[1]]

func _process(delta: float) -> void:
	if not playing or sample.is_empty(): return
	tick+=delta*rate
	# Repeat the source definition, including its authored empty intervals.
	tick=fmod(tick,float(sample.duration))
	apply_tick(int(tick))

func view_camera() -> void:
	camera.position=Vector3(sin(orbit)*4.2,elevation,cos(orbit)*4.2)
	camera.look_at(Vector3(0,-0.25,0))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		orbit-=event.relative.x*0.01
		view_camera()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: camera.position*=0.9
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: camera.position*=1.1

func capture(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	for i: int in data.samples.size():
		select_sample(i)
		for t: int in ([0,1,2] if i==0 else [0,2,5] if i==1 else [0,3,7] if i==2 else [14,30,90] if i==3 else [0,2,3] if i==5 else [0,3,10]):
			apply_tick(t)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			assert(get_viewport().get_texture().get_image().save_png(folder.path_join("%s-%03d.png" % [sample.id,t]))==OK)
	print("COMBAT_RENDER_CAPTURED")
	get_tree().quit()
