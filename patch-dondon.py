#!/usr/bin/env python3
"""patch-dondon.py - GGUF header surgery for kaitchup/Qwen4-35B-A3B-dondon-GGUF (IQ2_XS shard 1).

Problem (llama.cpp b13171, also b12973):
    qwen4exp.attention.compress_ratios has wrong array length; expected 41, got 40

Root cause: the GGUF declares block_count=41 (40 trunk blocks + blk.40, an MTP
tail block with nextn_predict_layers=1), but two per-layer metadata arrays carry
only the 40 trunk entries:
    qwen4exp.attention.compress_ratios : INT32 [0,0,0,4] x10  (40 entries)
    qwen4exp.recurrent_layers          : BOOL  [T,T,T,F] x10  (40 entries)
Stock llama.cpp validates both arrays against block_count and refuses to load
in-file-MTP GGUFs of this shape. The download is NOT corrupt.

Fix: append one entry to each array so both have 41 entries:
    compress_ratios  += 4      (blk.40 is a QSA/indexer block)
    recurrent_layers += False
The header grows by 5 bytes (INT32 + BOOL), absorbed by the existing alignment
padding, so data_start is unchanged and tensor data stays byte-identical.

Safety: every pattern is asserted before anything is written; the tensor data
section is streamed through unchanged and its sha256 is printed for comparison
with the original. The original file is never modified.

Usage:
    python patch-dondon.py <shard1-in.gguf> <shard1-out.gguf>

Verified 12 Dec 2026: patched shard loads on llama.cpp b13171 (ROCm, RX 6700 XT),
tensor-data sha256 57efc7166c4c34f3e311a10eddda1edd9d50d0cb63a8b47872f2ee7c76f92d10.
Shard 2 is shared unchanged (hardlink it next to the patched shard 1).
"""
import hashlib
import struct
import sys

GGUF_MAGIC = b"GGUF"
# GGUF value types
T_UINT8, T_INT8, T_UINT16, T_INT16, T_UINT32, T_INT32 = 0, 1, 2, 3, 4, 5
T_FLOAT32, T_BOOL, T_STRING, T_ARRAY = 6, 7, 8, 9
T_UINT64, T_INT64, T_FLOAT64 = 10, 11, 12
SCALAR_SIZE = {T_UINT8: 1, T_INT8: 1, T_BOOL: 1, T_UINT16: 2, T_INT16: 2,
               T_UINT32: 4, T_INT32: 4, T_FLOAT32: 4,
               T_UINT64: 8, T_INT64: 8, T_FLOAT64: 8}
SCALAR_FMT = {T_UINT8: "B", T_INT8: "b", T_BOOL: "B", T_UINT16: "H", T_INT16: "h",
              T_UINT32: "I", T_INT32: "i", T_FLOAT32: "f",
              T_UINT64: "Q", T_INT64: "q", T_FLOAT64: "d"}


def read_string(buf, pos):
    (n,) = struct.unpack_from("<Q", buf, pos)
    pos += 8
    return buf[pos:pos + n].decode("utf-8"), pos + n


def write_string(s):
    b = s.encode("utf-8")
    return struct.pack("<Q", len(b)) + b


def read_value(buf, pos, vtype):
    if vtype == T_STRING:
        return read_string(buf, pos)
    if vtype == T_ARRAY:
        (etype,) = struct.unpack_from("<I", buf, pos)
        pos += 4
        (count,) = struct.unpack_from("<Q", buf, pos)
        pos += 8
        vals = []
        for _ in range(count):
            v, pos = read_value(buf, pos, etype)
            vals.append(v)
        return (etype, vals), pos
    fmt = "<" + SCALAR_FMT[vtype]
    (v,) = struct.unpack_from(fmt, buf, pos)
    return v, pos + SCALAR_SIZE[vtype]


def write_value(vtype, value):
    if vtype == T_STRING:
        return write_string(value)
    if vtype == T_ARRAY:
        etype, vals = value
        out = struct.pack("<I", etype) + struct.pack("<Q", len(vals))
        for v in vals:
            out += write_value(etype, v)
        return out
    return struct.pack("<" + SCALAR_FMT[vtype], value)


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: patch-dondon.py <shard1-in.gguf> <shard1-out.gguf>")
    src, dst = sys.argv[1], sys.argv[2]

    with open(src, "rb") as f:
        header = f.read(24)
        assert header[:4] == GGUF_MAGIC, "not a GGUF file"
        version, n_tensors, n_kv = struct.unpack_from("<IQQ", header, 4)
        assert version == 3, f"expected GGUF v3, got {version}"
        print(f"version={version} tensors={n_tensors} kv={n_kv}")

        # Read the whole KV section (small) and remember where tensor infos start.
        kv = []
        pos = 24
        buf = header + f.read(1 << 20)  # KV section of this file fits in 1 MiB
        for _ in range(n_kv):
            key, pos = read_string(buf, pos)
            (vtype,) = struct.unpack_from("<I", buf, pos)
            pos += 4
            value, pos = read_value(buf, pos, vtype)
            kv.append([key, vtype, value])
        kv_end = pos

        # --- Assertions: this patch is only for the exact known layout. ---
        d = {k: (t, v) for k, t, v in kv}
        assert d["general.architecture"][1] == "qwen4exp", "architecture is not qwen4exp"
        assert d["qwen4exp.block_count"][1] == 41, "block_count != 41"
        assert d["qwen4exp.nextn_predict_layers"][1] == 1, "nextn_predict_layers != 1"
        ct, cr = d["qwen4exp.attention.compress_ratios"]
        rt, rl = d["qwen4exp.recurrent_layers"]
        assert ct == T_ARRAY and cr[0] == T_INT32 and cr[1] == [0, 0, 0, 4] * 10, \
            "compress_ratios pattern mismatch"
        assert rt == T_ARRAY and rl[0] == T_BOOL and rl[1] == [1, 1, 1, 0] * 10, \
            "recurrent_layers pattern mismatch"

        # --- The surgery: 40 -> 41 entries on both arrays. ---
        for entry in kv:
            if entry[0] == "qwen4exp.attention.compress_ratios":
                entry[2] = (T_INT32, entry[2][1] + [4])
            if entry[0] == "qwen4exp.recurrent_layers":
                entry[2] = (T_BOOL, entry[2][1] + [0])

        new_kv = b"".join(write_string(k) + struct.pack("<I", t) + write_value(t, v)
                           for k, t, v in kv)
        growth = len(new_kv) - (kv_end - 24)
        assert growth == 5, f"expected +5 byte growth, got {growth}"

        # Tensor infos follow the KV section; copy them verbatim, then align.
        alignment = d.get("general.alignment", (None, 32))[1] or 32
        f.seek(kv_end)
        # Parse tensor infos to find data_start.
        info_start = kv_end
        f.seek(info_start)
        for _ in range(n_tensors):
            name_len = struct.unpack("<Q", f.read(8))[0]
            f.read(name_len)
            n_dims = struct.unpack("<I", f.read(4))[0]
            f.read(8 * n_dims)
            f.read(4)  # ggml type
            f.read(8)  # offset
        info_end = f.tell()
        data_start = (info_end + alignment - 1) // alignment * alignment
        padding = data_start - info_end
        assert padding >= growth, "not enough alignment padding to absorb +5 bytes"

        f.seek(info_start)
        tensor_infos = f.read(info_end - info_start)
        f.seek(data_start)

        with open(dst, "wb") as out:
            out.write(header)
            out.write(new_kv)
            out.write(tensor_infos)
            out.write(b"\x00" * (padding - growth))
            assert out.tell() == data_start, "data_start moved"
            h = hashlib.sha256()
            while True:
                chunk = f.read(1 << 23)
                if not chunk:
                    break
                h.update(chunk)
                out.write(chunk)

    print(f"tensor data sha256 {h.hexdigest()}")
    print("PATCH DONE")


if __name__ == "__main__":
    main()
