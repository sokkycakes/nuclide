"""Run in Blender background: retarget recovered PD poses onto the exact live IQM rig.

Writes a candidate IQM and editable Blender scene; never overwrites the live model.
"""
import sys, json, struct, hashlib, argparse
from pathlib import Path
import bpy
import numpy as np
from mathutils import Matrix, Vector, Quaternion

sys.path.insert(0,str(Path(__file__).resolve().parent))
from blender_scene import save_scene
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'worldsrc/build/phantomdust-juliet'
sys.path.insert(0,str(ROOT/'Tools/mhp3-blender'))
from inspect_iqm import read_iqm, FIELDS

def matrix(v):
    q=Quaternion((v[6],v[3],v[4],v[5]))
    return Matrix.LocRotScale(Vector(v[:3]),q,Vector(v[7:10]))

def channels(m):
    t,q,s=m.decompose()
    return list(t)+[q.x,q.y,q.z,q.w]+list(s)

def world(local,parents):
    result=[]
    for m,p in zip(local,parents):result.append(result[p]@m if p>=0 else m.copy())
    return result

def basis(ms,hip,head,left,right,forward):
    r=(ms[right].translation-ms[left].translation).normalized()
    u=(ms[head].translation-ms[hip].translation).normalized()
    f=r.cross(u).normalized();u=f.cross(r).normalized()
    # Shoulder labels alone do not determine front across handedness conventions.
    # PD's rendered bind faces -Z; Juliet's visor/toes face -Y in the IQM bind.
    # Keep anatomical right/up, choosing the verified front independently.
    if f.dot(Vector(forward))<0:f.negate()
    return Matrix((r,f,u)).transposed()

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--source-iqm',type=Path,default=ROOT/'base/models/player/damus.iqm')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    path=args.source_iqm;original=path.read_bytes();info=read_iqm(path);h=info['header']
    if any(a['name'].startswith('pd_psycho_') for a in info['animations']):
        raise ValueError('Already imported. Pass --source-iqm with the pre-import backup to rebuild.')
    js=info['joints'];names=[j['name'] for j in js];parents=[j['parent'] for j in js];idx={n:i for i,n in enumerate(names)}
    local=[matrix(list(j['position'])+list(j['rotation'])+list(j['scale'])) for j in js];bind=world(local,parents)
    raw=np.frombuffer(original,dtype='<u2',offset=h['ofs_frames'],count=h['num_frames']*h['num_framechannels']).reshape(h['num_frames'],-1)
    old=np.empty((h['num_frames'],len(js),10));c=0
    for i in range(len(js)):
        p,mask,*v=struct.unpack_from('<iI20f',original,h['ofs_poses']+i*88)
        for k in range(10):
            old[:,i,k]=v[k]
            if mask&(1<<k):old[:,i,k]+=raw[:,c]*v[10+k];c+=1
    assert c==h['num_framechannels']
    idle=next(a for a in info['animations'] if a['name']=='a00wait1.nuanmb.001')
    idlelocal=[matrix(v) for v in old[idle['first']]];idleworld=world(idlelocal,parents)
    source=json.loads((OUT/'source.json').read_text())
    sm=lambda ms:[Matrix(np.array(m).reshape(4,4).T.tolist()) for m in ms]
    sb=sm(source['bind'])
    mapping={'Hip':8,'Waist':9,'Bust':10,'Neck':56,'Head':57,'ClavicleL':11,'ShoulderL':12,'ArmL':14,'HandL':16,
             'ClavicleR':33,'ShoulderR':34,'ArmR':35,'HandR':37,'LegL':69,'KneeL':71,'FootL':73,'ToeL':75,
             'LegR':83,'KneeR':85,'FootR':87,'ToeR':89}
    aims={'ShoulderL':'ArmL','ArmL':'HandL','ShoulderR':'ArmR','ArmR':'HandR','LegL':'KneeL','KneeL':'FootL','LegR':'KneeR','KneeR':'FootR'}
    sc=basis(sb,8,57,12,34,(0,0,-1))
    dc=basis(bind,idx['Hip'],idx['Head'],idx['ShoulderL'],idx['ShoulderR'],(0,-1,0))
    # FTE player forward is +X; retain idle root helpers but use a level body basis.
    live=Matrix(((0,1,0),(-1,0,0),(0,0,1)))
    align=live@sc.inverted();restalign=dc@sc.inverted();facing=live@dc.inverted()
    assert facing.determinant()>.9999
    # These reflections must occur as a pair in the orientation transfer.
    assert align.determinant()*restalign.determinant()>.9999
    height=lambda ms,a,b,c:(ms[a].translation-(ms[b].translation+ms[c].translation)*.5).length
    ratio=height(bind,idx['Head'],idx['FootL'],idx['FootR'])/height(sb,57,73,87)
    new=[];clips=[]
    for clip in source['clips']:
        name='pd_'+clip['name'].lower().replace(' ','_');frames=[];lastq={}
        for f,srcframe in enumerate(clip['frames']):
            sp=sm(srcframe);posed=[];values=[]
            for i,n in enumerate(names):
                parent=parents[i];m=(posed[parent]@local[i]) if parent>=0 else local[i].copy()
                if n in ('Trans','Rot'):
                    m=(posed[parent]@idlelocal[i]) if parent>=0 else idlelocal[i].copy()
                if n in mapping:
                    b=mapping[n];delta=sp[b].to_quaternion().to_matrix()@sb[b].to_quaternion().to_matrix().inverted()
                    rot=align@delta@restalign.inverted()@bind[i].to_quaternion().to_matrix()
                    if n in aims:
                        tip=aims[n];want=align@(sp[mapping[tip]].translation-sp[b].translation)
                        axis=bind[i].to_3x3().inverted()@(bind[idx[tip]].translation-bind[i].translation)
                        have=rot@axis
                        rot=have.rotation_difference(want).to_matrix()@rot
                    assert rot.determinant()>.9999,(name,f,n,'reflected bone orientation')
                    t=m.translation.copy();m=rot.to_4x4();m.translation=t
                    if n=='Hip':
                        # Remove scene travel, keeping the pelvis bob and stance offset.
                        offset=(sp[b].translation-sp[6].translation)-(sb[b].translation-sb[6].translation)
                        m.translation=facing@bind[i].translation+align@offset*ratio
                posed.append(m)
                lm=posed[parent].inverted()@m if parent>=0 else m
                v=channels(lm);q=Vector(v[3:7])
                if i in lastq and q.dot(lastq[i])<0:v[3:7]=[-x for x in v[3:7]]
                lastq[i]=Vector(v[3:7]);values.append(v)
            frames.append(values)
        frames=np.array(frames);assert np.isfinite(frames).all()
        clips.append(dict(name=name,first=h['num_frames']+len(new),frames=len(frames),fps=60,flags=0,source=clip['name'],motion=clip['motion']))
        new.extend(frames)
    allframes=np.concatenate((old,np.array(new)))
    # Append replacement animation tables. Existing mesh/material/joint bytes stay intact.
    data=bytearray(original)
    def append(blob):
        data.extend(b'\0'*(-len(data)%4));off=len(data);data.extend(blob);return off
    text=bytearray(original[h['ofs_text']:h['ofs_text']+h['num_text']]);anim=bytearray(original[h['ofs_anims']:h['ofs_anims']+h['num_anims']*20])
    for a in clips:
        off=len(text);text.extend(a['name'].encode()+b'\0');anim.extend(struct.pack('<3IfI',off,a['first'],a['frames'],a['fps'],0))
    # Requantize old and new poses together; bounded error is reported and checked.
    lo=allframes.min(axis=0).astype(np.float32);hi=allframes.max(axis=0).astype(np.float32);step=((hi-lo)/65535).astype(np.float32)
    mask=step>1e-10;safe=np.where(mask,step,1)
    encoded=np.clip(np.rint((allframes-lo)/safe),0,65535).astype('<u2')
    decoded=lo+encoded.astype(float)*step
    err=np.max(np.abs(decoded[:len(old)]-old),axis=(0,1));assert max(err)<.003,err
    poses=b''.join(struct.pack('<iI20f',parents[i],sum(1<<k for k in range(10) if mask[i,k]),*lo[i],*step[i]) for i in range(len(js)))
    updates={'ofs_text':append(text),'num_text':len(text),'ofs_anims':append(anim),'num_anims':h['num_anims']+len(clips),'ofs_poses':append(poses),'num_frames':len(allframes),'num_framechannels':int(mask.sum()),'ofs_frames':append(encoded[:,mask].tobytes())}
    # Exact skinned bounds for added frames, retaining all existing frame bounds.
    arrays=info['vertex_arrays'];nv=h['num_vertexes']
    pts=np.frombuffer(original,'<f4',nv*3,arrays[0]['offset']).reshape(-1,3);hom=np.column_stack((pts,np.ones(nv)))
    inds=np.frombuffer(original,'u1',nv*4,arrays[4]['offset']).reshape(-1,4);weights=np.frombuffer(original,'u1',nv*4,arrays[5]['offset']).reshape(-1,4)/255
    inv=np.array([np.linalg.inv(np.array(m)) for m in bind]);bounds=bytearray(original[h['ofs_bounds']:h['ofs_bounds']+h['num_frames']*32])
    for values in decoded[len(old):]:
        w=np.array(world([matrix(v) for v in values],parents));skin=w@inv
        points=np.zeros((nv,3))
        for k in range(4):points+=(np.einsum('vij,vj->vi',skin[inds[:,k]],hom)[:,:3])*weights[:,k,None]
        low=points.min(axis=0);high=points.max(axis=0)
        bounds.extend(struct.pack('<8f',*low,*high,float(np.linalg.norm(points[:,:2],axis=1).max()),float(np.linalg.norm(points,axis=1).max())))
    updates['ofs_bounds']=append(bounds);updates['filesize']=len(data)
    for k,v in updates.items():struct.pack_into('<I',data,16+FIELDS.index(k)*4,v)
    assert data[124:len(original)]==original[124:]
    target=OUT/'damus-phantomdust.iqm';target.write_bytes(data)
    check=read_iqm(target);assert check['joints']==info['joints'] and check['meshes']==info['meshes']
    (OUT/'report.json').write_text(json.dumps({'source_iqm_sha256':hashlib.sha256(original).hexdigest(),'output_iqm_sha256':hashlib.sha256(data).hexdigest(),'clips':clips,'old_frames':len(old),'max_old_channel_error':err.tolist(),'ratio':ratio,'mapping':mapping,'source_basis':[list(r) for r in sc],'target_basis':[list(r) for r in dc],'runtime_basis':[list(r) for r in live]},indent=2))
    save_scene(OUT/'Juliet_PhantomDust.blend',ROOT,info,original,bind,parents,names,clips,decoded,matrix)
    print('Wrote',target,'clips',clips,'error',err,flush=True)

if __name__=='__main__':main()
