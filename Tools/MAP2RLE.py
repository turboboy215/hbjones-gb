#!/usr/bin/env python3
"""MAP2RLE.py - Game Boy level map RLE compressor.
Row-major raw .MAP (1 byte/tile) -> .RLE for HBJones.

Format (decoder: see RLE_Unpack in README below):
  Stream of tokens, no end marker. Decoder stops after W*H bytes.
  Control byte C:
    C < $80 : literal run, copy next (C+1) bytes verbatim (1..128)
    C >= $80: repeat run, repeat next 1 byte (C-$80+3) times (3..130)
Data bytes are tile IDs ($00-$FF, your maps use $00-$07).

Usage:
  python3 MAP2RLE.py LEVEL11.MAP LEVEL11.RLE --width 140 --height 18
  python3 MAP2RLE.py --check LEVEL11.MAP LEVEL11.RLE --width 140 --height 18
"""
import argparse
import os
import sys


def encode(data: bytes) -> bytes:
    out = bytearray()
    i = 0
    n = len(data)
    while i < n:
        # Look for repeat run starting at i (min length 3 to be worth it)
        run = 1
        while i + run < n and data[i + run] == data[i] and run < 130:
            run += 1
        if run >= 3:
            out.append(0x80 + (run - 3))
            out.append(data[i])
            i += run
        else:
            # Literal run: collect until a 3+ repeat starts or 128 bytes
            lit_start = i
            lit = bytearray()
            while i < n and len(lit) < 128:
                # peek repeat length at i
                run2 = 1
                while i + run2 < n and data[i + run2] == data[i] and run2 < 130:
                    run2 += 1
                if run2 >= 3:
                    break  # let next iteration emit it as repeat
                lit.append(data[i])
                i += 1
            out.append(len(lit) - 1)  # 0..127 = 1..128 bytes
            out.extend(lit)
    return bytes(out)


def decode(stream: bytes, out_len: int) -> bytes:
    out = bytearray()
    i = 0
    while len(out) < out_len:
        if i >= len(stream):
            raise ValueError("truncated stream")
        c = stream[i]
        i += 1
        if c < 0x80:
            cnt = c + 1
            out.extend(stream[i:i + cnt])
            i += cnt
        else:
            cnt = (c - 0x80) + 3
            out.extend([stream[i]] * cnt)
            i += 1
    if len(out) != out_len:
        raise ValueError("length mismatch")
    return bytes(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src", help="input .MAP raw file")
    ap.add_argument("dst", help="output .RLE file")
    ap.add_argument("--width", type=int, required=True)
    ap.add_argument("--height", type=int, required=True)
    ap.add_argument("--check", action="store_true",
                    help="verify roundtrip after encoding")
    args = ap.parse_args()

    raw = open(args.src, "rb").read()
    expect = args.width * args.height
    if len(raw) != expect:
        print(f"WARNING: {args.src} is {len(raw)} bytes, "
              f"expected {args.width}x{args.height}={expect}. "
              f"Continuing anyway.", file=sys.stderr)

    rle = encode(raw)
    open(args.dst, "wb").write(rle)

    ratio = 100.0 * len(rle) / max(1, len(raw))
    print(f"{args.src} ({len(raw)}B) -> {args.dst} ({len(rle)}B) "
          f"{ratio:.1f}%  W={args.width} H={args.height}")
    # 12-level estimate
    print(f"12 levels like this ~= {len(rle) * 12}B ROM (~{len(rle)*12/1024:.1f}K)")

    if args.check or True:
        back = decode(rle, len(raw))
        assert back == raw, "ROUNDTRIP FAILED"
        print("roundtrip OK")


if __name__ == "__main__":
    main()
