@tool
extends RefCounted
## An owned native FTE process; image transport deliberately requires no engine
## fork. The QC host renders particles at full rate and publishes 8 PNGs/second.
const Exporter = preload("exporter.gd")
const WorldType = preload("nodes/world.gd")
const EntityType = preload("nodes/entity.gd")
var runtime := ""
var session := str(OS.get_process_id())
var pid := -1
var revision := 0
var heartbeat := 0
var last_frame := ""
var error := ""
var interval := 1.0
var emitting := true
var distance := 180.0
var yaw := 90.0
var pitch := 8.0
var last_heartbeat := 0
var captured := 0

func absolute(setting: String, fallback: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join(str(ProjectSettings.get_setting(setting, fallback))).simplify_path()

func session_path(file_name: String) -> String:
	return runtime.path_join("base/data/stiletto_particle_preview/" + session + "/" + file_name)

func setup() -> bool:
	runtime = absolute("stiletto/runtime_directory", "..")
	DirAccess.make_dir_recursive_absolute(session_path(""))
	var compiler := absolute("stiletto/compiler_executable", "../fteqcc.exe")
	for side in ["client", "server"]:
		var qc := ProjectSettings.globalize_path("res://addons/stiletto_tools/preview/" + side + ".qc")
		var destination := runtime.path_join("base/maps/fte_particle_preview_" + side + ".dat")
		if not FileAccess.file_exists(destination) or FileAccess.get_modified_time(qc) > FileAccess.get_modified_time(destination):
			var output: Array = []
			var code := OS.execute("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", runtime.path_join("Tools/stiletto/compile_map.ps1"), "-Compiler", compiler, "-Source", qc, "-Output", destination], output, true)
			if code != 0:
				error = "Preview " + side + " could not compile:\n" + "\n".join(output)
				return false
	var world_path := runtime.path_join("base/maps/fte_particle_preview.ftew")
	if not FileAccess.file_exists(world_path):
		var world := WorldType.new()
		world.map_name = "fte_particle_preview"
		world.title = "FTE particle workbench"
		var environment_node := WorldEnvironment.new()
		environment_node.environment = Environment.new()
		environment_node.environment.background_mode = Environment.BG_COLOR
		environment_node.environment.background_color = Color(0.035, 0.045, 0.06)
		environment_node.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment_node.environment.ambient_light_color = Color(0.65, 0.65, 0.65)
		world.add_child(environment_node)
		var floor_node := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(64, 0.5, 64)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.18, 0.2, 0.24)
		mesh.material = material
		floor_node.mesh = mesh
		floor_node.position.y = -0.25
		world.add_child(floor_node)
		var spawn_node := EntityType.new()
		spawn_node.classname = "info_player_start"
		spawn_node.position = Vector3(0, 1.5, 12)
		world.add_child(spawn_node)
		# Exporter expects nodes to have scene-tree paths.
		Engine.get_main_loop().root.add_child(world)
		var result: Dictionary = Exporter.new().export_world(world, runtime.path_join("base"))
		world.free()
		if not result.get("ok", false):
			error = JSON.stringify(result)
			return false
	return true

func write_atomic(path: String, value: String) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		error = "Cannot write " + path
		return false
	file.store_string(value)
	file.close()
	if DirAccess.rename_absolute(path + ".tmp", path) != OK:
		error = "Cannot publish " + path
		return false
	return true

func stage(script: String) -> bool:
	if runtime.is_empty(): runtime = absolute("stiletto/runtime_directory", "..")
	# Match the effect namespace to its own file: FTE may autoload it when
	# registering effects. A shared alias would reload another session's file.
	script = script.replace("r_part _stiletto_preview.effect", "r_part _stiletto_preview_" + session + ".effect")
	if not write_atomic(runtime.path_join("base/particles/_stiletto_preview_" + session + ".cfg"), script): return false
	revision += 1
	return send_control()

func send_control(stop := false) -> bool:
	heartbeat += 1
	last_heartbeat = Time.get_ticks_msec()
	return write_atomic(session_path("control.txt"),
		"%d\n%d\n%f\n%d\n%f\n%f\n%f\n%d\n" % [heartbeat, revision, interval, int(emitting), distance, yaw, pitch, int(stop)])

func start(script: String) -> bool:
	if is_running(): return stage(script)
	error = ""
	runtime = absolute("stiletto/runtime_directory", "..")
	var owner_path := session_path("owner.txt")
	if FileAccess.file_exists(owner_path):
		var owner := int(FileAccess.get_file_as_string(owner_path))
		if owner > 0 and OS.is_process_running(owner):
			error = "Another Godot particle preview is running for this game. Stop that preview before starting this one."
			return false
	if not setup() or not stage(script): return false
	last_frame = ""
	captured = 0
	var marker := session_path("frame.txt")
	if FileAccess.file_exists(marker): DirAccess.remove_absolute(marker)
	var engine := absolute("stiletto/engine_executable", "../fteqw-world.exe")
	if not FileAccess.file_exists(engine):
		error = "FTEW runtime missing: " + engine
		return false
	var args := PackedStringArray(["-basedir", runtime, "-manifest", runtime.path_join("base.fmf"), "-nohome", "-window", "-nojoy", "-nomouse", "-nosound", "-width", "768", "-height", "432"])
	var settings := {"cfg_save_auto":"0", "webcore_hud":"0", "webcore_menu_enabled":"0", "sv_public":"0", "maxclients":"1", "g_gametype":"singleplayer", "sv_progs":"maps/fte_particle_preview_server.dat", "sv_csqc_progname":"maps/fte_particle_preview_client.dat", "con_notifytime":"0", "r_particledesc":"classic", "r_part_density":"1", "r_part_maxparticles":"16384", "r_shadow_realtime_dlight":"1", "cl_maxfps":"60", "cl_idlefps":"60", "log_enable":"1", "log_name":"fte_particle_preview"}
	settings["show_fps"] = "0"
	settings["stiletto_particle_session"] = session
	settings["fs_cache"] = "0"
	settings["log_name"] = "fte_particle_preview_" + session
	for key in settings: args.append_array(["+set", key, settings[key]])
	args.append_array(["+map", "fte_particle_preview.ftew"])
	pid = OS.create_process(engine, args)
	if pid < 0: error = "FTE could not start. Check its runtime libraries."
	elif not write_atomic(owner_path, str(pid)):
		OS.kill(pid)
		pid = -1
	return pid >= 0

func is_running() -> bool:
	return pid > 0 and OS.is_process_running(pid)

func poll() -> Image:
	if not is_running(): return null
	if Time.get_ticks_msec() - last_heartbeat > 1000: send_control()
	var marker := session_path("frame.txt")
	if not FileAccess.file_exists(marker): return null
	var frame := FileAccess.get_file_as_string(marker).strip_edges()
	if frame == last_frame or not frame.is_valid_int(): return null
	var path := session_path("frame%d.png" % (int(frame) % 3))
	if not FileAccess.file_exists(path): return null
	var bytes := FileAccess.get_file_as_bytes(path)
	var im := Image.new()
	if im.load_png_from_buffer(bytes) != OK: return null
	last_frame = frame
	captured += 1
	return im

func stop() -> void:
	# Only terminate the renderer process owned by this editor instance.
	if is_running(): OS.kill(pid)
	var owner_path := session_path("owner.txt")
	if FileAccess.file_exists(owner_path) and int(FileAccess.get_file_as_string(owner_path)) == pid:
		DirAccess.remove_absolute(owner_path)
	pid = -1
