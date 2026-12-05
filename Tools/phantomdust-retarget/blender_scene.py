"""Build an editable, textured scene from the exact retargeted IQM data."""
import bpy
import numpy as np
from mathutils import Matrix, Vector

def save_scene(path,root,info,original,bind,parents,names,clips,frames,matrix):
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    arm=bpy.data.armatures.new('Juliet_IQM_skeleton');rig=bpy.data.objects.new('Juliet',arm)
    bpy.context.collection.objects.link(rig);bpy.context.view_layer.objects.active=rig;rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for i,n in enumerate(names):
        b=arm.edit_bones.new(n);b.head=(0,0,0);b.tail=(0,3,0);b.matrix=bind[i]
        if parents[i]>=0:b.parent=arm.edit_bones[names[parents[i]]]
    bpy.ops.object.mode_set(mode='OBJECT')
    arrays=info['vertex_arrays'];h=info['header'];nv=h['num_vertexes']
    pos=np.frombuffer(original,'<f4',nv*3,arrays[0]['offset']).reshape(-1,3)
    uv=np.frombuffer(original,'<f4',nv*2,arrays[1]['offset']).reshape(-1,2)
    ids=np.frombuffer(original,'u1',nv*4,arrays[4]['offset']).reshape(-1,4)
    weights=np.frombuffer(original,'u1',nv*4,arrays[5]['offset']).reshape(-1,4)/255
    tris=np.frombuffer(original,'<u4',h['num_triangles']*3,h['ofs_triangles']).reshape(-1,3)
    for mesh in info['meshes']:
        start=mesh['first_vertex'];end=start+mesh['vertices'];ts=tris[mesh['first_triangle']:mesh['first_triangle']+mesh['triangles']]-start
        data=bpy.data.meshes.new(mesh['name']);data.from_pydata(pos[start:end].tolist(),[],ts.tolist());data.update()
        obj=bpy.data.objects.new(mesh['name'],data);bpy.context.collection.objects.link(obj);obj.parent=rig
        layer=data.uv_layers.new(name='UVMap')
        for poly in data.polygons:
            poly.use_smooth=True
            for li in poly.loop_indices:
                u,v=uv[start+data.loops[li].vertex_index];layer.data[li].uv=(u,1-v)
        for i,n in enumerate(names):
            group=obj.vertex_groups.new(name=n)
            for vertex in range(start,end):
                w=sum(weights[vertex,k] for k in range(4) if ids[vertex,k]==i)
                if w:group.add([vertex-start],float(w),'REPLACE')
        mod=obj.modifiers.new('Juliet skeleton','ARMATURE');mod.object=rig
        mat=bpy.data.materials.new(mesh['material']);mat.use_nodes=True
        tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(root/'base'/(mesh['material']+'.png')));tex.image.pack()
        mat.node_tree.links.new(tex.outputs['Color'],mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
        data.materials.append(mat)
    rig.animation_data_create();first=None
    for clip in clips:
        action=bpy.data.actions.new(clip['name']);action.use_fake_user=True;rig.animation_data.action=action
        if first is None:first=action
        for f in range(clip['frames']):
            for i,n in enumerate(names):
                rest=bind[parents[i]].inverted()@bind[i] if parents[i]>=0 else bind[i]
                pb=rig.pose.bones[n];pb.rotation_mode='QUATERNION';pb.matrix_basis=rest.inverted()@matrix(frames[clip['first']+f,i])
                pb.keyframe_insert('location',frame=f+1,group=n);pb.keyframe_insert('rotation_quaternion',frame=f+1,group=n);pb.keyframe_insert('scale',frame=f+1,group=n)
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    for fc in bag.fcurves:
                        for kp in fc.keyframe_points:kp.interpolation='LINEAR'
    rig.animation_data.action=first
    if first.slots:rig.animation_data.action_slot=first.slots[0]
    scene=bpy.context.scene;scene.render.fps=60;scene.frame_start=1;scene.frame_end=clips[0]['frames'];scene.frame_set(1)
    rig.show_in_front=True
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_distance=180;area.spaces.active.region_3d.view_location=Vector((0,0,8))
            area.spaces.active.shading.type='MATERIAL'
    bpy.ops.wm.save_as_mainfile(filepath=str(path))
