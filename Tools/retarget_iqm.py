#!/usr/bin/env python3
"""
Reusable IQM-to-IQM skeletal animation retargeting tool.

Designed to retarget clips from a shared base animation library (such as
clazy_runner.iqm) onto any target character IQM (such as joker.iqm / Vagrant)
while preserving all original geometry, skinning, joints, and native clips.

Uses canonical world-space reference-pose alignment (e.g., UE4 A-pose -> T-pose)
constructed from orthonormal two-axis bone frames so limb angles and twist/roll
axes match cleanly without shoulder/elbow/wrist distortion.
"""

import argparse
import json
import math
import os
import struct
import sys

# ---------------------------------------------------------------------------
# Quaternion & Vector math helpers (xyzw convention, matching IQM)
# ---------------------------------------------------------------------------

def vadd(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])

def vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])

def vmul(a, b):
    return (a[0] * b[0], a[1] * b[1], a[2] * b[2])

def vscale(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)

def vdot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]

def vcross(a, b):
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )

def vlen(v):
    return math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])

def vnorm(v):
    l = vlen(v)
    return (v[0] / l, v[1] / l, v[2] / l) if l > 1e-12 else (0.0, 0.0, 0.0)

def qnorm(q):
    l = math.sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3])
    if l < 1e-12:
        return (0.0, 0.0, 0.0, 1.0)
    return (q[0] / l, q[1] / l, q[2] / l, q[3] / l)

def qconj(q):
    return (-q[0], -q[1], -q[2], q[3])

def qmul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (
        aw * bx + ax * bw + ay * bz - az * by,
        aw * by - ax * bz + ay * bw + az * bx,
        aw * bz + ax * by - ay * bx + az * bw,
        aw * bw - ax * bx - ay * by - az * bz,
    )

def qrot(q, v):
    t = qmul(q, (v[0], v[1], v[2], 0.0))
    r = qmul(t, qconj(q))
    return (r[0], r[1], r[2])

def qdot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3]

def qhemi(q, ref):
    return (-q[0], -q[1], -q[2], -q[3]) if qdot(q, ref) < 0.0 else q

def mat3_mul(A, B):
    """3x3 matrix multiply, rows A[r][c]."""
    return [
        [
            A[r][0] * B[0][c] + A[r][1] * B[1][c] + A[r][2] * B[2][c]
            for c in range(3)
        ]
        for r in range(3)
    ]

def mat3_T(A):
    return [[A[c][r] for c in range(3)] for r in range(3)]

def mat3_to_quat(M):
    """Convert a proper 3x3 rotation matrix (columns = basis axes) to unit xyzw quat."""
    m00, m01, m02 = M[0]
    m10, m11, m12 = M[1]
    m20, m21, m22 = M[2]
    tr = m00 + m11 + m22
    if tr > 0.0:
        s = math.sqrt(tr + 1.0) * 2.0
        qw = 0.25 * s
        qx = (m21 - m12) / s
        qy = (m02 - m20) / s
        qz = (m10 - m01) / s
    elif m00 > m11 and m00 > m22:
        s = math.sqrt(1.0 + m00 - m11 - m22) * 2.0
        qw = (m21 - m12) / s
        qx = 0.25 * s
        qy = (m01 + m10) / s
        qz = (m02 + m20) / s
    elif m11 > m22:
        s = math.sqrt(1.0 + m11 - m00 - m22) * 2.0
        qw = (m02 - m20) / s
        qx = (m01 + m10) / s
        qy = 0.25 * s
        qz = (m12 + m21) / s
    else:
        s = math.sqrt(1.0 + m22 - m00 - m11) * 2.0
        qw = (m10 - m01) / s
        qx = (m02 + m20) / s
        qy = (m12 + m21) / s
        qz = 0.25 * s
    return qnorm((qx, qy, qz, qw))

def basis_from_axes(primary, hint):
    """Construct an orthonormal 3x3 basis matrix (columns e1, e2, e3)."""
    e1 = vnorm(primary)
    proj = vdot(hint, e1)
    h_orth = vsub(hint, vscale(e1, proj))
    if vlen(h_orth) < 1e-6:
        fallback = (0.0, 1.0, 0.0) if abs(e1[0]) > 0.9 else (1.0, 0.0, 0.0)
        h_orth = vsub(fallback, vscale(e1, vdot(fallback, e1)))
    e2 = vnorm(h_orth)
    e3 = vnorm(vcross(e1, e2))
    return [
        [e1[0], e2[0], e3[0]],
        [e1[1], e2[1], e3[1]],
        [e1[2], e2[2], e3[2]],
    ]

def align_quat_2axis(src_dir, tgt_dir, hint):
    """Rotation R such that R * src_basis == tgt_basis (preserves twist/roll)."""
    Ms = basis_from_axes(src_dir, hint)
    Mt = basis_from_axes(tgt_dir, hint)
    R = mat3_mul(Mt, mat3_T(Ms))
    return mat3_to_quat(R)

# ---------------------------------------------------------------------------
# IQM v2 Reader & Writer
# ---------------------------------------------------------------------------

class IQMFile:
    def __init__(self, path):
        with open(path, 'rb') as f:
            self.data = f.read()
        hdr = struct.unpack_from('<16s27I', self.data, 0)
        if hdr[0] != b'INTERQUAKEMODEL\x00' or hdr[1] != 2:
            raise ValueError(f"Unsupported IQM file: {path}")
        self.hdr = hdr
        (
            self.magic, self.version, self.filesize, self.flags,
            self.num_text, self.ofs_text,
            self.num_meshes, self.ofs_meshes,
            self.num_va, self.num_v, self.ofs_va,
            self.num_tri, self.ofs_tri, self.ofs_adj,
            self.num_joints, self.ofs_joints,
            self.num_poses, self.ofs_poses,
            self.num_anims, self.ofs_anims,
            self.num_frames, self.num_fc, self.ofs_frames,
            self.ofs_bounds,
            self.num_comment, self.ofs_comment,
            self.num_ext, self.ofs_ext,
        ) = hdr

        self.text = self.data[self.ofs_text : self.ofs_text + self.num_text]

        self.joints = []
        for i in range(self.num_joints):
            name_ofs, parent, tx, ty, tz, qx, qy, qz, qw, sx, sy, sz = struct.unpack_from(
                '<Ii10f', self.data, self.ofs_joints + i * 48
            )
            self.joints.append({
                'index': i,
                'name': self.get_str(name_ofs),
                'name_ofs': name_ofs,
                'parent': parent,
                't': (tx, ty, tz),
                'q': qnorm((qx, qy, qz, qw)),
                's': (sx, sy, sz),
            })
        self.jmap = {j['name']: j['index'] for j in self.joints}

        self.poses = []
        for i in range(self.num_poses):
            p = struct.unpack_from('<iI20f', self.data, self.ofs_poses + i * 88)
            self.poses.append((p[0], p[1], p[2:12], p[12:22]))

        self.anims = []
        for i in range(self.num_anims):
            name_ofs, ff, nf, fr, fl = struct.unpack_from(
                '<3IfI', self.data, self.ofs_anims + i * 20
            )
            self.anims.append({
                'name': self.get_str(name_ofs),
                'name_ofs': name_ofs,
                'first_frame': ff,
                'num_frames': nf,
                'framerate': fr,
                'flags': fl,
            })
        self.amap = {a['name']: a for a in self.anims}

        self.bounds = []
        if self.ofs_bounds and self.num_frames:
            for i in range(self.num_frames):
                self.bounds.append(
                    struct.unpack_from('<8f', self.data, self.ofs_bounds + i * 32)
                )

    def get_str(self, ofs):
        end = self.text.find(b'\x00', ofs)
        if end < 0:
            end = len(self.text)
        return self.text[ofs:end].decode('utf-8', errors='replace')

    def decode_frame(self, frame_idx):
        base = self.ofs_frames + frame_idx * self.num_fc * 2
        vals = struct.unpack_from(f'<{self.num_fc}H', self.data, base)
        ci = 0
        out = []
        for parent, mask, offset, scale in self.poses:
            ch = list(offset)
            for bit in range(10):
                if mask & (1 << bit):
                    ch[bit] += vals[ci] * scale[bit]
                    ci += 1
            out.append((
                (ch[0], ch[1], ch[2]),
                qnorm((ch[3], ch[4], ch[5], ch[6])),
                (ch[7], ch[8], ch[9]),
            ))
        return out

    def bind_local(self):
        return [(j['t'], j['q'], j['s']) for j in self.joints]

    def fk(self, local_trs):
        wp, wq, ws = [], [], []
        for i, j in enumerate(self.joints):
            t, q, s = local_trs[i]
            p = j['parent']
            if p < 0:
                wp.append(t)
                wq.append(q)
                ws.append(s)
            else:
                wp.append(vadd(wp[p], qrot(wq[p], vmul(t, ws[p]))))
                wq.append(qnorm(qmul(wq[p], q)))
                ws.append(vmul(ws[p], s))
        return wp, wq, ws


IQM_FMT_SIZES = {
    0: 1,  # IQM_BYTE
    1: 1,  # IQM_UBYTE
    2: 2,  # IQM_SHORT
    3: 2,  # IQM_USHORT
    4: 4,  # IQM_INT
    5: 4,  # IQM_UINT
    6: 2,  # IQM_HALF
    7: 4,  # IQM_FLOAT
    8: 8,  # IQM_DOUBLE
}


def pad4(buf):
    while len(buf) % 4 != 0:
        buf.append(0)


def write_iqm_with_appended_anims(dst_iqm, all_frames, all_anims, all_bounds, out_path):
    """
    Rebuild dst_iqm cleanly from its parsed/raw geometry chunks (meshes, vertex
    arrays + buffers, triangles, adjacency, joints) and the updated animation
    tables (poses, anims, frames, bounds, text). Works regardless of original
    section ordering in the source IQM file.
    """
    # Build text table: preserve original text verbatim so all existing mesh,
    # material, joint, and native anim string offsets remain 100% valid.
    text_blob = bytearray(dst_iqm.text)
    anim_records = []
    for a in all_anims:
        if a.get('name_ofs') is not None:
            name_ofs = a['name_ofs']
        else:
            name_ofs = len(text_blob)
            text_blob.extend(a['name'].encode('utf-8') + b'\x00')
        anim_records.append((
            name_ofs,
            a['first_frame'],
            a['num_frames'],
            a['framerate'],
            a['flags'],
        ))
    pad4(text_blob)

    # Quantize frames per joint
    num_joints = dst_iqm.num_joints
    num_frames = len(all_frames)
    poses_out = []
    joint_masks = []
    joint_offsets = []
    joint_scales = []
    total_fc = 0

    for ji in range(num_joints):
        parent = dst_iqm.joints[ji]['parent']
        mins = [float('inf')] * 10
        maxs = [float('-inf')] * 10
        for fi in range(num_frames):
            t, q, s = all_frames[fi][ji]
            ch = (t[0], t[1], t[2], q[0], q[1], q[2], q[3], s[0], s[1], s[2])
            for b in range(10):
                if ch[b] < mins[b]:
                    mins[b] = ch[b]
                if ch[b] > maxs[b]:
                    maxs[b] = ch[b]

        mask = 0
        offsets = [0.0] * 10
        scales = [0.0] * 10
        for b in range(10):
            span = maxs[b] - mins[b]
            offsets[b] = mins[b]
            if span > 1e-6:
                mask |= (1 << b)
                scales[b] = span / 65535.0
                total_fc += 1
            else:
                scales[b] = 0.0
        poses_out.append((parent, mask, offsets, scales))
        joint_masks.append(mask)
        joint_offsets.append(offsets)
        joint_scales.append(scales)

    # Encode frame uint16 data
    frame_buf = bytearray(num_frames * total_fc * 2)
    pos = 0
    for fi in range(num_frames):
        fr = all_frames[fi]
        for ji in range(num_joints):
            mask = joint_masks[ji]
            if not mask:
                continue
            t, q, s = fr[ji]
            ch = (t[0], t[1], t[2], q[0], q[1], q[2], q[3], s[0], s[1], s[2])
            offs = joint_offsets[ji]
            scls = joint_scales[ji]
            for b in range(10):
                if mask & (1 << b):
                    v = int(round((ch[b] - offs[b]) / scls[b]))
                    if v < 0:
                        v = 0
                    elif v > 65535:
                        v = 65535
                    struct.pack_into('<H', frame_buf, pos, v)
                    pos += 2
    pad4(frame_buf)

    # Assemble IQM v2 binary cleanly from header (124 bytes) onward
    out = bytearray(124)

    # 1. Text table
    ofs_text = len(out)
    out.extend(text_blob)

    # 2. Meshes (24 bytes each)
    ofs_meshes = len(out) if dst_iqm.num_meshes else 0
    if dst_iqm.num_meshes:
        out.extend(dst_iqm.data[dst_iqm.ofs_meshes : dst_iqm.ofs_meshes + dst_iqm.num_meshes * 24])
        pad4(out)

    # 3. Vertex array descriptors (placeholder, patched after writing vertex buffers)
    ofs_va = len(out) if dst_iqm.num_va else 0
    va_specs = []
    for i in range(dst_iqm.num_va):
        va_specs.append(struct.unpack_from('<5I', dst_iqm.data, dst_iqm.ofs_va + i * 20))
    if dst_iqm.num_va:
        out.extend(b'\x00' * (dst_iqm.num_va * 20))

    # 4. Vertex array data buffers
    for i, (va_type, va_flags, va_fmt, va_size, old_ofs) in enumerate(va_specs):
        pad4(out)
        new_ofs = len(out)
        elem_bytes = IQM_FMT_SIZES[va_fmt]
        byte_len = dst_iqm.num_v * va_size * elem_bytes
        out.extend(dst_iqm.data[old_ofs : old_ofs + byte_len])
        struct.pack_into('<5I', out, ofs_va + i * 20, va_type, va_flags, va_fmt, va_size, new_ofs)
    pad4(out)

    # 5. Triangles (12 bytes each) & Adjacency (12 bytes each, if present)
    ofs_tri = len(out) if dst_iqm.num_tri else 0
    if dst_iqm.num_tri:
        out.extend(dst_iqm.data[dst_iqm.ofs_tri : dst_iqm.ofs_tri + dst_iqm.num_tri * 12])
        pad4(out)
    ofs_adj = 0
    if dst_iqm.ofs_adj and dst_iqm.num_tri:
        ofs_adj = len(out)
        out.extend(dst_iqm.data[dst_iqm.ofs_adj : dst_iqm.ofs_adj + dst_iqm.num_tri * 12])
        pad4(out)

    # 6. Joints (48 bytes each)
    ofs_joints = len(out) if dst_iqm.num_joints else 0
    if dst_iqm.num_joints:
        out.extend(dst_iqm.data[dst_iqm.ofs_joints : dst_iqm.ofs_joints + dst_iqm.num_joints * 48])
        pad4(out)

    # 7. Poses (88 bytes each)
    ofs_poses = len(out)
    for parent, mask, offsets, scales in poses_out:
        out.extend(struct.pack('<iI10f10f', parent, mask, *offsets, *scales))

    # 8. Anims (20 bytes each)
    ofs_anims = len(out)
    for rec in anim_records:
        out.extend(struct.pack('<3IfI', *rec))

    # 9. Frames
    ofs_frames = len(out)
    out.extend(frame_buf)

    # 10. Bounds (32 bytes per frame)
    ofs_bounds = len(out) if all_bounds else 0
    for b in all_bounds:
        out.extend(struct.pack('<8f', *b))

    # 11. Comments (preserve if present)
    ofs_comment = 0
    if dst_iqm.num_comment and dst_iqm.ofs_comment:
        ofs_comment = len(out)
        out.extend(dst_iqm.data[dst_iqm.ofs_comment : dst_iqm.ofs_comment + dst_iqm.num_comment])
        pad4(out)

    filesize = len(out)

    new_hdr = struct.pack(
        '<16s27I',
        dst_iqm.magic, dst_iqm.version, filesize, dst_iqm.flags,
        len(text_blob), ofs_text,
        dst_iqm.num_meshes, ofs_meshes,
        dst_iqm.num_va, dst_iqm.num_v, ofs_va,
        dst_iqm.num_tri, ofs_tri, ofs_adj,
        dst_iqm.num_joints, ofs_joints,
        num_joints, ofs_poses,
        len(anim_records), ofs_anims,
        num_frames, total_fc, ofs_frames,
        ofs_bounds,
        dst_iqm.num_comment, ofs_comment,
        0, 0,
    )
    out[: len(new_hdr)] = new_hdr

    tmp_path = out_path + '.tmp'
    with open(tmp_path, 'wb') as f:
        f.write(out)
    os.replace(tmp_path, out_path)
    return filesize, total_fc


# ---------------------------------------------------------------------------
# Built-in Skeleton Retargeting Profiles (Clazy UE4 -> Target)
# ---------------------------------------------------------------------------

PROFILES = {
    'joker': {
        'src_pelvis': 'pelvis',
        'dst_pelvis': 'Hip',
        # Target feet Z in bind pose (Joker has origin at center, feet at -36.0)
        'src_foot_z': 0.0,
        'dst_foot_z': -36.0,
        # Reference native clip in target IQM for unmapped secondary bones
        # (fingers, knife grip, coat tails, collar, mask) so hands hold the
        # weapon and mantle drapes naturally instead of sticking out in T-pose.
        'rest_anim': 'a00wait1.nuanmb',
        'rest_frame': 0,
        # Structural bones in the target chain that must stay at bind pose
        # (not copied from rest_anim, which rotates Trans for fighting stance).
        'keep_bind': [
            'Trans', 'Rot', 'Doyle', 'Throw', 'ClavicleC', 'LegC',
            'SleeveL', 'H_SleeveL', 'SleeveR', 'H_SleeveR',
            'H_WristL', 'H_WristR', 'H_LegL', 'H_LegR',
        ],
        # Mapped bones in parent-before-child topological order:
        #   (src_bone, dst_bone, align_spec)
        # align_spec is either None (identity alignment: upright torso/head)
        # or (src_child, dst_child, hint_vec) for 2-axis limb alignment.
        'bone_map': [
            ('pelvis',     'Hip',       None),
            ('spine_01',   'Waist',     None),
            ('spine_03',   'Bust',      None),
            ('neck_01',    'Neck',      None),
            ('head',       'Head',      None),
            ('clavicle_l', 'ClavicleL', ('upperarm_l', 'ShoulderL', (1.0, 0.0, 0.0))),
            ('clavicle_r', 'ClavicleR', ('upperarm_r', 'ShoulderR', (1.0, 0.0, 0.0))),
            ('upperarm_l', 'ShoulderL', ('lowerarm_l', 'ArmL',      (1.0, 0.0, 0.0))),
            ('upperarm_r', 'ShoulderR', ('lowerarm_r', 'ArmR',      (1.0, 0.0, 0.0))),
            ('lowerarm_l', 'ArmL',      ('hand_l',     'HandL',     (1.0, 0.0, 0.0))),
            ('lowerarm_r', 'ArmR',      ('hand_r',     'HandR',     (1.0, 0.0, 0.0))),
            ('hand_l',     'HandL',     ('middle_01_l','HaveL',     (1.0, 0.0, 0.0))),
            ('hand_r',     'HandR',     ('middle_01_r','HaveR',     (1.0, 0.0, 0.0))),
            ('thigh_l',    'LegL',      ('calf_l',     'KneeL',     (1.0, 0.0, 0.0))),
            ('thigh_r',    'LegR',      ('calf_r',     'KneeR',     (1.0, 0.0, 0.0))),
            ('calf_l',     'KneeL',     ('foot_l',     'FootL',     (1.0, 0.0, 0.0))),
            ('calf_r',     'KneeR',     ('foot_r',     'FootR',     (1.0, 0.0, 0.0))),
            ('foot_l',     'FootL',     ('ball_l',     'ToeL',      (0.0, 0.0, 1.0))),
            ('foot_r',     'FootR',     ('ball_r',     'ToeR',      (0.0, 0.0, 1.0))),
            ('ball_l',     'ToeL',      None),
            ('ball_r',     'ToeR',      None),
        ],
    },
}

# Juliet shares Joker's limb hierarchy, but her bind pose faces -Y.
PROFILES['damus'] = dict(PROFILES['joker'], rest_anim='a00wait1.nuanmb.001',
                         keep_bind=PROFILES['joker']['keep_bind'] + ['HaveL', 'HaveR'],
                         bind_yaw=90.0)

# Collier: CSO jennifer2.mdl converted by Tools/mdl_to_iqm.py (3ds Max Biped,
# 39 bones, no fingers). The bind pose faces -Y like Juliet's, and its root was
# lowered 36 units so the bind stands on the sequences' floor (feet at -36).
# Biped has four spine links to UE4's three; Spine1 keeps its bind bend.
# Hands and toes have no child to aim at, so they reuse their parent's
# alignment ('parent'): the forearm/foot alignment already absorbs the
# A-pose vs bind-pose limb angle, and the hand/toe keep their bind offset.
PROFILES['collier'] = {
    'src_pelvis': 'pelvis',
    # Drive the Biped root, not Bip01 Pelvis: some skin is weighted to Bip01
    # itself and would stay behind (a long spike) when the hips drop.
    'dst_pelvis': 'Bip01',
    'src_foot_z': 0.0,
    'dst_foot_z': -36.0,
    'bind_yaw': 90.0,
    'rest_anim': 'idle1',
    'rest_frame': 0,
    'keep_bind': ['Bip01 Pelvis', 'Bip01 Spine1'],
    'verify_bones': ('Bip01 Head', 'Bip01 R Hand', 'Bip01 L Foot', 'Bip01 R Foot'),
    'bone_map': [
        ('pelvis',     'Bip01',            None),
        ('spine_01',   'Bip01 Spine',      None),
        ('spine_02',   'Bip01 Spine2',     None),
        ('spine_03',   'Bip01 Spine3',     None),
        ('neck_01',    'Bip01 Neck',       None),
        ('head',       'Bip01 Head',       None),
        ('clavicle_l', 'Bip01 L Clavicle', ('upperarm_l', 'Bip01 L UpperArm', (1.0, 0.0, 0.0))),
        ('clavicle_r', 'Bip01 R Clavicle', ('upperarm_r', 'Bip01 R UpperArm', (1.0, 0.0, 0.0))),
        ('upperarm_l', 'Bip01 L UpperArm', ('lowerarm_l', 'Bip01 L Forearm',  (1.0, 0.0, 0.0))),
        ('upperarm_r', 'Bip01 R UpperArm', ('lowerarm_r', 'Bip01 R Forearm',  (1.0, 0.0, 0.0))),
        ('lowerarm_l', 'Bip01 L Forearm',  ('hand_l',     'Bip01 L Hand',     (1.0, 0.0, 0.0))),
        ('lowerarm_r', 'Bip01 R Forearm',  ('hand_r',     'Bip01 R Hand',     (1.0, 0.0, 0.0))),
        ('hand_l',     'Bip01 L Hand',     'parent'),
        ('hand_r',     'Bip01 R Hand',     'parent'),
        ('thigh_l',    'Bip01 L Thigh',    ('calf_l',     'Bip01 L Calf',     (1.0, 0.0, 0.0))),
        ('thigh_r',    'Bip01 R Thigh',    ('calf_r',     'Bip01 R Calf',     (1.0, 0.0, 0.0))),
        ('calf_l',     'Bip01 L Calf',     ('foot_l',     'Bip01 L Foot',     (1.0, 0.0, 0.0))),
        ('calf_r',     'Bip01 R Calf',     ('foot_r',     'Bip01 R Foot',     (1.0, 0.0, 0.0))),
        ('foot_l',     'Bip01 L Foot',     ('ball_l',     'Bip01 L Toe0',     (0.0, 0.0, 1.0))),
        ('foot_r',     'Bip01 R Foot',     ('ball_r',     'Bip01 R Toe0',     (0.0, 0.0, 1.0))),
        ('ball_l',     'Bip01 L Toe0',     'parent'),
        ('ball_r',     'Bip01 R Toe0',     'parent'),
    ],
}

# ArchStiletto: MHP3 hunter (mhp3_hunter.iqm, 36 joints, Monster Hunter rig).
# Both binds face +X. Only the torso, head and legs follow the Clazy clip:
# the arms and the Switch Axe (parented to AL-03) keep the native
# weapon_02_001 two-handed grip relative to the chest, so both hands stay on
# the axe in every retargeted clip (sokky 2026-12-30).
# The bind stands with its soles at -87.1 while gameplay feet sit at -36, so
# the pelvis is raised 51.1 in world space. Leg scale is thigh-to-sole
# (42.1) over Clazy's thigh height (38.8), not COG height.
PROFILES['mhp3'] = {
    'src_pelvis': 'pelvis',
    'dst_pelvis': 'COG',
    'src_foot_z': 0.0,
    'dst_foot_z': -87.1,
    'hip_scale': 42.1 / 38.8,
    'pelvis_offset': (0.0, 0.0, 51.1),
    'rest_anim': 'weapon_02_001',
    'rest_frame': 0,
    'keep_bind': ['Bone.255', 'Armature', 'NULL', 'WST-00'],
    'verify_bones': ('HD-00', 'AR-03', 'LL-02', 'LR-02'),
    'bone_map': [
        ('pelvis',   'COG',   None),
        ('spine_01', 'BD-00', None),
        ('spine_03', 'BD-01', None),
        ('neck_01',  'NK-00', None),
        ('head',     'HD-00', None),
        ('thigh_l',  'LL-00', ('calf_l', 'LL-01', (1.0, 0.0, 0.0))),
        ('thigh_r',  'LR-00', ('calf_r', 'LR-01', (1.0, 0.0, 0.0))),
        ('calf_l',   'LL-01', ('foot_l', 'LL-02', (1.0, 0.0, 0.0))),
        ('calf_r',   'LR-01', ('foot_r', 'LR-02', (1.0, 0.0, 0.0))),
        ('foot_l',   'LL-02', 'parent'),
        ('foot_r',   'LR-02', 'parent'),
    ],
}

DEFAULT_VAGRANT_CLIPS = [
    # Throw / Combat / Ready
    'WpAttack_Hand_1R',
    'Attack_Hand_Ready',
    'Attack_Kick_A',
    # Crouch-walk & Turn-in-place
    'Mvm_Walk_Front',
    'Mvm_Walk_Front_L',
    'Mvm_Walk_Front_R',
    # Wall run & Wall hold & Wall jump
    'LoWall_LDash_Loop',
    'LoWall_LBoost_Loop',
    'LoWall_RDash_Loop',
    'LoWall_RBoost_Loop',
    'Wall_Vertical_Dash_Loop',
    'Wall_Climb_Hold',
    'Jmp_Move_Left_Keep',
    'Jmp_Move_Right_Keep',
    # Air stall
    'Jmp_TurnAir_Left_Keep',
    'Jmp_TurnAir_Right_Keep',
    # Air dash / air dodge / drop
    'Jmp_SideAir_C_Keep',
    'Esc_BoostDash_Air_Front',
    'Esc_BoostDash_Air_Front_L45',
    'Esc_BoostDash_Air_Front_R45',
    'Esc_BoostDash_Air_Back',
    'Esc_BoostDash_Air_Back_L45',
    'Esc_BoostDash_Air_Back_R45',
    'Esc_BoostDash_Down_Fwd',
    'Esc_BoostDash_Down',
    # Slide & Pain flinch
    'Esc_Slide_Start',
    'Esc_Slide_Loop',
    'Esc_Slide_End',
    'Dam_Stand_Stumble',
]


def build_retarget_tables(src_iqm, dst_iqm, profile):
    src_bind_wp, src_bind_wq, _ = src_iqm.fk(src_iqm.bind_local())
    dst_bind_wp, dst_bind_wq, _ = dst_iqm.fk(dst_iqm.bind_local())

    # Align the reference axes only. Keep the mesh and native clips untouched.
    if profile.get('bind_yaw'):
        half = math.radians(profile['bind_yaw']) / 2
        yaw = (0, 0, math.sin(half), math.cos(half))
        dst_bind_wp = [qrot(yaw, p) for p in dst_bind_wp]
        dst_bind_wq = [qmul(yaw, q) for q in dst_bind_wq]

    src_pelvis_i = src_iqm.jmap[profile['src_pelvis']]
    dst_pelvis_i = dst_iqm.jmap[profile['dst_pelvis']]

    src_hip_h = src_bind_wp[src_pelvis_i][2] - profile['src_foot_z']
    dst_hip_h = dst_bind_wp[dst_pelvis_i][2] - profile['dst_foot_z']
    hip_scale = profile.get('hip_scale') or dst_hip_h / src_hip_h

    # For each mapped bone, compute Q_src_ref = R_align * Q_src_bind, and
    # precompute Q_conv = inv(Q_src_ref) * Q_dst_bind? No:
    # Q_dst_world(t) = Q_src_world(t) * inv(Q_src_ref) * Q_dst_bind?
    # Careful with order!
    # World delta of source relative to canonical aligned reference pose:
    #   Q_delta_world(t) = Q_src_world(t) * inv(Q_src_ref)   (Wait: check!)
    # Let's verify:
    #   Suppose source bone is in its canonical pose matching target bind pose:
    #   Q_src_world = Q_src_ref = R_align * Q_src_bind.
    #   Then Q_delta_world = Q_src_ref * inv(Q_src_ref) = I -> Q_dst_world = Q_dst_bind!
    #   Now suppose source rotates in world space by W_rot from canonical pose:
    #   Q_src_world = W_rot * Q_src_ref.
    #   Then Q_delta_world = (W_rot * Q_src_ref) * inv(Q_src_ref) = W_rot!
    #   And Q_dst_world = Q_delta_world * Q_dst_bind = W_rot * Q_dst_bind!
    #   WAIT: check what happens when source is in its own A-pose bind (Q_src_world = Q_src_bind):
    #   Q_delta_world = Q_src_bind * inv(R_align * Q_src_bind) = inv(R_align)!
    #   So Q_dst_world = inv(R_align) * Q_dst_bind -> rotates Joker's T-pose arm DOWN
    #   by ~50 deg into Clazy's A-pose! EXACTLY RIGHT!
    mappings = []
    r_aligns = {}
    for src_name, dst_name, align_spec in profile['bone_map']:
        si = src_iqm.jmap[src_name]
        di = dst_iqm.jmap[dst_name]
        if align_spec == 'parent':
            # Reuse the nearest mapped ancestor's alignment (end bones with no child).
            r_align = (0.0, 0.0, 0.0, 1.0)
            anc = dst_iqm.joints[di]['parent']
            while anc >= 0:
                if anc in r_aligns:
                    r_align = r_aligns[anc]
                    break
                anc = dst_iqm.joints[anc]['parent']
        elif align_spec is not None:
            sc_name, dc_name, hint = align_spec
            sci = src_iqm.jmap[sc_name]
            dci = dst_iqm.jmap[dc_name]
            src_dir = vsub(src_bind_wp[sci], src_bind_wp[si])
            tgt_dir = vsub(dst_bind_wp[dci], dst_bind_wp[di])
            r_align = align_quat_2axis(src_dir, tgt_dir, hint)
        else:
            r_align = (0.0, 0.0, 0.0, 1.0)
        r_aligns[di] = r_align
        q_src_ref = qnorm(qmul(r_align, src_bind_wq[si]))
        q_src_ref_inv = qconj(q_src_ref)
        mappings.append((si, di, q_src_ref_inv, dst_bind_wq[di], src_name, dst_name))

    # Build base local TRS template for unmapped bones
    base_trs = list(dst_iqm.bind_local())
    rest_anim_name = profile.get('rest_anim')
    keep_bind = set(profile.get('keep_bind', []))
    if rest_anim_name and rest_anim_name in dst_iqm.amap:
        ra = dst_iqm.amap[rest_anim_name]
        rest_trs = dst_iqm.decode_frame(ra['first_frame'] + profile.get('rest_frame', 0))
        for i, j in enumerate(dst_iqm.joints):
            if j['name'] not in keep_bind:
                base_trs[i] = rest_trs[i]

    return {
        'src_pelvis_i': src_pelvis_i,
        'dst_pelvis_i': dst_pelvis_i,
        'src_pelvis_bind_wp': src_bind_wp[src_pelvis_i],
        'dst_bind_local': dst_iqm.bind_local(),
        'hip_scale': hip_scale,
        'pelvis_offset': tuple(profile.get('pelvis_offset', (0.0, 0.0, 0.0))),
        'contacts': damus_contacts(dst_iqm) if profile is PROFILES['damus'] else None,
        'layer_hip': dst_bind_wq[dst_pelvis_i] if profile is PROFILES['damus'] else None,
        'mappings': mappings,
        'base_trs': base_trs,
    }


# Only graph clips that participate in masked blending need a common pelvis.
# Keep the original sequences and indices for fallback rendering and gameplay.
DAMUS_GRAPH_CLIPS = {
    'ag_idle': 'a00wait1.nuanmb.001',
    'ag_walk': 'a01walkslow.nuanmb',
    'ag_run': 'a02run.nuanmb',
    'ag_crouch': 'a05squat.nuanmb',
    'ag_jump': 'a03jumpf.nuanmb.001',
    'ag_rise': 'a03jumpaerialf.nuanmb.001',
    'ag_fall': 'a03jumpf.nuanmb.001',
    'ag_land': 'a05landinglight.nuanmb',
    'ag_charge': 'd00specialnstart.nuanmb',
    'ag_charge_air': 'd00specialairnstart.nuanmb',
    'ag_strike': 'Attack_Hand_1R',
}


def damus_layer_pose(model, frame, hip_rotation):
    """Bake hip swing into both child branches so a Waist mask is aim-stable."""
    jm = model.jmap
    hip = jm['Hip']
    _, rot, _ = model.fk(frame)
    result = list(frame)
    parent = model.joints[hip]['parent']
    t, q, s = frame[hip]
    local = qmul(qconj(rot[parent]), hip_rotation)
    result[hip] = t, qhemi(local, q), s
    delta = qmul(qconj(hip_rotation), rot[hip])
    for bone in ('Waist', 'LegC'):
        i = jm[bone]
        t, q, s = frame[i]
        result[i] = qrot(delta, t), qhemi(qmul(delta, q), q), s
    return result


def damus_contacts(model):
    """Bind-space contact samples for Juliet's IQM float positions and byte weights."""
    arrays = {}
    for i in range(model.num_va):
        kind, _, fmt, size, offset = struct.unpack_from('<5I', model.data, model.ofs_va + 20*i)
        if kind in (0, 4, 5):
            layout = {0: (7, 3, '<3f'), 4: (1, 4, '<4B'), 5: (1, 4, '<4B')}[kind]
            if (fmt, size) != layout[:2]:
                raise ValueError('Unexpected Damus vertex format')
            arrays[kind] = struct.iter_unpack(layout[2], model.data[offset:offset+model.num_v*struct.calcsize(layout[2])])
    pos, rot, _ = model.fk(model.bind_local())
    samples = []
    for v, joints, weights in zip(arrays[0], arrays[4], arrays[5]):
        if not model.joints[joints[0]]['name'].startswith(('Toe', 'Foot', 'Knee', 'Leg', 'Hip')):
            continue
        samples.append([(j, w/255, qrot(qconj(rot[j]), vsub(v, pos[j])))
                        for j, w in zip(joints, weights) if w])
    return samples


def damus_ground(model, frame, samples):
    """Place the lowest skinned leg or foot at standing mins, before render crouch lift."""
    pos, rot, _ = model.fk(frame)
    up = [qrot(qconj(q), (0, 0, 1)) for q in rot]
    floor = min(sum(w * (pos[j][2] + vdot(up[j], v)) for j, w, v in sample)
                for sample in samples)
    t, q, s = frame[0]
    frame[0] = vadd(t, (0, 0, -36 - floor)), q, s


def damus_crouch_walk(frame, crouch):
    # Bake the crouch blend before solving foot contact. Blending grounded
    # endpoints at runtime otherwise puts the toes through the floor.
    for i, ((t, q, s), (ct, cq, _)) in enumerate(zip(frame, crouch)):
        weight = 0.52
        t = vadd(vscale(t, 1-weight), vscale(ct, weight))
        q = qnorm(tuple(a*(1-weight)+b*weight for a,b in zip(q, qhemi(cq, q))))
        frame[i] = t, q, s


def damus_slide_pose(model, frame):
    """Raise the swinging arm about its shoulder to clear the ground."""
    pos, rot, _ = model.fk(frame)
    shoulder, arm, hand = (model.jmap[k] for k in ('ShoulderR', 'ArmR', 'HandR'))
    # The rigid barrel extends 30 units from the elbow, with a 6-unit radius.
    muzzle = vadd(pos[arm], vscale(vnorm(vsub(pos[hand], pos[arm])), 30))
    reach = vsub(muzzle, pos[shoulder])
    clearance = -36 + 6 - pos[shoulder][2]
    if reach[2] >= clearance:
        return
    length = vlen(reach)
    angle = math.asin(clearance / length) - math.asin(reach[2] / length)
    axis = vnorm(vcross(reach, (0, 0, 1)))
    correction = (*vscale(axis, math.sin(angle/2)), math.cos(angle/2))
    parent = model.joints[shoulder]['parent']
    t, q, s = frame[shoulder]
    frame[shoulder] = t, qhemi(qmul(qconj(rot[parent]), qmul(correction, rot[shoulder])), q), s


def retarget_clip(src_iqm, dst_iqm, tables, clip_name, existing_ref_quats):
    crouch_walk = tables['layer_hip'] and clip_name == 'ag_crouch_walk'
    if crouch_walk:
        clip_name = 'Mvm_Walk_Front'
    if clip_name not in src_iqm.amap:
        raise KeyError(f"Clip '{clip_name}' not found in source IQM")
    anim = src_iqm.amap[clip_name]
    src_pelvis_i = tables['src_pelvis_i']
    dst_pelvis_i = tables['dst_pelvis_i']
    dst_pelvis_parent = dst_iqm.joints[dst_pelvis_i]['parent']
    hip_scale = tables['hip_scale']
    src_pelvis_bind_wp = tables['src_pelvis_bind_wp']
    dst_bind_local = tables['dst_bind_local']
    mappings = tables['mappings']
    mapped_dst_set = {m[1] for m in mappings}

    frames_out = []
    bounds_out = []

    # Compute parent world transform of dst pelvis (from bind_local of Trans/Rot)
    base_wp, base_wq, base_ws = dst_iqm.fk(tables['base_trs'])
    pelvis_parent_wq = base_wq[dst_pelvis_parent] if dst_pelvis_parent >= 0 else (0.0, 0.0, 0.0, 1.0)
    pelvis_parent_wq_inv = qconj(pelvis_parent_wq)
    pelvis_parent_ws = base_ws[dst_pelvis_parent] if dst_pelvis_parent >= 0 else (1.0, 1.0, 1.0)

    if crouch_walk:
        squat = dst_iqm.amap['a05squat.nuanmb']
        ref = dst_iqm.decode_frame(squat['first_frame'] + round(0.15 * squat['framerate']))
        crouch = damus_layer_pose(dst_iqm, ref, tables['layer_hip'])

    # Check if clip has horizontal pelvis translation drift (zero mean X/Y only
    # if desired; Clazy in-place clips already keep pelvis X/Y near bind).
    for foff in range(anim['num_frames']):
        src_trs = src_iqm.decode_frame(anim['first_frame'] + foff)
        src_wp, src_wq, _ = src_iqm.fk(src_trs)

        # Start from natural rest pose (fingers/knife/mantle) + bind for structural bones
        dst_trs = list(tables['base_trs'])

        # Compute pelvis translation delta in world space, scaled to target height
        d_world = vsub(src_wp[src_pelvis_i], src_pelvis_bind_wp)
        d_scaled = vadd(vscale(d_world, hip_scale), tables['pelvis_offset'])
        # Convert world delta into dst pelvis parent's local frame
        d_local = qrot(pelvis_parent_wq_inv, d_scaled)
        d_local = (
            d_local[0] / (pelvis_parent_ws[0] or 1.0),
            d_local[1] / (pelvis_parent_ws[1] or 1.0),
            d_local[2] / (pelvis_parent_ws[2] or 1.0),
        )
        bind_t = dst_bind_local[dst_pelvis_i][0]
        dst_pelvis_t = vadd(bind_t, d_local)

        # Solve world rotations for mapped bones top-down
        dst_wq = list(base_wq)
        for si, di, q_src_ref_inv, q_dst_bind_w, _, _ in mappings:
            q_delta_w = qnorm(qmul(src_wq[si], q_src_ref_inv))
            q_target_w = qnorm(qmul(q_delta_w, q_dst_bind_w))

            # Recompute intermediate unmapped ancestors if needed (e.g. ClavicleC, LegC)
            parent = dst_iqm.joints[di]['parent']
            # Walk up to find nearest mapped ancestor or root and update chain
            chain = []
            cur = parent
            while cur >= 0 and cur not in mapped_dst_set and cur > 0:
                chain.append(cur)
                cur = dst_iqm.joints[cur]['parent']
            for anc in reversed(chain):
                ap = dst_iqm.joints[anc]['parent']
                dst_wq[anc] = qnorm(qmul(dst_wq[ap], dst_trs[anc][1])) if ap >= 0 else dst_trs[anc][1]

            p_wq = dst_wq[parent] if parent >= 0 else (0.0, 0.0, 0.0, 1.0)
            q_local = qnorm(qmul(qconj(p_wq), q_target_w))
            q_local = qhemi(q_local, existing_ref_quats[di])
            dst_wq[di] = qnorm(qmul(p_wq, q_local))

            t_use = dst_pelvis_t if di == dst_pelvis_i else dst_bind_local[di][0]
            s_use = dst_bind_local[di][2]
            dst_trs[di] = (t_use, q_local, s_use)

        # Hemisphere-align unmapped joints too
        for ji in range(dst_iqm.num_joints):
            if ji not in mapped_dst_set:
                t, q, s = dst_trs[ji]
                dst_trs[ji] = (t, qhemi(q, existing_ref_quats[ji]), s)

        if tables['layer_hip']:
            if clip_name.startswith('Esc_Slide_'):
                damus_ground(dst_iqm, dst_trs, tables['contacts'])
                damus_slide_pose(dst_iqm, dst_trs)
            elif clip_name == 'Attack_Hand_1R':
                damus_ground(dst_iqm, dst_trs, tables['contacts'])
            elif clip_name.startswith('Mvm_Walk_') or clip_name in ('Attack_Hand_Ready', 'Dam_Stand_Stumble'):
                dst_trs = damus_layer_pose(dst_iqm, dst_trs, tables['layer_hip'])
                if crouch_walk:
                    damus_crouch_walk(dst_trs, crouch)
                if clip_name.startswith('Mvm_Walk_'):
                    damus_ground(dst_iqm, dst_trs, tables['contacts'])

        # Compute generous frame bounds from FK joint positions
        fwp, _, _ = dst_iqm.fk(dst_trs)
        minx = min(p[0] for p in fwp) - 14.0
        miny = min(p[1] for p in fwp) - 14.0
        minz = min(p[2] for p in fwp) - 6.0
        maxx = max(p[0] for p in fwp) + 14.0
        maxy = max(p[1] for p in fwp) + 14.0
        maxz = max(p[2] for p in fwp) + 14.0
        xyrad = max(math.hypot(minx, miny), math.hypot(maxx, maxy),
                    math.hypot(minx, maxy), math.hypot(maxx, miny))
        rad = max(math.sqrt(xyrad * xyrad + minz * minz),
                  math.sqrt(xyrad * xyrad + maxz * maxz))
        bounds_out.append((minx, miny, minz, maxx, maxy, maxz, xyrad, rad))
        frames_out.append(dst_trs)

    return {
        'name': 'ag_crouch_walk' if crouch_walk else clip_name,
        'framerate': anim['framerate'],
        'flags': anim['flags'],
        'frames': frames_out,
        'bounds': bounds_out,
    }


def main():
    ap = argparse.ArgumentParser(description='Retarget animations from source IQM to target IQM')
    ap.add_argument('--src', required=True, help='Source IQM (e.g. clazy_runner.iqm)')
    ap.add_argument('--dst', required=True, help='Target IQM (e.g. joker.iqm)')
    ap.add_argument('--out', required=True, help='Output IQM path')
    ap.add_argument('--profile', default='joker', help='Profile name or JSON config path')
    ap.add_argument('--clips', nargs='*', default=None, help='Clip names to retarget (default: Vagrant shared set)')
    ap.add_argument('--prefix', default='', help='Optional clip name prefix')
    ap.add_argument('--verify', action='store_true', help='Print world-space pose verification stats')
    args = ap.parse_args()

    if args.profile in PROFILES:
        profile = PROFILES[args.profile]
    else:
        with open(args.profile, 'r') as f:
            profile = json.load(f)

    clips = args.clips if args.clips else DEFAULT_VAGRANT_CLIPS

    if args.profile == 'damus' and not args.clips:
        clips = [c for c in clips if c not in ('Attack_Kick_A', 'WpAttack_Hand_1R')]
        clips.extend(['Attack_Hand_1R', 'ag_crouch_walk'])

    src_iqm = IQMFile(args.src)
    dst_iqm = IQMFile(args.dst)

    print(f"Source: {args.src} ({src_iqm.num_joints} joints, {src_iqm.num_anims} anims)")
    print(f"Target: {args.dst} ({dst_iqm.num_joints} joints, {dst_iqm.num_anims} anims, {dst_iqm.num_frames} frames)")

    # Decode all existing frames from target IQM verbatim
    existing_names = {a['name'] for a in dst_iqm.anims}
    all_frames = [dst_iqm.decode_frame(i) for i in range(dst_iqm.num_frames)]
    all_anims = list(dst_iqm.anims)
    all_bounds = list(dst_iqm.bounds)

    # Reference quaternion per joint (from existing frame 0 / bind) for consistent hemisphere
    existing_ref_quats = [
        all_frames[0][ji][1] if all_frames else dst_iqm.joints[ji]['q']
        for ji in range(dst_iqm.num_joints)
    ]

    tables = build_retarget_tables(src_iqm, dst_iqm, profile)
    print(f"Hip height scale ratio: {tables['hip_scale']:.4f}")

    added = 0
    for cname in clips:
        out_name = args.prefix + cname
        if len(out_name) > 31:
            raise ValueError(f"Clip name '{out_name}' exceeds 31-char IQM/engine limit!")
        if out_name in existing_names:
            print(f"  [skip] {out_name} already exists in target")
            continue
        res = retarget_clip(src_iqm, dst_iqm, tables, cname, existing_ref_quats)
        first_frame = len(all_frames)
        all_frames.extend(res['frames'])
        all_bounds.extend(res['bounds'])
        all_anims.append({
            'name': out_name,
            'name_ofs': None,
            'first_frame': first_frame,
            'num_frames': len(res['frames']),
            'framerate': res['framerate'],
            'flags': res['flags'],
        })
        existing_names.add(out_name)
        idx = len(all_anims) - 1
        added += 1
        if args.verify:
            mid = res['frames'][len(res['frames']) // 2]
            fwp, _, _ = dst_iqm.fk(mid)
            jm = dst_iqm.jmap
            hp = fwp[jm[profile['dst_pelvis']]]
            names = profile.get('verify_bones', ('Head', 'HandR', 'FootL', 'FootR'))
            hd, hr, fl, fr = (fwp[jm[n]] for n in names)
            print(
                f"  [{idx:2d}] {out_name:28s} nf={len(res['frames']):2d} "
                f"Hip=({hp[0]:+5.1f},{hp[1]:+5.1f},{hp[2]:+5.1f}) "
                f"Head=({hd[0]:+5.1f},{hd[1]:+5.1f},{hd[2]:+5.1f}) "
                f"HandR=({hr[0]:+5.1f},{hr[1]:+5.1f},{hr[2]:+5.1f}) "
                f"FootL_z={fl[2]:+5.1f} FootR_z={fr[2]:+5.1f}"
            )
        else:
            print(f"  [{idx:2d}] {out_name:28s} nf={len(res['frames']):2d} fps={res['framerate']:.0f}")

    if args.profile == 'damus' and not args.clips:
        # Includes the newly retargeted hand strike as well as the native clips.
        sources = {clip['name']: clip for clip in all_anims}
        for name, native in DAMUS_GRAPH_CLIPS.items():
            if name in existing_names:
                continue
            clip = sources[native]
            start = clip['first_frame']
            end = start + clip['num_frames']
            # Juliet has no standalone native fall. Continue from the apex of
            # her jump and hold the final pose through the rest of a long drop.
            if name == 'ag_fall':
                start += round(0.5 * clip['framerate'])
            all_anims.append(dict(clip, name=name, name_ofs=None,
                                  first_frame=len(all_frames), num_frames=end-start))
            for i in range(start, end):
                frame = damus_layer_pose(dst_iqm, all_frames[i], tables['layer_hip'])
                all_frames.append(frame)
                bounds = all_bounds[i]
                if name == 'ag_crouch':
                    # Allow for the fingertips touching the floor in the held squat.
                    t, q, scale = frame[0]
                    frame[0] = vadd(t, (0, 0, 2.6)), q, scale
                    bounds = (*bounds[:5], bounds[5]+2.6, bounds[6], bounds[7]+2.6)
                all_bounds.append(bounds)
            added += 1

    filesize, total_fc = write_iqm_with_appended_anims(
        dst_iqm, all_frames, all_anims, all_bounds, args.out
    )
    print(
        f"Wrote {args.out}: +{added} clips ({len(all_anims)} total anims, "
        f"{len(all_frames)} frames, {total_fc} channels, {filesize:,} bytes)"
    )


if __name__ == '__main__':
    main()
