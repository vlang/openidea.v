#!/usr/bin/env python3
"""Deterministic ZIP codec regressions, using only Python's standard library."""
from pathlib import Path
import binascii
import io
import struct
import warnings
import zipfile

ROOT = Path(__file__).resolve().parent
MANIFEST = 'META-INF/MANIFEST.MF'
TEXT = b'Bundle-RequiredExecutionEnvironment: JavaSE-25\n'


def archive(name, entries, *, compressed=True, zip64=False):
    stream = io.BytesIO()
    with warnings.catch_warnings():
        warnings.simplefilter('ignore', UserWarning)
        with zipfile.ZipFile(stream, 'w') as writer:
            for entry, data, extra in entries:
                info = zipfile.ZipInfo(entry, (1980, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED if compressed else zipfile.ZIP_STORED
                info.extra = extra
                if zip64:
                    with writer.open(info, 'w', force_zip64=True) as output:
                        output.write(data)
                else:
                    writer.writestr(info, data)
    (ROOT / name).write_bytes(stream.getvalue())


def unicode_path(original, replacement):
    data = b'\x01' + struct.pack('<I', binascii.crc32(original.encode()) & 0xffffffff) + replacement.encode()
    return struct.pack('<HH', 0x7075, len(data)) + data


archive('case_sensitive.zip', [('meta-inf/manifest.mf', TEXT, b'')])
archive('last_duplicate.zip', [(MANIFEST, TEXT.replace(b'25', b'17'), b''), (MANIFEST, TEXT, b'')])
extra = unicode_path('ignored', 'earlier') + unicode_path('ignored', MANIFEST)
archive('unicode_override.zip', [('ignored', TEXT, extra)])
archive('empty_deflated.zip', [(MANIFEST, b'', b'')])
archive('block_deflated.zip', [(MANIFEST, TEXT + b'X' * (32768 - len(TEXT)), b'')])
archive('local_zip64.zip', [(MANIFEST, TEXT, b'')], zip64=True)
archive('invalid_utf8.zip', [(MANIFEST, TEXT + b'\xff', b'')])
archive('bad_crc.zip', [(MANIFEST, TEXT, b'')])
corrupt = bytearray((ROOT / 'bad_crc.zip').read_bytes())
central = corrupt.index(b'PK\x01\x02')
corrupt[central + 16] ^= 1
corrupt[14] ^= 1
(ROOT / 'bad_crc.zip').write_bytes(corrupt)

# A genuine ZIP64 end record and per-entry ZIP64 central metadata, with small
# contents so the regression stays lightweight. No arbitrary archive limit.
base = (ROOT / 'local_zip64.zip').read_bytes()
central = base.index(b'PK\x01\x02')
eocd = base.index(b'PK\x05\x06')
record = bytearray(base[central:eocd])
compressed, uncompressed = struct.unpack_from('<II', record, 20)
local = struct.unpack_from('<I', record, 42)[0]
name_len, extra_len = struct.unpack_from('<HH', record, 28)
extra = struct.pack('<HHQQQ', 1, 24, uncompressed, compressed, local)
struct.pack_into('<II', record, 20, 0xffffffff, 0xffffffff)
struct.pack_into('<I', record, 42, 0xffffffff)
struct.pack_into('<H', record, 30, extra_len + len(extra))
record[46 + name_len + extra_len:46 + name_len + extra_len] = extra
end64_offset = central + len(record)
end64 = struct.pack('<IQHHIIQQQQ', 0x06064b50, 44, 45, 45, 0, 0, 1, 1, len(record), central)
locator = struct.pack('<IIQI', 0x07064b50, 0, end64_offset, 1)
end = struct.pack('<IHHHHIIH', 0x06054b50, 0, 0, 0xffff, 0xffff, 0xffffffff, 0xffffffff, 0)
(ROOT / 'central_zip64.zip').write_bytes(base[:central] + record + end64 + locator + end)
print('generated 9 deterministic ZIP fixtures')
