"""Graft CSO's HE-grenade overhand throw onto the single Nata Knife rig.

python Tools/stiletto/add_vagrant_throw.py NATA.mdl HEGRENADE.mdl --textures TEXTURE_FOLDER

Both source models hold their weapon in the left hand.
World-space pose deltas preserve the Nata hand proportions and knife grip.
Existing clips are re-encoded when widening animation quantization ranges;
their decoded poses are checked before the output replaces the runtime MDL.
An appended idle_ready holds the settled equip pose instead of CSO's long
idle inspection/flourish. The original clips keep their sequence indices.
The runtime viewmodel is lowered four units to keep the hands and knife
below the central sightline; --lower can adjust that placement.
"""
import argparse
import math
from pathlib import Path
import struct

import numpy as np

from import_vagrant_viewmodel import ROOT, import_model


class Studio:
    def __init__(self, data):
        self.data = data
        if data[:4] != b"IDST" or self.integer(4) != 10 or self.integer(172) != 1:
            raise ValueError("Expected a v10 model with embedded animations")
        self.bones = self.integer(140)
        self.bone_start = self.integer(144)
        self.names = [self.name(self.bone_start + b * 112) for b in range(self.bones)]
        self.parents = [self.integer(self.bone_start + b * 112 + 32) for b in range(self.bones)]
        self.base = np.array([struct.unpack_from("<6f", data, self.bone_start + b * 112 + 64)
                              for b in range(self.bones)])
        self.scale = np.array([struct.unpack_from("<6f", data, self.bone_start + b * 112 + 88)
                               for b in range(self.bones)])
        start = self.integer(168)
        self.sequences = [bytes(data[start + i * 176:start + (i + 1) * 176])
                          for i in range(self.integer(164))]

    def integer(self, offset):
        return struct.unpack_from("<i", self.data, offset)[0]

    def name(self, offset):
        return bytes(self.data[offset:offset + 32]).split(b"\0")[0].decode("ascii")

    def decode(self, index):
        seq = self.sequences[index]
        frames, blends, start = [struct.unpack_from("<i", seq, o)[0] for o in (56, 120, 124)]
        if blends != 1 or struct.unpack_from("<i", seq, 156)[0]:
            raise ValueError("Only single-blend embedded clips are supported")
        group_start = self.integer(176)
        start += self.integer(group_start + 100)
        poses = np.broadcast_to(self.base, (frames, self.bones, 6)).copy()
        for bone in range(self.bones):
            for channel in range(6):
                offset = struct.unpack_from("<H", self.data, start + bone * 12 + channel * 2)[0]
                if not offset:
                    continue
                cursor = start + bone * 12 + offset
                values = []
                while len(values) < frames:
                    valid, total = self.data[cursor:cursor + 2]
                    if not 0 < valid <= total:
                        raise ValueError("Invalid animation run")
                    run = struct.unpack_from("<%dh" % valid, self.data, cursor + 2)
                    values.extend(run)
                    values.extend([run[-1]] * (total - valid))
                    cursor += (valid + 1) * 2
                poses[:, bone, channel] += np.array(values[:frames]) * self.scale[bone, channel]
        return poses


def matrix(pose):
    x, y, z = pose[3:]
    sx, sy, sz = math.sin(x), math.sin(y), math.sin(z)
    cx, cy, cz = math.cos(x), math.cos(y), math.cos(z)
    result = np.eye(4)
    result[:3, :3] = [[cy * cz, sx * sy * cz - cx * sz, cx * sy * cz + sx * sz],
                      [cy * sz, sx * sy * sz + cx * cz, cx * sy * sz - sx * cz],
                      [-sy, sx * cy, cx * cy]]
    result[:3, 3] = pose[:3]
    return result


def pose(transform):
    r = transform[:3, :3]
    y = math.atan2(-r[2, 0], math.hypot(r[0, 0], r[1, 0]))
    x = math.atan2(r[2, 1], r[2, 2])
    z = math.atan2(r[1, 0], r[0, 0])
    return np.r_[transform[:3, 3], x, y, z]


def world_matrices(local, parents):
    result = []
    for bone, parent in enumerate(parents):
        m = matrix(local[bone])
        result.append(m if parent < 0 else result[parent] @ m)
    return result


def retarget_throw(nata, grenade, nata_idle, knife_hand="left", blade_bone="CSO_GuaDo"):
    index = next(i for i, seq in enumerate(grenade.sequences) if seq[:32].split(b"\0")[0] == b"throw")
    donor = grenade.decode(index)
    donor_idle = world_matrices(grenade.decode(0)[0], grenade.parents)
    target_idle = world_matrices(nata_idle, nata.parents)
    arm_map = {"Bone01": "Bone01", "Bone_Lefthand": "Bone_Lefthand",
               "Bone04": "Bone04", "Bone_Righthand": "Bone_Righthand"}
    mirror = np.eye(4)
    if knife_hand == "right":
        arm_map = {"Bone01": "Bone04", "Bone_Lefthand": "Bone_Righthand",
                   "Bone04": "Bone01", "Bone_Righthand": "Bone_Lefthand"}
        mirror[1, 1] = -1.
    elif knife_hand != "left":
        raise ValueError("Knife hand must be left or right")
    mapping = {nata.names.index(t): grenade.names.index(s) for t, s in arm_map.items()}
    result = []
    for source_pose in donor:
        source_world = world_matrices(source_pose, grenade.parents)
        target_world = []
        local = nata_idle.copy()
        for bone, parent in enumerate(nata.parents):
            if bone in mapping:
                source = mapping[bone]
                delta = mirror @ source_world[source] @ np.linalg.inv(donor_idle[source]) @ mirror
                world = delta @ target_idle[bone]
                local[bone] = pose(world if parent < 0 else np.linalg.inv(target_world[parent]) @ world)
            world = matrix(local[bone])
            target_world.append(world if parent < 0 else target_world[parent] @ world)
        result.append(local)
    result = np.array(result)
    # Euler branches can differ by a full turn; interpolate continuous angles.
    joined = np.concatenate([nata_idle[None], result])
    joined[:, :, 3:] = np.unwrap(joined[:, :, 3:], axis=0)
    result = joined[1:]
    # Ease from the knife's authored idle grip into the grenade windup.
    lead = []
    for frame in range(6):
        t = frame / 6.
        t = t * t * (3. - 2. * t)
        lead.append(joined[0] * (1. - t) + result[0] * t)
    result = np.concatenate([lead, result])
    # Move only the knife bone out of view after release; the hand continues.
    blade = nata.names.index(blade_bone)
    for frame in range(13, len(result)):
        result[frame, blade, :3] = [-1024., 0., 0.]
    return result


def encode(quantized):
    frames, bones, _ = quantized.shape
    data = bytearray(bones * 12)
    for bone in range(bones):
        for channel in range(6):
            values = quantized[:, bone, channel]
            if not np.any(values):
                continue
            offset = len(data) - bone * 12
            if offset > 65535:
                raise ValueError("Animation channel exceeds GoldSrc offset range")
            struct.pack_into("<H", data, bone * 12 + channel * 2, offset)
            for start in range(0, frames, 255):
                chunk = values[start:start + 255]
                valid = len(chunk)
                while valid > 1 and chunk[valid - 2] == chunk[-1]:
                    valid -= 1
                data += bytes([valid, len(chunk)])
                data += struct.pack("<%dh" % valid, *chunk[:valid])
    return data


def add_throw(data, grenade_data, knife_hand="left", blade_bone="CSO_GuaDo"):
    nata, grenade = Studio(data), Studio(grenade_data)
    original = [nata.decode(i) for i in range(len(nata.sequences))]
    throw_clip = retarget_throw(nata, grenade, original[0][0], knife_hand, blade_bone)
    # The source's nine-second "idle" is a knife inspection. Its first/last
    # pose equals the final draw pose; hold that grip without the flourish.
    ready_clip = np.repeat(original[0][:1], 2, axis=0)
    clips = original + [throw_clip, ready_clip]
    maximum = np.max(np.abs(np.concatenate(clips) - nata.base), axis=0)
    scales = np.maximum(np.abs(nata.scale), maximum / 32760.)
    scales = np.maximum(scales, 1e-8)
    data = bytearray(data)
    for bone in range(nata.bones):
        struct.pack_into("<6f", data, nata.bone_start + bone * 112 + 88, *scales[bone])
    # Use the float32 scales that the engine will actually read.
    scales = Studio(data).scale
    sequences = [bytearray(seq) for seq in nata.sequences]
    throw = bytearray(176)
    throw[:6] = b"throw\0"
    struct.pack_into("<f", throw, 32, 30.)
    struct.pack_into("<i", throw, 56, len(throw_clip))
    struct.pack_into("<i", throw, 120, 1)
    sequences.append(throw)
    ready = bytearray(176)
    ready[:11] = b"idle_ready\0"
    struct.pack_into("<f", ready, 32, 1.)
    struct.pack_into("<i", ready, 36, 1)  # STUDIO_LOOPING
    struct.pack_into("<i", ready, 56, len(ready_clip))
    struct.pack_into("<i", ready, 120, 1)
    sequences.append(ready)
    for clip, seq in zip(clips, sequences):
        quantized = np.rint((clip - nata.base) / scales).astype(np.int64)
        if np.max(np.abs(quantized)) > 32767:
            raise ValueError("Animation quantization overflow")
        while len(data) % 4:
            data += b"\0"
        struct.pack_into("<i", seq, 124, len(data))
        data += encode(quantized)
    group = nata.integer(176)
    struct.pack_into("<i", data, group + 100, 0)
    while len(data) % 4:
        data += b"\0"
    struct.pack_into("<ii", data, 164, len(sequences), len(data))
    data += b"".join(sequences)
    struct.pack_into("<i", data, 72, len(data))
    check = Studio(data)
    for index, clip in enumerate(original):
        error = np.abs(check.decode(index) - clip)
        if np.max(error[:, :, :3]) > .02 or np.max(error[:, :, 3:]) > .0005:
            raise ValueError("Existing sequence %s changed beyond quantization tolerance" % index)
    print("Preserved %s original clips; appended throw (%s frames, 30 fps) and steady idle_ready" % (len(original), len(throw_clip)))
    return data


def lower_viewmodel(data, distance):
    """Translate both root bones, moving every animated pose equally."""
    model = Studio(data)
    data = bytearray(data)
    for bone, parent in enumerate(model.parents):
        if parent < 0:
            offset = model.bone_start + bone * 112 + 64 + 8
            height = struct.unpack_from("<f", data, offset)[0]
            struct.pack_into("<f", data, offset, height - distance)
    print("Lowered viewmodel %s units" % distance)
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("nata", type=Path)
    parser.add_argument("grenade", type=Path)
    parser.add_argument("--textures", type=Path)
    parser.add_argument("--lower", type=float, default=4., help="Downward viewmodel offset in model units (default: 4)")
    parser.add_argument("--output", type=Path, default=ROOT / "base/models/v_nataknife.mdl")
    args = parser.parse_args()
    data = import_model(args.nata, args.textures or args.nata.parent / "texture")
    data = add_throw(data, args.grenade.read_bytes())
    data = lower_viewmodel(data, args.lower)
    args.output.write_bytes(data)
    print("Created %s (%s bytes)" % (args.output, len(data)))


if __name__ == "__main__":
    main()
