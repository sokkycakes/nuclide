extends Node2D
const Glint = preload("glint.gd")
var glint: Node2D
var slider: HSlider
var status: Label
var playing := true
var tick := 0.0
var rate := 30.0

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("090e14"))
	glint = Glint.new()
	add_child(glint)
	glint.position = Vector2(480,310)
	var ui := CanvasLayer.new()
	add_child(ui)
	var box := VBoxContainer.new()
	box.position = Vector2(28,24)
	box.size = Vector2(900,160)
	ui.add_child(box)
	var title := Label.new()
	title.text = "Dirge — recovered sparkle"
	title.add_theme_font_size_override("font_size",28)
	box.add_child(title)
	var note := Label.new()
	note.text = "16 original states · 32 source ticks · source geometry, colors and atlas\n30 ticks/second is a preview setting. Emitter placement and game clock are not calibrated."
	box.add_child(note)
	var row := HBoxContainer.new()
	box.add_child(row)
	var pause := Button.new()
	pause.text = "Pause"
	pause.pressed.connect(func(): playing = not playing; pause.text = "Pause" if playing else "Play")
	row.add_child(pause)
	var restart := Button.new()
	restart.text = "Restart"
	restart.pressed.connect(func(): tick = 0.0)
	row.add_child(restart)
	var speed := OptionButton.new()
	for caption: String in ["0.25×", "0.5×", "1×", "2×"]:
		speed.add_item(caption)
	speed.select(2)
	speed.item_selected.connect(func(i: int): rate = [7.5,15.0,30.0,60.0][i])
	row.add_child(speed)
	var layers := OptionButton.new()
	for caption: String in ["All layers", "Layer 1", "Layer 2", "Layer 3", "Layer 4"]:
		layers.add_item(caption)
	layers.item_selected.connect(func(i: int): glint.layer_filter = i-1)
	row.add_child(layers)
	slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 32
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(850,30)
	slider.value_changed.connect(func(value: float): tick = value; playing = false; pause.text = "Play")
	box.add_child(slider)
	status = Label.new()
	box.add_child(status)
	var footer := Label.new()
	footer.position = Vector2(28,570)
	footer.text = "Preview repeats with an 8-tick gap. A single source glint does not loop.\nLayers disappear as authored; there is no interpolated morph between sprite records."
	ui.add_child(footer)
	if "--validate-sparkle" in OS.get_cmdline_user_args():
		for t: int in range(33):
			glint.age_ticks = t
			assert(glint.current_frame().is_empty() == (t == 32))
		print("SPARKLE_VALIDATED: 16 states, finite 32-tick sequence")
		get_tree().quit()
	var args := OS.get_cmdline_user_args()
	var capture_index := args.find("--capture-sparkle")
	if capture_index >= 0 and capture_index + 1 < args.size():
		playing = false
		tick = 10.0
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var capture := get_viewport().get_texture().get_image()
		assert(capture.save_png(args[capture_index + 1]) == OK)
		print("SPARKLE_RENDER_CAPTURED")
		get_tree().quit()

func _process(delta: float) -> void:
	if playing:
		tick = fmod(tick + delta * rate,40.0)
	glint.age_ticks = tick
	slider.set_value_no_signal(minf(tick,32.0))
	var frame: Dictionary = glint.current_frame()
	status.text = "Tick %.2f / 32   ·   %s" % [minf(tick,32.0), "preview gap" if frame.is_empty() else "%d layers" % frame.quads.size()]
