#!/usr/bin/env python3
"""Replace entries of a stock APK and leave every other entry byte-identical.

usage: apk_swap.py SRC.apk OUT.apk NAME=FILE [NAME=FILE ...]
e.g.   apk_swap.py MtkSettings.apk new.apk classes.dex=build/classes.dex

Android 9 checks only the digest of AndroidManifest.xml of a system app, so the
manifest must not be replaced. Stored entries stay 4-byte aligned. Only existing
entries can be replaced, new ones cannot be added.
"""
import struct
import sys
import zipfile
import zlib

src, out, *pairs = sys.argv[1:]
repl = dict(p.split("=", 1) for p in pairs)
z = zipfile.ZipFile(src)
missing = set(repl) - set(z.namelist())
if missing or "AndroidManifest.xml" in repl:
    sys.exit("cannot replace: %s" % ", ".join(missing or ["AndroidManifest.xml"]))
raw = open(src, "rb").read()
body, cd = bytearray(), bytearray()
for i in z.infolist():
    h = i.header_offset
    nl, el = struct.unpack("<HH", raw[h + 26:h + 30])
    name = raw[h + 30:h + 30 + nl]
    extra = raw[h + 30 + nl:h + 30 + nl + el]
    data = raw[h + 30 + nl + el:h + 30 + nl + el + i.compress_size]
    crc, cs, us = i.CRC, i.compress_size, i.file_size
    if i.filename in repl:
        new = open(repl[i.filename], "rb").read()
        crc, us = zlib.crc32(new), len(new)
        if i.compress_type == zipfile.ZIP_STORED:
            data = new
        else:
            c = zlib.compressobj(9, zlib.DEFLATED, -15)
            data = c.compress(new) + c.flush()
        cs = len(data)
    if i.compress_type == zipfile.ZIP_STORED:
        if not extra.strip(b"\0"):
            extra = b""
        extra += b"\0" * (-(len(body) + 30 + nl + len(extra)) % 4)
    off = len(body)
    flags = i.flag_bits & ~8
    t = i.date_time
    date = (t[0] - 1980) << 9 | t[1] << 5 | t[2]
    time = t[3] << 11 | t[4] << 5 | t[5] // 2
    body += struct.pack("<IHHHHHIIIHH", 0x04034B50, i.extract_version, flags, i.compress_type,
                        time, date, crc, cs, us, nl, len(extra)) + name + extra + data
    cd += struct.pack("<IHHHHHHIIIHHHHHII", 0x02014B50, i.create_version | i.create_system << 8,
                      i.extract_version, flags, i.compress_type, time, date, crc, cs, us, nl,
                      len(i.extra), len(i.comment), 0, i.internal_attr, i.external_attr, off)
    cd += name + i.extra + i.comment
n = len(z.infolist())
end = struct.pack("<IHHHHIIH", 0x06054B50, 0, 0, n, n, len(cd), len(body), 0)
with open(out, "wb") as f:
    f.write(body + cd + end)
