# Blender (bpy) script: dump s&box skeleton bind (from REF) and clip world poses to JSON.
# Coordinates converted to Quake/IQM: Z up, facing +X, inches.
import bpy, sys, json, math
from mathutils import Matrix
args = sys.argv[sys.argv.index('--')+1:]
ref, out, clips = args[0], args[1], args[2:]
CONV = Matrix.Rotation(math.radians(90), 4, 'Z')
UNIT = 1.0/0.0254

def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    return [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]

def decomp(m):
    m = CONV @ m
    t, q, s = m.decompose()
    return [t.x*UNIT, t.y*UNIT, t.z*UNIT], [q.x, q.y, q.z, q.w]

arm = load(ref)
names = [b.name for b in arm.data.bones]
parents = [names.index(b.parent.name) if b.parent else -1 for b in arm.data.bones]
bind = [decomp(arm.matrix_world @ b.matrix_local) for b in arm.data.bones]
res = {'names': names, 'parents': parents, 'bind': bind, 'clips': {}}
for path in clips:
    arm = load(path)
    sc = bpy.context.scene
    act = bpy.data.actions[0]
    f0, f1 = int(round(act.frame_range[0])), int(round(act.frame_range[1]))
    frames = []
    for f in range(f0, f1+1):
        sc.frame_set(f)
        pb = arm.pose.bones
        frames.append([decomp(arm.matrix_world @ pb[n].matrix) if n in pb else None for n in names])
    rest = [decomp(arm.matrix_world @ arm.data.bones[n].matrix_local) if n in arm.data.bones else None for n in names]
    name = path.rsplit('/',1)[-1].rsplit('.',1)[0]
    res['clips'][name] = {'fps': sc.render.fps, 'frames': frames, 'rest': rest}
    print('clip', name, len(frames), 'fps', sc.render.fps)
json.dump(res, open(out, 'w'))
