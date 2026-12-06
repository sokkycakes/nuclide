@tool
extends VBoxContainer
const Document = preload("particle_document.gd")
const Schema = preload("particle_schema.gd")
const Preview = preload("particle_preview.gd")
var document := Document.new()
var preview := Preview.new()
var file_path := ""
var saved_text := ""
var disk_text := ""
var effect := ""
var layer := -1
var dirty := false
var raw_dirty := false
var undo_stack: Array[String] = []
var redo_stack: Array[String] = []
var effects_list: ItemList
var layers_list: ItemList
var properties: VBoxContainer
var source: CodeEdit
var preview_image: TextureRect
var message: Label
var path_label: Label
var preview_label: Label
var interval_control: SpinBox
var group_choice: OptionButton
var ramp_strip: TextureRect
var solo: CheckButton
var file_dialog: FileDialog
var texture_dialog: FileDialog
var texture_line := -1
var model_dialog: FileDialog
var model_line := -1
var pending_action: Callable
var discard_dialog: ConfirmationDialog
var name_dialog: ConfirmationDialog
var effect_name: LineEdit
var debounce: Timer
var rebuilding := false
var auto_preview := true
var preview_was_running := false

func _ready() -> void:
	name = "FTEParticles"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := HBoxContainer.new()
	add_child(bar)
	button(bar, "Open…", open_dialog)
	button(bar, "New file", func(): protect(new_file, true))
	button(bar, "Save", save_file)
	button(bar, "Save as…", save_as)
	button(bar, "Undo", undo)
	button(bar, "Redo", redo)
	path_label = Label.new()
	path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(path_label)
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	var library := VBoxContainer.new()
	library.custom_minimum_size.x = 185
	split.add_child(library)
	label(library, "EFFECTS")
	effects_list = ItemList.new()
	effects_list.custom_minimum_size.y = 140
	effects_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	library.add_child(effects_list)
	effects_list.item_selected.connect(func(i: int): protect(func(): select_effect(effects_list.get_item_text(i))))
	button(library, "+ New effect", func(): name_dialog.popup_centered())
	button(library, "Copy effect name", func():
		if file_path.is_empty(): message.text = "Save the file before referencing this effect in a map."
		else:
			DisplayServer.clipboard_set(effect if effect.contains(".") else file_path.get_file().get_basename() + "." + effect)
			message.text = "Effect name copied. Paste into an info_particle_system node's effect_name property.")
	label(library, "LAYERS · all play together")
	layers_list = ItemList.new()
	layers_list.custom_minimum_size.y = 150
	layers_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	library.add_child(layers_list)
	layers_list.item_selected.connect(func(i: int): protect(func(): layer = int(layers_list.get_item_metadata(i)); rebuild_properties(); schedule_preview()))
	var layer_bar := HBoxContainer.new()
	library.add_child(layer_bar)
	button(layer_bar, "Duplicate", duplicate_layer)
	button(layer_bar, "Remove", remove_layer)
	solo = CheckButton.new()
	solo.text = "Preview selected layer only"
	solo.toggled.connect(func(_on: bool): schedule_preview())
	library.add_child(solo)
	var work := HSplitContainer.new()
	work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(work)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.custom_minimum_size.x = 390
	work.add_child(center)
	var preview_bar := HBoxContainer.new()
	center.add_child(preview_bar)
	button(preview_bar, "Start preview", start_preview)
	button(preview_bar, "Stop", stop_preview)
	button(preview_bar, "Restart effect", update_preview)
	var live := CheckButton.new()
	live.text = "Live edits"
	live.button_pressed = true
	live.toggled.connect(func(on: bool): auto_preview = on; schedule_preview())
	preview_bar.add_child(live)
	preview_label = label(center, "Native FTE preview · start to view the effect here")
	preview_image = TextureRect.new()
	preview_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_image.custom_minimum_size = Vector2(384, 216)
	preview_image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(preview_image)
	preview_image.tooltip_text = "Actual FTE frames, refreshed up to 8 times/second. Simulation runs at native frame rate."
	var playback := HBoxContainer.new()
	center.add_child(playback)
	var emission := CheckButton.new()
	emission.text = "Emit"
	emission.button_pressed = true
	emission.toggled.connect(func(on: bool): preview.emitting = on; control_changed())
	playback.add_child(emission)
	label(playback, "Every (s)")
	interval_control = spin(playback, 1, 0.016, 30, 0.001, func(v: float): preview.interval = v; control_changed())
	var camera := HBoxContainer.new()
	center.add_child(camera)
	label(camera, "Distance")
	spin(camera, 180, 24, 1600, 1, func(v: float): preview.distance = v; control_changed())
	label(camera, "Orbit")
	spin(camera, 90, -360, 360, 5, func(v: float): preview.yaw = v; control_changed())
	label(camera, "Tilt")
	spin(camera, 8, -80, 80, 2, func(v: float): preview.pitch = v; control_changed())
	label(center, "Layer source · advanced directives are preserved")
	source = CodeEdit.new()
	source.custom_minimum_size.y = 125
	source.custom_minimum_size.y = 150
	source.gutters_draw_line_numbers = true
	source.text_changed.connect(func(): if not rebuilding: raw_dirty = true; update_title())
	center.add_child(source)
	button(center, "Apply layer source", apply_source)
	var inspector := VBoxContainer.new()
	inspector.custom_minimum_size.x = 355
	work.add_child(inspector)
	label(inspector, "PARTICLE PROPERTIES · native FTE units")
	group_choice = OptionButton.new()
	group_choice.add_item("All properties")
	for group in Schema.GROUPS: group_choice.add_item(group)
	group_choice.item_selected.connect(func(_i: int): rebuild_properties())
	inspector.add_child(group_choice)
	var add_bar := HBoxContainer.new()
	inspector.add_child(add_bar)
	var add_choice := OptionButton.new()
	add_choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in Schema.DEFAULTS: add_choice.add_item(key)
	add_bar.add_child(add_choice)
	button(add_bar, "+ Add", func(): add_property(add_choice.get_item_text(add_choice.selected)))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inspector.add_child(scroll)
	properties = VBoxContainer.new()
	properties.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	properties.add_theme_constant_override("separation", 8)
	scroll.add_child(properties)
	message = label(self, "Open a native particle file, or select an effect from the zoo.")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	file_dialog = FileDialog.new()
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = PackedStringArray(["*.cfg ; FTE particles"])
	file_dialog.file_selected.connect(file_selected)
	add_child(file_dialog)
	texture_dialog = FileDialog.new()
	texture_dialog.access = FileDialog.ACCESS_FILESYSTEM
	texture_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	texture_dialog.filters = PackedStringArray(["*.png,*.tga,*.jpg,*.jpeg ; Particle textures"])
	texture_dialog.file_selected.connect(func(path: String):
		var base := preview.absolute("stiletto/runtime_directory", "..").path_join("base")
		if not path.replace("\\", "/").begins_with(base + "/"):
			message.text = "Choose a texture inside the game's base folder so FTE can load it."
			return
		var relative := path.replace("\\", "/").trim_prefix(base + "/").get_basename()
		set_value(texture_line, "texture \"" + relative + "\"")
		rebuild_properties())
	add_child(texture_dialog)
	model_dialog = FileDialog.new()
	model_dialog.access = FileDialog.ACCESS_FILESYSTEM
	model_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	model_dialog.filters = PackedStringArray(["*.iqm,*.mdl,*.md2,*.md3,*.obj,*.gltf,*.glb ; Native model assets", "* ; All files"])
	model_dialog.file_selected.connect(func(path: String):
		var base := preview.absolute("stiletto/runtime_directory", "..").path_join("base")
		var normalized := path.replace("\\", "/")
		if not normalized.begins_with(base + "/"):
			message.text = "The model and its materials must be available inside the game's base folder."
			return
		set_model_option(model_line, "path", normalized.trim_prefix(base + "/"))
		rebuild_properties())
	add_child(model_dialog)
	discard_dialog = ConfirmationDialog.new()
	discard_dialog.confirmed.connect(func(): raw_dirty = false; pending_action.call())
	add_child(discard_dialog)
	name_dialog = ConfirmationDialog.new()
	name_dialog.title = "New particle effect"
	effect_name = LineEdit.new()
	effect_name.placeholder_text = "Effect name, e.g. plasma_burst"
	name_dialog.add_child(effect_name)
	name_dialog.confirmed.connect(create_effect)
	add_child(name_dialog)
	debounce = Timer.new()
	debounce.one_shot = true
	debounce.wait_time = 0.3
	debounce.timeout.connect(update_preview)
	add_child(debounce)
	var zoo := preview.absolute("stiletto/runtime_directory", "..").path_join("base/particles/vfx_zoo.cfg")
	if FileAccess.file_exists(zoo): load_file(zoo)

func button(parent: Node, caption: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = caption
	node.pressed.connect(action)
	parent.add_child(node)
	return node

func label(parent: Node, caption: String) -> Label:
	var node := Label.new()
	node.text = caption
	parent.add_child(node)
	return node

func spin(parent: Node, value: float, low: float, high: float, step_value: float, action: Callable) -> SpinBox:
	var node := SpinBox.new()
	node.min_value = low
	node.max_value = high
	node.step = step_value
	node.value = value
	node.custom_minimum_size.x = 74
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.value_changed.connect(action)
	parent.add_child(node)
	return node

func protect(action: Callable, whole_file := false) -> void:
	if raw_dirty or (whole_file and dirty):
		pending_action = action
		discard_dialog.dialog_text = "Discard unapplied layer source?" if raw_dirty and not whole_file else "Discard unsaved particle changes?"
		discard_dialog.popup_centered()
	else: action.call()

func open_dialog() -> void:
	protect(func():
		file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		file_dialog.current_dir = preview.absolute("stiletto/runtime_directory", "..").path_join("base/particles")
		file_dialog.popup_centered_ratio(0.65), true)

func file_selected(path: String) -> void:
	if file_dialog.file_mode == FileDialog.FILE_MODE_OPEN_FILE: load_file(path)
	else: save_to(path)

func load_file(path: String) -> void:
	var value := FileAccess.get_file_as_string(path)
	var candidate := Document.new()
	if not candidate.parse(value): message.text = candidate.error; return
	document = candidate
	file_path = path
	saved_text = value
	disk_text = value
	undo_stack.clear()
	redo_stack.clear()
	raw_dirty = false
	effect = document.effects()[0]
	layer = document.layers(effect)[0]
	rebuild()
	message.text = "Loaded " + path.get_file()
	schedule_preview()

func new_file() -> void:
	document = Document.new()
	document.add_effect("new_effect")
	file_path = ""
	saved_text = ""
	disk_text = ""
	undo_stack.clear()
	redo_stack.clear()
	effect = "new_effect"
	layer = 0
	raw_dirty = false
	rebuild()

func save_as() -> void:
	if raw_dirty and not apply_source(): return
	file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	file_dialog.current_dir = preview.absolute("stiletto/runtime_directory", "..").path_join("base/particles")
	file_dialog.current_file = file_path.get_file() if not file_path.is_empty() else "my_effects.cfg"
	file_dialog.popup_centered_ratio(0.65)

func save_file() -> void:
	if raw_dirty and not apply_source(): return
	if file_path.is_empty(): save_as()
	else: save_to(file_path)

func save_to(path: String) -> void:
	if not path.get_file().get_basename().is_valid_identifier():
		message.text = "Use a file name containing letters, numbers and underscores, beginning with a letter."
		return
	if path == file_path and FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) != disk_text:
		message.text = "File changed outside this editor. Use Save as to preserve both versions, or reopen it."
		return
	if not preview.write_atomic(path, document.text): message.text = preview.error; return
	file_path = path
	saved_text = document.text
	disk_text = document.text
	update_title()
	message.text = "Saved native FTE effects: " + path
	schedule_preview()

func remember() -> void:
	undo_stack.append(document.text)
	if undo_stack.size() > 100: undo_stack.pop_front()
	redo_stack.clear()

func changed(refresh := false) -> void:
	update_title()
	if refresh: rebuild()
	else:
		rebuilding = true
		source.text = document.blocks[layer].body
		rebuilding = false
	schedule_preview()

func update_title() -> void:
	dirty = document.text != saved_text
	path_label.text = (file_path.get_file() if not file_path.is_empty() else "Untitled") + (" • unsaved" if dirty else "") + (" • source unapplied" if raw_dirty else "")

func rebuild() -> void:
	effects_list.clear()
	var names: PackedStringArray = document.effects()
	if not names.has(effect): effect = names[0]
	for name_value in names: effects_list.add_item(name_value)
	effects_list.select(names.find(effect))
	layers_list.clear()
	var indices: Array[int] = document.layers(effect)
	if not indices.has(layer): layer = indices[0]
	for i in indices:
		var description := "Layer %d" % (layers_list.item_count + 1)
		for line in str(document.blocks[i].body).split("\n"):
			var parts: PackedStringArray = Schema.tokens(line)
			if parts.size() > 1 and parts[0] == "texture": description += " · " + parts[1].get_file()
		layers_list.add_item(description)
		layers_list.set_item_metadata(layers_list.item_count - 1, i)
		if i == layer: layers_list.select(layers_list.item_count - 1)
	rebuild_properties()
	update_title()

func select_effect(value: String) -> void:
	effect = value
	layer = document.layers(effect)[0]
	raw_dirty = false
	rebuild()
	schedule_preview()

func rebuild_properties() -> void:
	# Switching property categories must not discard unfinished source edits.
	var draft := source.text
	var had_draft := raw_dirty
	ramp_strip = null
	for child in properties.get_children():
		properties.remove_child(child)
		child.queue_free()
	rebuilding = true
	source.text = draft if had_draft else str(document.blocks[layer].body)
	rebuilding = false
	var lines: PackedStringArray = str(document.blocks[layer].body).split("\n")
	var ramp_rows: Array[int] = []
	var depth := 0
	var group := group_choice.get_item_text(group_choice.selected)
	for i in lines.size():
		if lines[i].strip_edges().begins_with("ramp "): ramp_rows.append(i)
	if ramp_rows.size() >= 2 and group in ["All properties", "Lifetime ramp"]:
		label(properties, "Lifetime color ramp · birth → death")
		ramp_strip = TextureRect.new()
		ramp_strip.custom_minimum_size.y = 24
		ramp_strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		properties.add_child(ramp_strip)
		refresh_ramp()
	for i in lines.size():
		var parts: PackedStringArray = Schema.tokens(lines[i])
		if parts.is_empty(): continue
		var code := lines[i].get_slice("//", 0)
		var old_depth := depth
		depth += code.count("{") - code.count("}")
		if old_depth > 0 or code.contains("{") or code.contains("}"): continue
		if group != "All properties" and not Schema.GROUPS[group].has(parts[0]): continue
		property_row(i, parts)

func refresh_ramp() -> void:
	if not is_instance_valid(ramp_strip): return
	var ramp_colors := PackedColorArray()
	for line in str(document.blocks[layer].body).split("\n"):
		var parts: PackedStringArray = Schema.tokens(line)
		if parts.size() >= 5 and parts[0] == "ramp": ramp_colors.append(Color(float(parts[1])/255, float(parts[2])/255, float(parts[3])/255, float(parts[4])))
	if ramp_colors.size() >= 2:
		var gradient := Gradient.new()
		gradient.colors = ramp_colors
		var offsets := PackedFloat32Array()
		for i in ramp_colors.size(): offsets.append(float(i) / (ramp_colors.size()-1))
		gradient.offsets = offsets
		var texture := GradientTexture1D.new()
		texture.gradient = gradient
		ramp_strip.texture = texture

func property_row(line_index: int, parts: PackedStringArray) -> void:
	var key := parts[0]
	var values := parts.slice(1)
	var box := VBoxContainer.new()
	properties.add_child(box)
	var heading := HBoxContainer.new()
	box.add_child(heading)
	var title_label := label(heading, key)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.tooltip_text = Schema.HELP.get(key, "Native directive. Values are passed to FTE unchanged.")
	button(heading, "×", func():
		if raw_dirty: message.text = "Apply layer source before changing property controls."; return
		remember(); document.remove_line(layer, line_index); changed(true)).tooltip_text = "Remove directive and use FTE's default"
	var row := HFlowContainer.new()
	box.add_child(row)
	if key == "model":
		model_controls(box, line_index)
	elif Schema.CHOICES.has(key):
		var choice := OptionButton.new()
		var choices: Array = Schema.CHOICES[key].duplicate()
		var current_value := " ".join(values)
		if not choices.has(current_value): choices.append(current_value)
		for option in choices: choice.add_item(option)
		choice.select(choices.find(current_value))
		choice.item_selected.connect(func(i: int): set_value(line_index, key + " " + choice.get_item_text(i)))
		row.add_child(choice)
	elif Schema.numbers(values):
		var components: Array[SpinBox] = []
		var picker: ColorPickerButton
		var color_field := key in ["rgbf", "rgb", "lightrgb", "ramp"] and values.size() >= 3
		if color_field:
			var divisor := 255.0 if key in ["rgb", "ramp"] else 1.0
			picker = ColorPickerButton.new()
			picker.custom_minimum_size = Vector2(54, 28)
			picker.edit_alpha = false
			picker.color = Color(float(values[0])/divisor, float(values[1])/divisor, float(values[2])/divisor)
			row.add_child(picker)
			picker.color_changed.connect(func(color: Color):
				for channel in 3:
					components[channel].set_value_no_signal(color[channel] * divisor)
				var current_values: PackedStringArray = Schema.tokens(str(document.blocks[layer].body).split("\n")[line_index]).slice(1)
				for channel in 3: current_values[channel] = String.num(color[channel] * divisor, 9)
				set_value(line_index, key + " " + " ".join(current_values)))
		for i in values.size():
			var component_box := VBoxContainer.new()
			row.add_child(component_box)
			if Schema.ARGUMENTS.has(key) and i < Schema.ARGUMENTS[key].size(): label(component_box, Schema.ARGUMENTS[key][i])
			var field := spin(component_box, float(values[i]), -1000000, 1000000, 0.000001, func(v: float):
				var current_values: PackedStringArray = Schema.tokens(str(document.blocks[layer].body).split("\n")[line_index]).slice(1)
				current_values[i] = String.num(v, 9)
				set_value(line_index, key + " " + " ".join(current_values))
				if is_instance_valid(picker):
					var divisor := 255.0 if key in ["rgb", "ramp"] else 1.0
					picker.color = Color(float(current_values[0])/divisor, float(current_values[1])/divisor, float(current_values[2])/divisor))
			field.allow_greater = true
			field.allow_lesser = true
			field.tooltip_text = str(Schema.HELP.get(key, key)) + "\nArgument " + str(i+1)
			components.append(field)
	else:
		var edit := LineEdit.new()
		edit.text = " ".join(values)
		edit.custom_minimum_size.x = 275
		edit.text_submitted.connect(func(value: String): set_value(line_index, key + " " + value))
		edit.focus_exited.connect(func(): if is_instance_valid(edit) and not rebuilding: set_value(line_index, key + " " + edit.text))
		row.add_child(edit)
		if key == "texture":
			button(row, "Browse…", func():
				texture_line = line_index
				texture_dialog.current_dir = preview.absolute("stiletto/runtime_directory", "..").path_join("base/textures")
				texture_dialog.popup_centered_ratio(0.6))
			show_texture(box, edit.text)
	# Native arity is editable without guessing what omitted arguments mean.
	if Schema.numbers(values) and Schema.OPTIONAL.has(key):
		var arity := HBoxContainer.new()
		box.add_child(arity)
		if values.size() < Schema.OPTIONAL[key]:
			button(arity, "+ Optional value", func():
				var current_values: PackedStringArray = Schema.tokens(str(document.blocks[layer].body).split("\n")[line_index]).slice(1)
				set_value(line_index, key + " " + " ".join(current_values) + " " + current_values[-1]); rebuild_properties())
		var required := 5 if key == "ramp" else (4 if key == "tcoords" else (2 if key == "atlas" else 1))
		if values.size() > required:
			button(arity, "Use default", func():
				var current_values: PackedStringArray = Schema.tokens(str(document.blocks[layer].body).split("\n")[line_index]).slice(1)
				set_value(line_index, key + " " + " ".join(current_values.slice(0, current_values.size()-1))); rebuild_properties())

func model_tokens(index: int) -> PackedStringArray:
	var lexer := RegEx.new()
	lexer.compile('"[^"\\n]*"|[^\\s]+')
	var result := PackedStringArray()
	var line: String = str(document.blocks[layer].body).split("\n")[index].get_slice("//", 0)
	for token in lexer.search_all(line): result.append(token.get_string())
	return result

func set_model_option(index: int, key: String, value: String) -> void:
	var tokens := model_tokens(index)
	if tokens.size() < 2: tokens.append('""')
	if key == "path":
		if value.contains('"') or value.contains("\n") or value.contains("\r") or value.contains("..") or value.is_absolute_path():
			message.text = "Use a game-relative model path without quotes or parent-directory components."
			return
		tokens[1] = '"' + value + '"'
	else:
		# Replace only the edited option. Leave unknown options and their order intact.
		for i in range(tokens.size()-1, 1, -1):
			if tokens[i].get_slice("=", 0) == key: tokens.remove_at(i)
		if not value.is_empty(): tokens.append(key if value == "@flag" else key + "=" + value)
	set_value(index, " ".join(tokens))

func model_controls(parent: Node, index: int) -> void:
	var tokens := model_tokens(index)
	var options := {}
	for token in tokens.slice(2): options[token.get_slice("=", 0)] = token.get_slice("=", 1)
	var path_row := HBoxContainer.new()
	parent.add_child(path_row)
	var path_field := LineEdit.new()
	path_field.placeholder_text = "models/vfx/your_model.iqm"
	path_field.text = tokens[1].trim_prefix('"').trim_suffix('"') if tokens.size() > 1 else ""
	path_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_field.custom_minimum_size.x = 230
	path_field.text_submitted.connect(func(value: String): set_model_option(index, "path", value))
	path_row.add_child(path_field)
	button(path_row, "Browse…", func():
		model_line = index
		model_dialog.current_dir = preview.absolute("stiletto/runtime_directory", "..").path_join("base/models")
		model_dialog.popup_centered_ratio(0.65))
	var note := label(parent, "Uses the model's material. Size and lifetime are controlled below, separately from sprite ramps.")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fields := HFlowContainer.new()
	fields.add_theme_constant_override("h_separation", 14)
	fields.add_theme_constant_override("v_separation", 8)
	parent.add_child(fields)
	var definitions := {"scalemin":["Model scale min",1.0], "scalemax":["Model scale max",1.0], "alpha":["Model opacity",1.0], "framestart":["First frame",0.0], "framecount":["Frame count",1.0], "framerate":["Frames / second",10.0], "skin":["Skin",0.0], "r":["Model red",1.0], "g":["Model green",1.0], "b":["Model blue",1.0]}
	# Resolve the supported frame aliases in their native ordering for display.
	var first_frame := 0.0
	var frame_count := 1.0
	for token in tokens.slice(2):
		var key := token.get_slice("=", 0)
		if key in ["frame", "framestart"]: first_frame = float(token.get_slice("=", 1))
		if key == "frame": frame_count = 1
		if key in ["framecount", "frames", "frameend"]: frame_count = float(token.get_slice("=", 1))
	options["framestart"] = first_frame
	options["framecount"] = frame_count
	for key in definitions:
		var field_box := VBoxContainer.new()
		fields.add_child(field_box)
		label(field_box, definitions[key][0])
		var field := spin(field_box, float(options.get(key, definitions[key][1])), -10000, 10000, 0.001, func(v: float): set_model_option(index, key, String.num(v, 6)))
		field.set_meta("model_option", key)
		field.tooltip_text = "Native model option: " + key
	for entry in [["fullbright", "Unlit / fullbright"], ["additive", "Additive glow"], ["transparent", "Transparent"], ["orient", "Orient to emitter"]]:
		var flag := CheckButton.new()
		flag.text = entry[1]
		flag.button_pressed = options.has(entry[0])
		flag.toggled.connect(func(on: bool): set_model_option(index, entry[0], "@flag" if on else ""))
		parent.add_child(flag)

func show_texture(parent: Node, texture_path: String) -> void:
	var root := preview.absolute("stiletto/runtime_directory", "..").path_join("base")
	var clean := texture_path.trim_prefix('"').trim_suffix('"')
	if clean.contains("..") or clean.is_absolute_path(): return
	for extension in ["", ".png", ".tga", ".jpg"]:
		var path := root.path_join(clean + extension)
		if not FileAccess.file_exists(path): continue
		var im := Image.load_from_file(path)
		if im == null: continue
		var thumbnail := TextureRect.new()
		thumbnail.texture = ImageTexture.create_from_image(im)
		thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumbnail.custom_minimum_size = Vector2(96, 64)
		parent.add_child(thumbnail)
		break

func set_value(index: int, value: String) -> void:
	if rebuilding: return
	if raw_dirty:
		message.text = "Apply layer source before changing property controls."
		return
	var lines: PackedStringArray = str(document.blocks[layer].body).split("\n")
	if " ".join(Schema.tokens(lines[index])) == value: return
	remember()
	document.set_line(layer, index, value)
	changed()
	refresh_ramp()

func add_property(key: String) -> void:
	if layer < 0: return
	if raw_dirty and not apply_source(): return
	remember()
	document.add_line(layer, key + " " + str(Schema.DEFAULTS[key]))
	changed(true)

func apply_source() -> bool:
	if layer < 0: return false
	var candidate := Document.new()
	candidate.parse(document.text)
	var body := "\n" + source.text.strip_edges() + "\n"
	if not candidate.replace_body(layer, body) or candidate.blocks.size() != document.blocks.size() or candidate.blocks[layer].body != body:
		message.text = "Invalid layer source. Check balanced braces; edit only this layer's body."
		return false
	remember()
	document = candidate
	raw_dirty = false
	changed(true)
	return true

func create_effect() -> void:
	var value := effect_name.text.strip_edges()
	if not value.is_valid_identifier() or document.effects().has(value):
		message.text = "Choose a unique effect name using letters, numbers and underscores."
		return
	if raw_dirty and not apply_source(): return
	remember()
	document.add_effect(value)
	effect = value
	layer = document.blocks.size()-1
	changed(true)

func duplicate_layer() -> void:
	if raw_dirty and not apply_source(): return
	remember()
	document.duplicate_layer(layer)
	layer += 1
	changed(true)

func remove_layer() -> void:
	if raw_dirty and not apply_source(): return
	if document.layers(effect).size() <= 1:
		message.text = "Keep at least one layer per effect."
		return
	remember()
	document.remove_layer(layer)
	layer = document.layers(effect)[0]
	changed(true)

func undo() -> void:
	if undo_stack.is_empty(): return
	redo_stack.append(document.text)
	document.parse(undo_stack.pop_back())
	raw_dirty = false
	changed(true)

func redo() -> void:
	if redo_stack.is_empty(): return
	undo_stack.append(document.text)
	document.parse(redo_stack.pop_back())
	raw_dirty = false
	changed(true)

func script_for_preview() -> String:
	var namespace_name := file_path.get_file().get_basename() if not file_path.is_empty() else "untitled"
	if not namespace_name.is_valid_identifier():
		message.text = "Save as a file name using letters, numbers and underscores before previewing."
		return ""
	var script: String = document.preview_script(namespace_name, effect, layer if solo.button_pressed else -1)
	if script.is_empty(): message.text = document.error
	return script

func start_preview() -> void:
	if raw_dirty and not apply_source(): return
	var script := script_for_preview()
	if script.is_empty(): return
	message.text = "Preparing the native FTE preview…"
	if not preview.start(script): message.text = preview.error; return
	preview_was_running = true
	preview_label.text = "Starting FTE renderer…"
	message.text = "Preview changes use a temporary copy. Save publishes to the opened particle file."

func stop_preview() -> void:
	preview.stop()
	preview_was_running = false
	preview_label.text = "Preview stopped"

func schedule_preview() -> void:
	if auto_preview and preview.is_running(): debounce.start()

func update_preview() -> void:
	if not preview.is_running(): return
	var script := script_for_preview()
	if not script.is_empty() and not preview.stage(script): message.text = preview.error

func control_changed() -> void:
	if preview.is_running() and not preview.send_control(): message.text = preview.error

func _process(_delta: float) -> void:
	if not preview_was_running: return
	if not preview.is_running():
		preview_was_running = false
		preview_label.text = "FTE exited. See base/fte_particle_preview_" + preview.session + ".log if unexpected."
		return
	var im: Image = preview.poll()
	if im != null:
		preview_image.texture = ImageTexture.create_from_image(im)
		preview_label.text = "LIVE · FTE renderer · " + effect + (" · selected layer" if solo.button_pressed else " · all layers")

func _exit_tree() -> void:
	preview.stop()
