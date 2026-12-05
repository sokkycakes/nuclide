"""Repair QWD animation playback for the known September 18 cached client.

Creates a separate demo and a separately checksummed, playback-only CSQC cache.
The original demo/cache and all network decoders remain byte-for-byte intact.
Rejects other client builds rather than risking a protocol-incompatible upgrade.
"""
from pathlib import Path
import argparse
import ctypes
import gzip
import hashlib
import json
import re
import struct

CLIENT_SHA256 = 'f7f3f5e061106f2458ee2745db7c30e84889493333ba2ecdae644ae210e0c977'


def folded_md4(data):
    api = ctypes.WinDLL('advapi32', use_last_error=True)
    provider, digest = ctypes.c_void_p(), ctypes.c_void_p()
    assert api.CryptAcquireContextW(ctypes.byref(provider), None, None, 1, 0xf0000000)
    try:
        assert api.CryptCreateHash(provider, 0x8002, None, 0, ctypes.byref(digest))
        assert api.CryptHashData(digest, data, len(data), 0)
        value, size = ctypes.create_string_buffer(16), ctypes.c_uint(16)
        assert api.CryptGetHashParam(digest, 2, value, ctypes.byref(size), 0)
        a, b, c, d = struct.unpack('<4I', value.raw)
        return a ^ b ^ c ^ d
    finally:
        if digest:
            api.CryptDestroyHash(digest)
        api.CryptReleaseContext(provider, 0)


def patch_client(data):
    assert hashlib.sha256(data).hexdigest() == CLIENT_SHA256, 'Unsupported client build'
    patched = bytearray(data)
    header = struct.unpack_from('<23I', data)
    assert header[0] == 7 and header[21] == 0
    # Validated 16-bit FTE statements: OP_RETURN=43, OP_STORE_F=31,
    # OP_NE_F=15. Global 296 contains the float constant 1.
    assert struct.unpack_from('<f', data, header[12] + 296 * 4)[0] == 1.0
    edits = [
        # predraw: include the recording player's slot in snapshot animation.
        (75373, (15, 41013, 41014, 41013), (31, 296, 41013, 0)),
        # Predict_EntityUpdate: recorder follows the remote snapshot branch.
        (40764, (15, 42185, 37202, 42185), (31, 296, 42185, 0)),
        # This cache is playback-only: no input replay or prediction rollback.
        (74080, (51, 2570, 0, 0), (43, 0, 0, 0)),
        (74158, (51, 2570, 0, 0), (43, 0, 0, 0)),
    ]
    for statement, expected, replacement in edits:
        offset = header[2] + statement * 8
        assert struct.unpack_from('<4H', data, offset) == expected
        struct.pack_into('<4H', patched, offset, *replacement)
    return bytes(patched)


def rewrite_qwd(data, checksum):
    output = bytearray()
    offset = replacements = records = 0
    while offset < len(data):
        prefix = data[offset:offset + 5]
        assert len(prefix) == 5
        kind = prefix[4]
        offset += 5
        output.extend(prefix)
        if kind == 1:  # dem_read: uint32 size then netchan packet
            size, = struct.unpack_from('<I', data, offset)
            packet = data[offset + 4:offset + 4 + size]
            assert len(packet) == size
            def replace_info(match):
                nonlocal replacements
                info = match[0]
                old = b'\\*csprogs\\0xc5ecd7c\\'
                assert old in info, 'Unexpected client change inside demo'
                replacements += 1
                return info.replace(old, b'\\*csprogs\\0x%x\\' % checksum)
            packet = re.sub(rb'fullserverinfo "[^\x00]+', replace_info, packet)
            output.extend(struct.pack('<I', len(packet)))
            output.extend(packet)
            offset += 4 + size
        else:
            assert kind in (0, 2), 'Unsupported QWD record type'
            size = 36 if kind == 0 else 8  # usercmd + viewangles, or sequences
            assert offset + size <= len(data)
            output.extend(data[offset:offset + size])
            offset += size
        records += 1
    assert replacements > 0
    return bytes(output), {'records': records, 'client_references': replacements}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('demo', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    assert args.demo.resolve() != args.output.resolve(), 'Keep the original recording'
    assert not args.output.exists(), 'Output already exists'
    client = patch_client((root/'base/csprogsvers/c5ecd7c.dat').read_bytes())
    checksum = folded_md4(client)
    raw = gzip.decompress(args.demo.read_bytes())
    repaired, report = rewrite_qwd(raw, checksum)
    cache = root/'base/csprogsvers'/('%x.dat' % checksum)
    if cache.exists():
        assert cache.read_bytes() == client
    else:
        cache.write_bytes(client)
    args.output.write_bytes(gzip.compress(repaired, mtime=0))
    report.update(demo=str(args.output), client=str(cache), checksum=hex(checksum),
                  original_sha256=hashlib.sha256(args.demo.read_bytes()).hexdigest())
    args.output.with_suffix('.repair.json').write_text(json.dumps(report, indent=2))
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
