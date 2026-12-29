# bpy: render s&box REF mesh posed by an s&box clip frame, and the CPU-skinned clazy mesh, same camera.
import bpy, sys, json, math, numpy as np
from mathutils import Vector
job = json.load(open(sys.argv[sys.argv.index('--')+1]))

def scene_setup(res):
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sc.display.shading.light = 'STUDIO'
    sc.display.shading.color_type = 'SINGLE'
    sc.display.shading.single_color = (0.72, 0.72, 0.74)
    sc.display.shading.show_cavity = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.film_transparent = False
    sc.world = bpy.data.worlds.new('w') if not sc.world else sc.world
    cam = bpy.data.cameras.new('cam'); cam.type = 'ORTHO'; cam.ortho_scale = job.get('ortho', 2.1)
    co = bpy.data.objects.new('cam', cam); sc.collection.objects.link(co); sc.camera = co
    yaw = math.radians(job.get('yaw', 35))   # 0 = straight front (character faces -Y)
    d = 6.0; tgt = Vector((0, 0, job.get('cz', 0.9)))
    co.location = tgt + Vector((math.sin(yaw) * -d * -1, -math.cos(yaw) * d, 0.8))
    co.rotation_euler = (tgt - co.location).to_track_quat('-Z', 'Y').to_euler()
    # floor
    bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, 0))
    return sc

def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)

res = tuple(job.get('res', (420, 560)))
# --- s&box side
for shot in job['sbox']:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = scene_setup(res)
    bpy.ops.import_scene.fbx(filepath=job['ref'])
    ref = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    if ref.animation_data:   # REF's own take would overwrite the copied pose at render time
        ref.animation_data_clear()
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=shot['fbx'])
    anim = [o for o in bpy.data.objects if o.type == 'ARMATURE' and o not in before][0]
    for o in set(bpy.data.objects) - before:
        if o.type == 'MESH': o.hide_render = True
    for f in shot['frames']:
        sc.frame_set(f['frame'])
        bpy.context.view_layer.update()
        mats = {pb.name: pb.matrix.copy() for pb in anim.pose.bones}
        for b in ref.data.bones:   # parent-before-child order
            pb = ref.pose.bones[b.name]
            if b.name in mats:
                pb.matrix = mats[b.name]
                bpy.context.view_layer.update()
        anim.hide_render = True
        render(f['out'])
        print('rendered', f['out'])
# --- clazy side
data = np.load(job['clazy_npz'])
tris = data['tris']
for f in job['clazy']:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene_setup(res)
    v = data['v_' + f['pose']] * 0.0254
    v = np.c_[v[:, 1], -v[:, 0], v[:, 2]]   # Quake (+X forward) -> Blender (-Y forward)
    me = bpy.data.meshes.new('clazy')
    me.from_pydata(v.tolist(), [], tris[:, ::-1].tolist())
    me.update()
    for p in me.polygons: p.use_smooth = True
    ob = bpy.data.objects.new('clazy', me); bpy.context.scene.collection.objects.link(ob)
    render(f['out'])
    print('rendered', f['out'])
