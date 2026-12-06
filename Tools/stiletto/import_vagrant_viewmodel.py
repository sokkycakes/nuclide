"""Import CSO's Nata Knife with its external indexed hand textures embedded.

Usage:
    python Tools/stiletto/import_vagrant_viewmodel.py "D:/Games/CSOnline Extracted/dstrike/models/v_strong_knife.mdl"

CSO stores these hand textures as 4x1 placeholders in the MDL and resolves
their real size from the texture filename. FTE needs the actual pixels and
palette embedded in the model. The source assets stay untouched.
Use add_vagrant_throw.py to regenerate the runtime version with its added throw.
"""
import argparse
from pathlib import Path
import struct
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "Tools"))
from cso_mdl_decrypt import decrypt_model_bytes


def indexed_bmp(path):
    data = path.read_bytes()
    if data[:2] != b"BM":
        raise ValueError("Not a BMP: %s" % path)
    pixel_start = struct.unpack_from("<I", data, 10)[0]
    header_size, width, height, planes, bits, compression = struct.unpack_from("<IiiHHI", data, 14)
    if header_size < 40 or width <= 0 or not height or planes != 1 or bits != 8 or compression:
        raise ValueError("Expected an uncompressed indexed BMP: %s" % path)
    palette_start = 14 + header_size
    if palette_start + 1024 > pixel_start:
        raise ValueError("Expected a 256-color palette: %s" % path)
    palette = b"".join(data[p + 2:p + 3] + data[p + 1:p + 2] + data[p:p + 1]
                       for p in range(palette_start, palette_start + 1024, 4))
    stride = (width + 3) & ~3
    if pixel_start + stride * abs(height) > len(data):
        raise ValueError("Truncated BMP pixels: %s" % path)
    rows = range(abs(height) - 1, -1, -1) if height > 0 else range(abs(height))
    pixels = b"".join(data[pixel_start + row * stride:pixel_start + row * stride + width]
                      for row in rows)
    return width, abs(height), pixels + palette


def import_model(source, textures):
    data = bytearray(source.read_bytes())
    if len(data) < 244 or data[:4] != b"IDST":
        raise ValueError("Expected a GoldSrc studio model")
    version = struct.unpack_from("<i", data, 4)[0]
    if version in (20, 21):
        decrypt_model_bytes(data)
    elif version != 10:
        raise ValueError("Unsupported model version: %s" % version)
    count, start = struct.unpack_from("<ii", data, 180)
    if start < 244 or start + count * 80 > len(data):
        raise ValueError("Invalid texture table")
    available = {path.name.lower(): path for path in textures.glob("*.bmp")}
    for index in range(count):
        entry = start + index * 80
        name = bytes(data[entry:entry + 64]).split(b"\0")[0].decode("ascii")
        if not name.startswith("#"):
            continue
        texture = available.get(name.lower())
        if texture is None:
            raise FileNotFoundError("Missing external texture: %s" % name)
        width, height, block = indexed_bmp(texture)
        struct.pack_into("<iii", data, entry + 68, width, height, len(data))
        data += block
        print("Embedded %s (%sx%s)" % (name, width, height))
    struct.pack_into("<i", data, 72, len(data))
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--textures", type=Path, help="Defaults to the model folder's texture subfolder")
    parser.add_argument("--output", type=Path, default=ROOT / "base/models/v_nataknife.mdl")
    args = parser.parse_args()
    data = import_model(args.source, args.textures or args.source.parent / "texture")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(data)
    print("Created %s (%s bytes)" % (args.output, len(data)))


if __name__ == "__main__":
    main()
