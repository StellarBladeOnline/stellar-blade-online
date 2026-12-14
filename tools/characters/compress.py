# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# compress.py - rewrites an uncompressed IO Store container (.utoc + .ucas, TOC version 2 or 3, as retoc to-zen writes
# it) as an Oodle Kraken one, laid out like Stellar Blade's own pakchunk containers and Survival Protocol's pak:
# compression method "Oodle", flags Compressed|Indexed, 1 MiB blocks, each block on a 16-byte boundary, a block kept
# raw (method 0) when Kraken does not shrink it. Chunk ids, the directory index and the metas are copied unchanged.
# retoc 0.1.5 writes only uncompressed containers (iostore_writer.rs: compression_method_index = 0).
#
#   python3 -I compress.py <in.utoc> <out.utoc> --oodle <liboo2corelinux64.so.9> [--level 6] [--jobs 5]
#
# Level 6 is Kraken Optimal2, the level SB's own texture chunks match. Every block is decompressed again and compared
# with its source before the files are kept; a mismatch leaves no output. The game decompresses with the Oodle linked
# into SB-Win64-Shipping.exe, so players need no Oodle file. The .pak next to the .utoc is not touched: copy it.
import ctypes, multiprocessing, os, struct, sys

MAGIC = b'-==--==--==--==-'
BLOCK = 1 << 20
KRAKEN = 8
_lib = None

def load(path):
    global _lib
    lib = ctypes.CDLL(path)
    lib.OodleLZ_Compress.restype = ctypes.c_int64
    lib.OodleLZ_Compress.argtypes = [ctypes.c_int, ctypes.c_void_p, ctypes.c_int64, ctypes.c_void_p, ctypes.c_int,
                                     ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int64]
    lib.OodleLZ_Decompress.restype = ctypes.c_int64
    lib.OodleLZ_Decompress.argtypes = [ctypes.c_void_p, ctypes.c_int64, ctypes.c_void_p, ctypes.c_int64, ctypes.c_int,
                                       ctypes.c_int, ctypes.c_int, ctypes.c_void_p, ctypes.c_int64, ctypes.c_void_p,
                                       ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int64, ctypes.c_int]
    _lib = lib

def oodle(level):
    """A block packer on the loaded Oodle library: raw block -> (stored bytes, method 1) or (raw, 0) when no smaller.
    Each packed block is decompressed again and compared with the raw one."""
    def pack(raw):
        out = ctypes.create_string_buffer(len(raw) + 65536 + len(raw) // 8)
        n = _lib.OodleLZ_Compress(KRAKEN, raw, len(raw), out, level, None, None, None, None, 0)
        if n <= 0: raise RuntimeError('OodleLZ_Compress failed (%d)' % n)
        if n >= len(raw): return raw, 0
        z = out.raw[:n]
        back = ctypes.create_string_buffer(len(raw))
        if _lib.OodleLZ_Decompress(z, n, back, len(raw), 1, 0, 0, None, 0, None, None, None, 0, 3) != len(raw) \
                or back.raw != raw:
            raise RuntimeError('a Kraken block does not decompress to its source')
        return z, 1
    return pack

def read_toc(path):
    d = open(path, 'rb').read()
    if d[:16] != MAGIC or d[16] not in (2, 3): raise SystemExit('%s: not a TOC version 2 or 3' % path)
    hs, n, nb, bes, nmc, nml, bsz, dis = struct.unpack_from('<8I', d, 20)
    if hs != 144 or bes != 12 or nmc != 0 or d[80] & 1:
        raise SystemExit('%s: already compressed or an unknown layout' % path)
    p = hs
    ids = d[p:p + n * 12]; p += n * 12
    ol = [(int.from_bytes(d[p + i * 10:p + i * 10 + 5], 'big'), int.from_bytes(d[p + i * 10 + 5:p + i * 10 + 10], 'big'))
          for i in range(n)]
    p += n * 10
    blocks = [int.from_bytes(d[p + i * 12:p + i * 12 + 5], 'little') for i in range(nb)]  # offsets in the .ucas
    p += nb * 12
    rest = d[p:]  # directory index, then one meta (hash + flags) per chunk
    if len(rest) < dis: raise SystemExit('%s: directory index cut short' % path)
    return d[:hs], ids, ol, blocks, bsz, rest

_job = {}

def _init(lib, level, ucas, bsz, blocks):
    if lib: load(lib)
    _job.update(pack=oodle(level) if lib else None, ucas=ucas, bsz=bsz, blocks=blocks)

def _chunk(args):
    """One chunk's blocks of BLOCK bytes, packed. The source chunk is contiguous in an uncompressed .ucas."""
    offset, length, pack = args[0], args[1], args[2] if len(args) > 2 else _job['pack']
    with open(_job['ucas'], 'rb') as f:
        f.seek(_job['blocks'][offset // _job['bsz']] + offset % _job['bsz'])
        data = f.read(length)
    if len(data) != length: raise RuntimeError('chunk at %d cut short' % offset)
    return [(*pack(data[i:i + BLOCK]), len(data[i:i + BLOCK])) for i in range(0, length, BLOCK)]

def compress(src, dst, pack=None, lib=None, level=6, jobs=5):
    """Writes dst (.utoc) and its .ucas. pack (tests) or lib (an Oodle core library) packs each block.
    Returns (uncompressed .ucas size, compressed .ucas size)."""
    hdr, ids, ol, blocks, bsz, rest = read_toc(src)
    ucas_in, ucas_out = src[:-5] + '.ucas', dst[:-5] + '.ucas'
    tmp = [dst + '.part', ucas_out + '.part']
    try:
        nol, table, off = [], [], 0
        with open(tmp[1], 'wb') as fo:
            if pack:
                _init(None, level, ucas_in, bsz, blocks)
                results = (_chunk((o, l, pack)) for o, l in ol)
            else:
                pool = multiprocessing.get_context('fork').Pool(jobs, _init, (lib, level, ucas_in, bsz, blocks))
                results = pool.imap(_chunk, ol, chunksize=1)
            for (o, l), packed in zip(ol, results):
                nol.append((len(table) * BLOCK, l))
                for stored, method, size in packed:
                    pad = (-off) % 16
                    fo.write(b'\0' * pad); off += pad
                    fo.write(stored)
                    table.append(off.to_bytes(5, 'little') + len(stored).to_bytes(3, 'little')
                                 + size.to_bytes(3, 'little') + bytes([method]))
                    off += len(stored)
            if not pack: pool.close(); pool.join()
        h = bytearray(hdr)
        struct.pack_into('<I', h, 28, len(table))                   # compressed block entry count
        struct.pack_into('<III', h, 36, 1, 32, BLOCK)               # one method name of 32 bytes; block size
        h[80] |= 1                                                  # flags: Compressed
        with open(tmp[0], 'wb') as f:
            f.write(h); f.write(ids)
            for o, l in nol: f.write(o.to_bytes(5, 'big') + l.to_bytes(5, 'big'))
            f.write(b''.join(table)); f.write(b'Oodle'.ljust(32, b'\0')); f.write(rest)
        os.replace(tmp[1], ucas_out); os.replace(tmp[0], dst)
    finally:
        for p in tmp:
            if os.path.exists(p): os.remove(p)
    return os.path.getsize(ucas_in), off

def main(a):
    if len(a) < 2 or '--oodle' not in a: sys.exit(__doc__ or 'use: compress.py <in.utoc> <out.utoc> --oodle <lib>')
    def opt(k, d): return a[a.index(k) + 1] if k in a else d
    src, dst = os.path.abspath(a[0]), os.path.abspath(a[1])
    if src == dst: sys.exit('the output must be another file')
    before, after = compress(src, dst, lib=os.path.abspath(opt('--oodle', '')), level=int(opt('--level', 6)),
                             jobs=int(opt('--jobs', 5)))
    print('%s: .ucas %d -> %d bytes (%.3f)' % (os.path.basename(dst), before, after, after / max(1, before)))

if __name__ == '__main__':
    main(sys.argv[1:])
