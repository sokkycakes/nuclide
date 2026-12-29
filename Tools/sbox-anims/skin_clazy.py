#!/usr/bin/env python3
"""CPU-skin an IQM (one mesh pose per requested anim/frame) and dump vertices + triangles as .npz."""
import os, sys, struct, argparse, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import retarget_iqm as R

def qmat(q):
    x, y, z, w = q
    return np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)],
                     [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)],
                     [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])

def mat4(wp, wq):
    out = []
    for p, q in zip(wp, wq):
        m = np.eye(4); m[:3, :3] = qmat(q); m[:3, 3] = p; out.append(m)
    return np.array(out)

ap = argparse.ArgumentParser()
ap.add_argument('iqm'); ap.add_argument('out')
ap.add_argument('--pose', action='append', required=True, help='label=anim:frame')
a = ap.parse_args()
m = R.IQMFile(a.iqm)
fmt = {1: np.uint8, 7: np.float32}
arrays = {}
for i in range(m.num_va):
    t, fl, f, size, ofs = struct.unpack_from('<5I', m.data, m.ofs_va + i*20)
    arrays[t] = np.frombuffer(m.data, fmt[f], m.num_v*size, ofs).reshape(m.num_v, size)
pos = arrays[0].astype(np.float64); bi = arrays[4].astype(int); bw = arrays[5].astype(np.float64)
if bw.max() > 1.5: bw /= 255.0
tris = np.frombuffer(m.data, np.uint32, m.num_tri*3, m.ofs_tri).reshape(-1, 3)
bwp, bwq, _ = m.fk(m.bind_local())
inv_bind = np.linalg.inv(mat4(bwp, bwq))
res = {'tris': tris}
for p in a.pose:
    label, spec = p.split('=')
    an, _, fr = spec.rpartition(':')
    anim = m.amap[an]
    trs = m.decode_frame(anim['first_frame'] + int(fr) % anim['num_frames'])
    wp, wq, _ = m.fk(trs)
    skin = mat4(wp, wq) @ inv_bind
    hp = np.c_[pos, np.ones(len(pos))]
    v = np.zeros((len(pos), 3))
    for k in range(4):
        v += bw[:, k:k+1] * np.einsum('nij,nj->ni', skin[bi[:, k]], hp)[:, :3]
    res['v_' + label] = v
    print(label, an, fr, 'zmin', round(v[:, 2].min(), 1), 'zmax', round(v[:, 2].max(), 1))
np.savez(a.out, **res)
