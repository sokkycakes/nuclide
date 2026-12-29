#!/usr/bin/env python3
"""Retarget s&box citizen_human clips (dumped by export_sbox.py) onto clazy_runner.iqm."""
import json, os, sys, argparse
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import retarget_iqm as R
from retarget_iqm import qmul, qconj, qnorm, qrot, vsub

class SboxSrc:
    def __init__(self, d, clips):
        self.names, P = d['names'], d['parents']
        self.joints = [{'index': i, 'name': n, 'parent': P[i]} for i, n in enumerate(self.names)]
        self.jmap = {n: i for i, n in enumerate(self.names)}
        self.num_joints = len(self.names)
        self._bind = self._local(d['bind'], d['bind'])
        self.frames, self.amap = [], {}
        for out, (cname, keep) in clips.items():
            c = d['clips'][cname]
            fr = c['frames'][:keep] if keep else c['frames']
            self.amap[out] = {'name': out, 'first_frame': len(self.frames), 'num_frames': len(fr),
                              'framerate': float(c['fps']), 'flags': 1 if not keep else 0}
            for w in fr:
                self.frames.append(self._local(w, d['bind']))
    def _local(self, world, bind):
        world = [w if w is not None else bind[i] for i, w in enumerate(world)]
        out = []
        for i, (t, q) in enumerate(world):
            p = self.joints[i]['parent']
            if p < 0:
                out.append((tuple(t), qnorm(tuple(q)), (1.0, 1.0, 1.0)))
            else:
                pt, pq = world[p]
                ipq = qconj(qnorm(tuple(pq)))
                out.append((qrot(ipq, vsub(t, pt)), qnorm(qmul(ipq, tuple(q))), (1.0, 1.0, 1.0)))
        return out
    def bind_local(self): return self._bind
    def decode_frame(self, i): return self.frames[i]
    fk = R.IQMFile.fk

X, Z = (1.0, 0.0, 0.0), (0.0, 0.0, 1.0)
bone_map = [
    ('pelvis', 'pelvis', None),
    ('spine_0', 'spine_01', None), ('spine_1', 'spine_02', None), ('spine_2', 'spine_03', None),
    ('neck_0', 'neck_01', None), ('head', 'head', None),
]
for S, s in (('L', 'l'), ('R', 'r')):
    bone_map += [
        (f'clavicle_{S}', f'clavicle_{s}', (f'arm_upper_{S}', f'upperarm_{s}', X)),
        (f'arm_upper_{S}', f'upperarm_{s}', (f'arm_lower_{S}', f'lowerarm_{s}', X)),
        (f'arm_lower_{S}', f'lowerarm_{s}', (f'hand_{S}', f'hand_{s}', X)),
        (f'hand_{S}', f'hand_{s}', (f'finger_middle_0_{S}', f'middle_01_{s}', X)),
    ]
    for f in ('index', 'middle', 'ring', 'pinky', 'thumb'):
        h = Z if f == 'thumb' else X
        bone_map += [
            (f'finger_{f}_0_{S}', f'{f}_01_{s}', (f'finger_{f}_1_{S}', f'{f}_02_{s}', h)),
            (f'finger_{f}_1_{S}', f'{f}_02_{s}', (f'finger_{f}_2_{S}', f'{f}_03_{s}', h)),
            (f'finger_{f}_2_{S}', f'{f}_03_{s}', 'parent'),
        ]
for S, s in (('L', 'l'), ('R', 'r')):
    bone_map += [
        (f'leg_upper_{S}', f'thigh_{s}', (f'leg_lower_{S}', f'calf_{s}', X)),
        (f'leg_lower_{S}', f'calf_{s}', (f'ankle_{S}', f'foot_{s}', X)),
        (f'ankle_{S}', f'foot_{s}', (f'ball_{S}', f'ball_{s}', Z)),
        (f'ball_{S}', f'ball_{s}', 'parent'),
    ]
PROFILE = {'src_pelvis': 'pelvis', 'dst_pelvis': 'pelvis', 'src_foot_z': 0.0, 'dst_foot_z': 0.0,
           'keep_bind': [], 'bone_map': bone_map,
           'verify_bones': ('head', 'hand_r', 'foot_l', 'foot_r')}

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--poses', required=True)
    ap.add_argument('--dst', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--clip', action='append', required=True, help='out_name=sbox_clip[:frames]')
    a = ap.parse_args()
    clips = {}
    for c in a.clip:
        out, src = c.split('=')
        src, _, keep = src.partition(':')
        clips[out] = (src, int(keep) if keep else 0)
    src = SboxSrc(json.load(open(a.poses)), clips)
    dst = R.IQMFile(a.dst)
    all_frames = [dst.decode_frame(i) for i in range(dst.num_frames)]
    all_anims, all_bounds = list(dst.anims), list(dst.bounds)
    ref_q = [all_frames[0][j][1] for j in range(dst.num_joints)]
    tables = R.build_retarget_tables(src, dst, PROFILE)
    print('hip scale', round(tables['hip_scale'], 3))
    for out in clips:
        res = R.retarget_clip(src, dst, tables, out, ref_q)
        all_anims.append({'name': out, 'name_ofs': None, 'first_frame': len(all_frames),
                          'num_frames': len(res['frames']), 'framerate': res['framerate'], 'flags': res['flags']})
        all_frames.extend(res['frames']); all_bounds.extend(res['bounds'])
        mid = res['frames'][len(res['frames']) // 2]
        wp, _, _ = dst.fk(mid)
        print(out, len(res['frames']), {n: tuple(round(x, 1) for x in wp[dst.jmap[n]]) for n in ('pelvis', 'head', 'hand_r', 'hand_l', 'foot_l')})
    had_bounds = bool(dst.bounds)
    R.write_iqm_with_appended_anims(dst, all_frames, all_anims, all_bounds if had_bounds else [], a.out)
    if not had_bounds:  # target had no per-frame bounds: keep it that way (ofs_bounds = 0)
        import struct
        with open(a.out, 'r+b') as f:
            f.seek(16 + 22 * 4); f.write(struct.pack('<I', 0))
    print('wrote', a.out)

main()
