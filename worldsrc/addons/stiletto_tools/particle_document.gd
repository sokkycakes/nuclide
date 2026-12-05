@tool
extends RefCounted
## Lossless FTE r_part document. Only the edited span is replaced; unknown
## directives, comments, nested shaders and other effects survive a save.
var text := ""
var blocks: Array[Dictionary] = []
var error := ""

func mask_comments(value: String) -> String:
	var result := ""
	var mode := 0 # 0 code, 1 quoted, 2 line comment, 3 block comment
	var i := 0
	while i < value.length():
		var c := value[i]
		var next := value[i+1] if i+1 < value.length() else ""
		if mode == 2:
			result += "\n" if c == "\n" else " "
			if c == "\n": mode = 0
		elif mode == 3:
			if c == "*" and next == "/": result += "  "; i += 1; mode = 0
			else: result += "\n" if c == "\n" else " "
		elif mode == 1:
			result += c
			if c == "\\" and not next.is_empty(): result += next; i += 1
			elif c == '"': mode = 0
		elif c == "/" and next in ["/", "*"]:
			result += "  "
			mode = 2 if next == "/" else 3
			i += 1
		else:
			result += c
			if c == '"': mode = 1
		i += 1
	return result

func parse(value: String) -> bool:
	text = value
	blocks.clear()
	error = ""
	var masked := mask_comments(text)
	var header := RegEx.new()
	header.compile("(?m)^[ \\t]*r_part[ \\t]+([+A-Za-z0-9_./:-]+)[ \\t]*(?://[^\\n]*)?\\r?\\n?[ \\t]*\\{")
	var offset := 0
	while offset < text.length():
		var match_header := header.search(masked, offset)
		if match_header == null: break
		var opening := match_header.get_end() - 1
		var depth := 1
		var quoted := false
		var line_comment := false
		var block_comment := false
		var cursor := opening + 1
		while cursor < text.length() and depth > 0:
			var c := text[cursor]
			var n := text[cursor + 1] if cursor + 1 < text.length() else ""
			if line_comment:
				if c == "\n": line_comment = false
			elif block_comment:
				if c == "*" and n == "/":
					block_comment = false
					cursor += 1
			elif quoted:
				if c == "\\": cursor += 1
				elif c == '"': quoted = false
			elif c == "/" and n == "/": line_comment = true
			elif c == "/" and n == "*": block_comment = true
			elif c == '"': quoted = true
			elif c == "{": depth += 1
			elif c == "}": depth -= 1
			cursor += 1
		if depth != 0:
			error = "Unclosed effect block: " + match_header.get_string(1)
			return false
		blocks.append({"name": match_header.get_string(1), "start": match_header.get_start(), "end": cursor,
			"body_start": opening + 1, "body_end": cursor - 1,
			"body": text.substr(opening + 1, cursor - opening - 2)})
		offset = cursor
	if blocks.is_empty():
		error = "No r_part effect blocks found. Open an FTE particle .cfg file."
		return false
	return true

func effects() -> PackedStringArray:
	var names := PackedStringArray()
	for block in blocks:
		var name: String = block.name.trim_prefix("+")
		if not names.has(name): names.append(name)
	return names

func layers(effect: String) -> Array[int]:
	var result: Array[int] = []
	for i in blocks.size():
		if str(blocks[i].name).trim_prefix("+") == effect: result.append(i)
	return result

func replace_body(index: int, body: String) -> bool:
	var block: Dictionary = blocks[index]
	return parse(text.left(block.body_start) + body + text.substr(block.body_end))

func set_line(index: int, line: int, value: String) -> bool:
	var lines: PackedStringArray = str(blocks[index].body).split("\n")
	var old := lines[line]
	var comment := old.find("//")
	lines[line] = " " + value + (" " + old.substr(comment) if comment >= 0 else "")
	return replace_body(index, "\n".join(lines))

func add_line(index: int, value: String) -> bool:
	return replace_body(index, str(blocks[index].body).rstrip("\r\n\t ") + "\n " + value + "\n")

func remove_line(index: int, line: int) -> bool:
	var lines: PackedStringArray = str(blocks[index].body).split("\n")
	lines.remove_at(line)
	return replace_body(index, "\n".join(lines))

func add_effect(name: String) -> bool:
	return parse(text + "\nr_part " + name + "\n{\n type normal\n texture textures/vfx_zoo/glow\n blend add\n count 12\n scale 12 24\n scalefactor 1\n die 1\n rgbf 1 0.6 0.15\n alpha 1\n alphadelta -1\n spawnmode ball\n randomvel 40\n}\n")

func duplicate_layer(index: int) -> bool:
	var block: Dictionary = blocks[index]
	var addition := "\nr_part +" + str(block.name).trim_prefix("+") + "\n{" + str(block.body) + "}\n"
	return parse(text.left(block.end) + addition + text.substr(block.end))

func remove_layer(index: int) -> bool:
	var block: Dictionary = blocks[index]
	var indices := layers(str(block.name).trim_prefix("+"))
	if indices.size() <= 1: return false
	var value := text.left(block.start) + text.substr(block.end)
	if not str(block.name).begins_with("+"):
		# Promote the next associated layer to the base effect.
		var following: Dictionary = blocks[indices[1]]
		var pos: int = following.start - (block.end - block.start)
		var plus := value.find("+", pos)
		value = value.left(plus) + value.substr(plus + 1)
	return parse(value)

func preview_script(namespace_name: String, effect: String, solo_layer: int = -1) -> String:
	# Never execute arbitrary top-level commands from an opened file.
	# Namespace context also resolves unqualified assoc/cliptype references.
	var outside := ""
	var end := 0
	for block in blocks:
		outside += text.substr(end, block.start - end)
		end = block.end
	outside += text.substr(end)
	if not mask_comments(outside).strip_edges().is_empty():
		error = "Preview supports literal r_part blocks. This file also contains top-level commands or namespace changes; those require a dedicated native configuration. Source is preserved."
		return ""
	var result := "r_part namespace " + namespace_name + " 0\n"
	for block in blocks:
		result += "r_part " + str(block.name) + "\n{" + str(block.body) + "}\n"
	if solo_layer >= 0:
		result += "r_part _stiletto_preview.effect\n{" + str(blocks[solo_layer].body) + "}\n"
	else:
		result += "r_part _stiletto_preview.effect\n{\n count 0\n assoc " + (effect if effect.contains(".") else namespace_name + "." + effect) + "\n}\n"
	return result + "r_part namespace \"\" 0\n"
