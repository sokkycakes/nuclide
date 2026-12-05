extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var scene = load("res://dirge_lab/lab.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    scene.playing = false
    var checks := 0
    for i in scene.data.samples.size():
        scene.select_sample(i)
        for mesh in scene.meshes:
            assert(mesh.material_override.get_shader_parameter("source_texture") is Texture2D)
        for tick in range(int(scene.sample.duration)):
            scene.apply_tick(tick)
            var expected: bool = not scene.sample.frames[tick].draws.is_empty()
            assert(scene.meshes[0].visible == expected)
            if expected:
                assert(scene.meshes[0].transform.origin.is_equal_approx(scene._vec3(scene.sample.frames[tick].draws[0].position)))
            checks += 1
    scene.select_sample(0)
    scene.apply_tick(13)
    assert(not scene.meshes[0].visible)
    scene.apply_tick(14)
    assert(scene.meshes[0].visible)
    scene.apply_tick(48)
    assert(scene.meshes[0].material_override.get_shader_parameter("uv_scroll").y != 0)
    print("DIRGE_LAB_VALIDATED samples=%d ticks=%d" % [scene.data.samples.size(),checks])
    quit()
