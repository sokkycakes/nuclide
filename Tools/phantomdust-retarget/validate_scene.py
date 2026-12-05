"""Verify the saved Blender actions reproduce the candidate IQM skeleton."""
import sys,json,struct,hashlib
from pathlib import Path
import bpy,numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from retarget import ROOT,OUT,matrix,world,read_iqm,basis
from mathutils import Matrix,Vector

p=OUT/'damus-phantomdust.iqm';info=read_iqm(p);data=p.read_bytes();h=info['header']
raw=np.frombuffer(data,'<u2',h['num_frames']*h['num_framechannels'],h['ofs_frames']).reshape(h['num_frames'],-1)
values=np.empty((h['num_frames'],h['num_joints'],10));c=0
for i in range(h['num_joints']):
    parent,mask,*v=struct.unpack_from('<iI20f',data,h['ofs_poses']+88*i)
    for k in range(10):
        values[:,i,k]=v[k]
        if mask&(1<<k):values[:,i,k]+=raw[:,c]*v[10+k];c+=1
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Juliet_PhantomDust.blend'),load_ui=False,use_scripts=False)
rig=bpy.data.objects['Juliet'];parents=[j['parent'] for j in info['joints']]
report={}
source=json.loads((OUT/'source.json').read_text())
mapping=json.loads((OUT/'report.json').read_text())['mapping']
targetbind=world([matrix(list(j['position'])+list(j['rotation'])+list(j['scale'])) for j in info['joints']],parents)
sourcebind=[Matrix(np.array(m).reshape(4,4).T.tolist()) for m in source['bind']]
idx={j['name']:i for i,j in enumerate(info['joints'])}
sc=basis(sourcebind,8,57,12,34,(0,0,-1))
dc=basis(targetbind,idx['Hip'],idx['Head'],idx['ShoulderL'],idx['ShoulderR'],(0,-1,0))
runtime=Matrix(((0,1,0),(-1,0,0),(0,0,1)));align=runtime@sc.inverted()
assert dc.col[1].dot(Vector((0,-1,0)))>.99,'Target basis points at Juliet\'s back'
assert sc.col[1].dot(Vector((0,0,-1)))>.99,'Source basis points at protagonist\'s back'
assert (runtime@dc.inverted()).determinant()>.9999
for clip in info['animations'][-2:]:
    a=bpy.data.actions[clip['name']];rig.animation_data.action=a;rig.animation_data.action_slot=a.slots[0]
    worst=0
    worldframes=[]
    for f in range(clip['frames']):
        bpy.context.scene.frame_set(f+1);bpy.context.view_layer.update()
        expected=world([matrix(v) for v in values[clip['first']+f]],parents)
        worldframes.append(expected)
        for j,m in zip(info['joints'],expected):
            worst=max(worst,float(np.abs(np.array(rig.pose.bones[j['name']].matrix)-np.array(m)).max()))
    assert worst<.002,(clip['name'],worst)
    q=values[clip['first']:clip['first']+clip['frames'],:,3:7];q=q/np.linalg.norm(q,axis=2)[:,:,None]
    turns=np.degrees(2*np.arccos(np.clip(abs((q[:-1]*q[1:]).sum(axis=2)),0,1)))
    srcclip=next(c for c in source['clips'] if c['name'].lower().replace(' ','_')==clip['name'][3:])
    from mathutils import Matrix
    sourceframes=[[Matrix(np.array(m).reshape(4,4).T.tolist()) for m in ms] for ms in srcclip['frames']]
    added=0
    for n,si in mapping.items():
        ti=next(i for i,j in enumerate(info['joints']) if j['name']==n)
        for f in range(clip['frames']-1):
            def turn(ms,i):
                a=ms[f][i].to_quaternion().normalized();b=ms[f+1][i].to_quaternion().normalized()
                return np.degrees(2*np.arccos(np.clip(abs(a.dot(b)),0,1)))
            added=max(added,abs(turn(worldframes,ti)-turn(sourceframes,si)))
    print('turn difference',clip['name'],added,flush=True)
    assert added<.1,(clip['name'],'added angular discontinuity',added)
    # Check absolute surface orientation, not just motion magnitude. The old
    # reflected bake could pass turn comparisons while the head/chest faced back.
    front_errors={}
    for n in ['Hip','Bust','Head','LegL','LegR','KneeL','KneeR']:
        ti=idx[n];si=mapping[n];errors=[]
        sr=sourcebind[si].to_quaternion().to_matrix();dr=targetbind[ti].to_quaternion().to_matrix()
        for f in range(clip['frames']):
            want=(align@sourceframes[f][si].to_quaternion().to_matrix()@sr.inverted()@sc.col[1]).normalized()
            got=(worldframes[f][ti].to_quaternion().to_matrix()@dr.inverted()@dc.col[1]).normalized()
            errors.append(float(np.degrees(np.arccos(np.clip(want.dot(got),-1,1)))))
        front_errors[n]=max(errors)
        assert max(errors)<(1 if n in ['Hip','Bust','Head'] else 20),(clip['name'],n,'surface faces wrong direction',max(errors))
    report[clip['name']]={'validated_iqm_sha256':hashlib.sha256(data).hexdigest(),'frames_checked':clip['frames'],'max_blender_matrix_error':worst,'max_joint_turn_degrees_per_frame':float(turns.max()),'max_difference_from_source_world_turn_degrees':float(added),'surface_forward_max_error_degrees':front_errors}
(OUT/'scene-validation.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
