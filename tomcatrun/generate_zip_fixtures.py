#!/usr/bin/env python3
"""Generate small deterministic archives that exercise the native ZIP64 reader."""
from pathlib import Path
from io import BytesIO
import struct
import zipfile
ROOT = Path(__file__).resolve().parent / 'fixtures'
ROOT.mkdir(exist_ok=True)
buffer = BytesIO()
with zipfile.ZipFile(buffer, 'w', compression=zipfile.ZIP_DEFLATED) as archive:
    for name, content in [('index.jsp', 'zip64 deployment'), ('META-INF/context.xml', '<Context privileged="true"><Resource name="zip64"/></Context>')]:
        info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
        info.compress_type = zipfile.ZIP_DEFLATED
        archive.writestr(info, content)
original = buffer.getvalue()
at = original.rfind(b'PK\x05\x06')
record = list(struct.unpack('<4s4H2IH', original[at:]))
count, central_size, central_at = record[4:7]
zip64 = struct.pack('<4sQ2H2I4Q', b'PK\x06\x06', 44, 45, 45, 0, 0, count, count, central_size, central_at)
locator = struct.pack('<4sIQI', b'PK\x06\x07', 0, at, 1)
record[3] = record[4] = 0xffff
record[5] = record[6] = 0xffffffff
(ROOT / 'zip64.war').write_bytes(original[:at] + zip64 + locator + struct.pack('<4s4H2IH', *record))
# Include an embedded NUL in both copies of the same name. A C-string-only
# archive wrapper would truncate the name before native path validation.
stream = BytesIO()
with zipfile.ZipFile(stream, 'w') as archive:
    info = zipfile.ZipInfo('badXname.txt', date_time=(1980, 1, 1, 0, 0, 0))
    archive.writestr(info, 'must not extract')
(ROOT / 'nul_name.war').write_bytes(stream.getvalue().replace(b'badXname.txt', b'bad\0name.txt'))

# Raw-name fixtures preserve legacy bytes and explicit extra fields. Python's
# high-level writer normalizes names/flags before writing, hiding these cases.
import zlib

def unicode_path(raw, text, *, bad_crc=False, version=1):
    content = text.encode('utf-8') if isinstance(text, str) else text
    checksum = zlib.crc32(raw) ^ (1 if bad_crc else 0)
    data = struct.pack('<BI', version, checksum) + content
    return struct.pack('<HH', 0x7075, len(data)) + data

def raw_archive(filename, entries):
    local, central = bytearray(), bytearray()
    for name, body, extra in entries:
        data = body.encode('utf-8') if isinstance(body, str) else body
        crc, offset = zlib.crc32(data), len(local)
        local += struct.pack('<IHHHHHIIIHH', 0x04034b50, 20, 0, 0, 0, 0x21,
                             crc, len(data), len(data), len(name), len(extra))
        local += name + extra + data
        central += struct.pack('<IHHHHHHIIIHHHHHII', 0x02014b50, 20, 20, 0, 0, 0, 0x21,
                               crc, len(data), len(data), len(name), len(extra), 0,
                               0, 0, 0, offset)
        central += name + extra
    ending = struct.pack('<IHHHHIIH', 0x06054b50, 0, 0, len(entries), len(entries),
                         len(central), len(local), 0)
    (ROOT / filename).write_bytes(local + central + ending)

legacy = b'legacy-name.txt'
bad_crc = b'bad-crc.txt'
bad_utf8 = b'bad-utf8.txt'
repeated = b'duplicate-extra.txt'
raw_archive('name_encoding.war', [
    (b'caf\x82.txt', 'cp437 resource', b''),
    ('normal-Юникод.txt'.encode(), 'unflagged utf8 resource', b''),
    (legacy, 'unicode override', unicode_path(legacy, 'modern-é.txt')),
    (bad_crc, 'ignored invalid CRC', unicode_path(bad_crc, 'must-not-exist.txt', bad_crc=True)),
    (bad_utf8, 'ignored invalid UTF8', unicode_path(bad_utf8, b'\xff')),
    (repeated, 'last original-CRC override', unicode_path(repeated, 'first-extra.txt') + unicode_path(repeated, 'last-extra.txt', version=7)),
    (b'r\x82.txt', 'legacy lookup', b''),
    ('ré.txt'.encode(), 'raw UTF8 lookup wins', b''),
    (b'META-INF/context.xml', '<Context><Resource name="first"/></Context>', b''),
    (b'META-INF/context.xml', '<Context><Resource name="last"/></Context>', b''),
    (b'WEB-INF/classes/Duplicate.class', 'old duplicate class', b''),
    (b'WEB-INF/classes/Duplicate.class', 'final duplicate class', b''),
])
raw_archive('name_encoding_lookup.war', [(b'caf\x82.txt', 'cp437 fallback lookup', b'')])
raw_archive('unicode_descriptor.war', [(b'old-context.xml', '<Context><Resource name="unicode"/></Context>', unicode_path(b'old-context.xml', 'META-INF/context.xml'))])
raw_archive('unicode_name_nul.war', [(b'safe.txt', 'must not extract', unicode_path(b'safe.txt', 'bad\0name.txt'))])
raw_archive('unicode_name_short.war', [(b'safe.txt', 'must not extract', struct.pack('<HH', 0x7075, 4) + b'1234')])
