#!/usr/bin/env python3
"""Extract the embedded Panorama resources from a compiled Stiletto launcher.

The Panorama patcher (built outside git as /workspace/panorama-patcher) keeps
its layout, styles, fonts, art, glyphs and licence texts in a table in
.data.rel.ro. Each record is 32 bytes, little-endian:

    u64 name_length, u64 name_vaddr, u32 size, u32 zlib_size, u64 data_vaddr

and each blob is one zlib stream. This script finds the table by trying every
8-byte-aligned record, checks each blob inflates to its stated size, and
writes the files under OUT_DIR with their embedded paths.

Usage: python3 -I extract_panorama_resources.py LAUNCHER_ELF OUT_DIR
Only reads the file; it never runs it.
"""
import hashlib
import os
import struct
import sys
import zlib


def load_segments(data):
    if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
        sys.exit("not a 64-bit little-endian ELF file")
    phoff, = struct.unpack_from("<Q", data, 0x20)
    phentsize, phnum = struct.unpack_from("<HH", data, 0x36)
    segs = []
    for i in range(phnum):
        p_type, _, p_offset, p_vaddr, _, p_filesz = struct.unpack_from(
            "<IIQQQQ", data, phoff + i * phentsize)
        if p_type == 1:  # PT_LOAD
            segs.append((p_vaddr, p_offset, p_filesz))
    return segs


def to_offset(segs, vaddr, length=1):
    for base, off, size in segs:
        if base <= vaddr and vaddr + length <= base + size:
            return off + vaddr - base
    return None


def record_at(data, segs, pos):
    nl, nptr, usize, csize, dptr = struct.unpack_from("<QQIIQ", data, pos)
    if not (0 < nl < 512 and 0 < csize < (64 << 20) and 0 < usize < (256 << 20)):
        return None
    no = to_offset(segs, nptr, nl)
    do = to_offset(segs, dptr, csize)
    if no is None or do is None:
        return None
    name = data[no:no + nl]
    if not all(32 < c < 127 for c in name):
        return None
    try:
        blob = zlib.decompress(data[do:do + csize])
    except zlib.error:
        return None
    if len(blob) != usize:
        return None
    return name.decode(), blob


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    data = open(sys.argv[1], "rb").read()
    out = sys.argv[2]
    segs = load_segments(data)
    found = {}
    pos = 0
    while pos + 32 <= len(data):
        rec = record_at(data, segs, pos)
        if rec:
            found[pos] = rec
            pos += 32
        else:
            pos += 8
    if not found:
        sys.exit("no embedded resource table found")
    for pos in sorted(found):
        name, blob = found[pos]
        parts = name.split("/")
        if name.startswith("/") or ".." in parts or "" in parts:
            print("skipping unsafe path", repr(name))
            continue
        path = os.path.join(out, *parts)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(blob)
        print(f"{len(blob):9d}  {hashlib.sha256(blob).hexdigest()[:16]}  {name}")
    print(f"{len(found)} resources")


if __name__ == "__main__":
    main()
