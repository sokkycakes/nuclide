"""Build Collier's right-handed GoldSrc viewmodel from the shipped original.

Reflect local Y in geometry and every bone pose (M * R * M negates X/Z
Euler rotations). Negating the animation scales preserves compressed frames.
Reverse triangle winding as well, so the mirrored surfaces still face out.
Run from any directory with Python; no model compiler is required.
"""
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "base/models/v_kingcobra.mdl"
TARGET = ROOT / "base/models/v_kingcobra_right.mdl"


def mirror(source):
    data = bytearray(source)

    def integer(offset):
        return struct.unpack_from("<i", source, offset)[0]

    def negate(offset):
        value = struct.unpack_from("<f", data, offset)[0]
        struct.pack_into("<f", data, offset, -value)

    def bounds(offset):
        low, high = struct.unpack_from("<f", source, offset + 4)[0], struct.unpack_from("<f", source, offset + 16)[0]
        struct.pack_into("<f", data, offset + 4, -high)
        struct.pack_into("<f", data, offset + 16, -low)

    def records(header, stride):
        return range(integer(header + 4), integer(header + 4) + integer(header) * stride, stride)

    assert source[:4] == b"IDST" and integer(4) == 10
    assert integer(72) == len(source)
    # This asset has embedded textures/animations and no bone controllers.
    assert integer(148) == 0 and integer(172) == 1 and integer(180) > 0
    negate(80)  # eye position Y
    bounds(88)
    bounds(112)
    for bone in records(140, 112):
        for channel in (1, 3, 5):  # translation Y; rotation X/Z
            negate(bone + 64 + channel * 4)
            negate(bone + 88 + channel * 4)
    for hitbox in records(156, 32):
        bounds(hitbox + 8)
    for attachment in records(212, 88):
        for vector in range(4):  # origin and attachment basis
            negate(attachment + 44 + vector * 12)
    for sequence in records(164, 176):
        assert integer(sequence + 156) == 0
        assert integer(sequence + 128) == integer(sequence + 132) == 0
        negate(sequence + 80)  # linear movement Y
        bounds(sequence + 96)

    visited_vectors = set()
    for body in records(204, 76):
        for index in range(integer(body + 64)):
            model = integer(body + 72) + index * 112
            for count_at, vertices_at in ((80, 88), (92, 100)):
                count, start = integer(model + count_at), integer(model + vertices_at)
                for vector in range(count):
                    offset = start + vector * 12 + 4
                    if offset not in visited_vectors:
                        negate(offset)
                        visited_vectors.add(offset)
            for mesh_index in range(integer(model + 72)):
                mesh = integer(model + 76) + mesh_index * 20
                cursor = integer(mesh + 4)
                commands = bytearray()
                triangles = 0
                while True:
                    count = struct.unpack_from("<h", source, cursor)[0]
                    cursor += 2
                    if count == 0:
                        break
                    vertices = [source[cursor + i * 8:cursor + (i + 1) * 8] for i in range(abs(count))]
                    cursor += abs(count) * 8
                    for i in range(2, abs(count)):
                        if count < 0:
                            a, b, c = vertices[0], vertices[i - 1], vertices[i]
                        elif i & 1:
                            a, b, c = vertices[i - 1], vertices[i - 2], vertices[i]
                        else:
                            a, b, c = vertices[i - 2], vertices[i - 1], vertices[i]
                        commands += struct.pack("<h", 3) + a + c + b
                        triangles += 1
                assert triangles == integer(mesh)
                commands += b"\0\0"
                struct.pack_into("<i", data, mesh + 4, len(data))
                data += commands
    struct.pack_into("<i", data, 72, len(data))
    return data


if __name__ == "__main__":
    TARGET.write_bytes(mirror(SOURCE.read_bytes()))
    print(f"Created {TARGET}")
