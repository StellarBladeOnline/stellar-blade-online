#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/characters/compress.py on a small uncompressed TOC version 2 container made here: the header fields SB's
compressed containers carry, the method name, 1 MiB blocks on 16-byte boundaries, a block kept raw when packing does
not shrink it, the chunk lengths, ids, directory index and metas unchanged, and every chunk read back whole. zlib stands
in for Oodle. With SBO_OODLE set to an Oodle core library, the same container goes through real Kraken too.
Run: python3 tests/tools/characters_compress_test.py"""
import os
import random
import struct
import sys
import tempfile
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools' / 'characters'))
import compress  # noqa: E402

MIB = 1 << 20
SRC_BLOCK = 0x10000  # retoc writes 64 KiB blocks


def container(folder, chunks):
    """An uncompressed container like retoc to-zen's: chunks stored back to back, each starting on a block."""
    ids, ol, data = b'', [], bytearray()
    for i, c in enumerate(chunks):
        ids += bytes([i]) * 12
        ol.append((len(data), len(c)))
        data += c + b'\0' * ((-len(c)) % SRC_BLOCK)
    nb = len(data) // SRC_BLOCK
    dindex = b'DIRECTORY-INDEX-' * 3
    hdr = bytearray(144)
    hdr[:16] = compress.MAGIC
    hdr[16] = 2
    struct.pack_into('<8I', hdr, 20, 144, len(chunks), nb, 12, 0, 0, SRC_BLOCK, len(dindex))
    hdr[80] = 8  # Indexed
    table = b''.join((i * SRC_BLOCK).to_bytes(5, 'little') + SRC_BLOCK.to_bytes(3, 'little')
                     + SRC_BLOCK.to_bytes(3, 'little') + b'\0' for i in range(nb))
    metas = b''.join(bytes([0x40 + i]) * 33 for i in range(len(chunks)))
    utoc = os.path.join(folder, 'in.utoc')
    with open(utoc, 'wb') as f:
        f.write(hdr + ids + b''.join(o.to_bytes(5, 'big') + l.to_bytes(5, 'big') for o, l in ol) + table + dindex + metas)
    with open(utoc[:-5] + '.ucas', 'wb') as f:
        f.write(data)
    return utoc, ids, dindex + metas


def read_back(utoc, unpack):
    """Each chunk's bytes as a reader gets them: its blocks, unpacked by method."""
    d = open(utoc, 'rb').read()
    hs, n, nb, bes, nmc, nml, bsz, dis = struct.unpack_from('<8I', d, 20)
    p = hs + n * 12
    ol = [(int.from_bytes(d[p + i * 10:p + i * 10 + 5], 'big'), int.from_bytes(d[p + i * 10 + 5:p + i * 10 + 10], 'big'))
          for i in range(n)]
    p += n * 10
    blocks = [d[p + i * 12:p + i * 12 + 12] for i in range(nb)]
    ucas = open(utoc[:-5] + '.ucas', 'rb').read()
    out = []
    for o, l in ol:
        assert o % bsz == 0, 'a chunk starts inside a block'
        got = b''
        for b in blocks[o // bsz:(o + l - 1) // bsz + 1]:
            off, size, raw, method = (int.from_bytes(b[0:5], 'little'), int.from_bytes(b[5:8], 'little'),
                                      int.from_bytes(b[8:11], 'little'), b[11])
            assert off % 16 == 0, 'a block off a 16-byte boundary'
            stored = ucas[off:off + size]
            got += stored if method == 0 else unpack(stored, raw)
        out.append(got[:l])
    return d, out


def zpack(raw):
    z = zlib.compress(raw, 6)
    return (z, 1) if len(z) < len(raw) else (raw, 0)


def main():
    rng = random.Random(7)
    chunks = [b'A' * (3 * MIB + 12345),                                   # compressible, spans 4 blocks
              bytes(rng.getrandbits(8) for _ in range(150000)),            # random: stays raw
              b'small chunk',
              (b'texel' * 300000)[:MIB]]                                   # exactly one block
    with tempfile.TemporaryDirectory() as t:
        utoc, ids, tail = container(t, chunks)
        dst = os.path.join(t, 'out.utoc')
        before, after = compress.compress(utoc, dst, pack=zpack)
        assert before == os.path.getsize(utoc[:-5] + '.ucas') and after == os.path.getsize(dst[:-5] + '.ucas')
        assert after < before / 3, (before, after)
        d, got = read_back(dst, lambda z, n: zlib.decompress(z))
        assert got == chunks, 'a chunk does not read back whole'
        hs, n, nb, bes, nmc, nml, bsz, dis = struct.unpack_from('<8I', d, 20)
        assert (hs, n, bes, nmc, nml, bsz) == (144, 4, 12, 1, 32, MIB), (hs, n, bes, nmc, nml, bsz)
        assert nb == 4 + 1 + 1 + 1, nb
        assert d[80] == 8 | 1, 'flags must be Indexed|Compressed'
        assert d[16] == 2 and d[144:144 + 48] == ids, 'version and chunk ids unchanged'
        names = d[144 + 4 * 22 + nb * 12:144 + 4 * 22 + nb * 12 + 32]
        assert names == b'Oodle'.ljust(32, b'\0'), names
        assert d.endswith(tail), 'directory index and metas unchanged'
        p = 144 + 4 * 12 + 4 * 10
        methods = [d[p + i * 12 + 11] for i in range(nb)]
        assert methods == [1, 1, 1, 1, 0, 0, 1], methods  # the random chunk and the 11-byte one stay raw
        assert not [f for f in os.listdir(t) if f.endswith('.part')], 'temporary files left'
        # A compressed container is refused, so a pack is never compressed twice.
        try:
            compress.compress(dst, os.path.join(t, 'twice.utoc'), pack=zpack)
            raise AssertionError('a compressed container was taken')
        except SystemExit as e:
            assert 'already compressed' in str(e)
        lib = os.environ.get('SBO_OODLE')
        if lib:
            compress.load(lib)
            real = os.path.join(t, 'kraken.utoc')
            compress.compress(utoc, real, lib=lib, level=4, jobs=2)

            def kraken(z, n):
                back = compress.ctypes.create_string_buffer(n)
                assert compress._lib.OodleLZ_Decompress(z, len(z), back, n, 1, 0, 0, None, 0, None, None, None, 0, 3) == n
                return back.raw
            assert read_back(real, kraken)[1] == chunks, 'Kraken chunks do not read back whole'
            print('characters_compress_test: Kraken checked with', lib)
    print('characters_compress_test ok')


if __name__ == '__main__':
    main()
