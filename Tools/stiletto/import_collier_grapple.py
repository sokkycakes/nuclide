"""Import the hook model from the user's MegaTF installation."""
from pathlib import Path
import argparse
import hashlib
import struct

ROOT = Path(__file__).resolve().parents[2]


def read_pak(path, name):
    data = path.read_bytes()
    magic, offset, length = struct.unpack_from('<4sii', data)
    if magic != b'PACK' or length % 64 or offset + length > len(data):
        raise ValueError('Invalid Quake PAK: ' + str(path))
    for entry in range(offset, offset + length, 64):
        filename, start, size = struct.unpack_from('<56sii', data, entry)
        if filename.split(b'\0')[0].decode('ascii') == name:
            if start < 0 or size < 0 or start + size > len(data):
                raise ValueError('Invalid PAK entry: ' + name)
            return data[start:start + size]
    raise FileNotFoundError(name + ' in ' + str(path))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    args = parser.parse_args()
    output = ROOT / 'base/models/projectiles/collier_grapple'
    output.mkdir(parents=True, exist_ok=True)
    for archive, entry, filename in [
        ('fortress/pak0.pak', 'progs/hook.mdl', 'hook.mdl'),
    ]:
        data = read_pak(args.source / archive, entry)
        if data[:8] != b'IDPO\x06\0\0\0':
            raise ValueError('Expected a Quake MDL: ' + entry)
        (output / filename).write_bytes(data)
        print(filename, len(data), hashlib.sha256(data).hexdigest())


if __name__ == '__main__':
    main()
