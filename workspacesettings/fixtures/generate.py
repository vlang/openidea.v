#!/usr/bin/env python3
"""Generate deterministic ZIP/JAR fixtures for the translated settings tests."""
from pathlib import Path
import zipfile
import struct

ROOT = Path(__file__).resolve().parent


def archive(name, entries):
    with zipfile.ZipFile(ROOT / name, "w", compression=zipfile.ZIP_DEFLATED) as output:
        for key, value in entries:
            info = zipfile.ZipInfo(key, date_time=(2020, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100600 << 16
            output.writestr(info, value)


archive("settings.zip", [
    ("IntelliJ IDEA Global Settings", ""),
    ("colors/_@user_Darcula.icls", '<scheme name="_@user_Darcula"/>'),
    ("options/editor-font.xml", "<application/>"),
    ("options/vcs.xml", "<application/>"),
    ("keymaps/macOS.xml", "<keymap/>"),
    ("keymaps/nested/ignored.xml", "<keymap/>"),
    ("codestyles/Default.xml", "<code_scheme/>"),
    ("templates/Python.xml", '<templateSet name="Python"/>'),
    ("templates/nested/ignored.xml", "<templateSet/>"),
    ("templates/ignored.txt", "not XML"),
    ("inspection/Strict.xml", "<profile/>"),
    ("installed.txt", "IdeaVIM\n"),
    ("disabled_plugins.txt", ""),
    ("options/mac/keymap.xml", "<application/>"),
    ("options/terminal-font.xml", "<application/>"),
])
archive("other.zip", [("options/editor.xml", "")])
archive("large.zip", [("IntelliJ IDEA Global Settings", ""), ("templates/Python.xml", "x" * ((4 << 20) + 1))])
archive("deps.jar", [("a.class", "")])
archive("vim.jar", [("META-INF/plugin.xml", "<idea-plugin>\n<!-- <id>old</id> --><id> IdeaVIM </id><name>IdeaVim</name>")])
archive("grep.jar", [("META-INF/plugin.xml", "<idea-plugin><name>GrepConsole</name></idea-plugin>")])

# ZipFile's checksum reader validates only at EOF. Rust Take stops without an
# EOF call at its exact 4 MiB bound; only the smaller case must reject the CRC.
for name, length in [('small-badcrc.zip', 32), ('exact-badcrc.zip', 4 << 20), ('above-badcrc.zip', (4 << 20) + 1)]:
    archive(name, [("IntelliJ IDEA Global Settings", ""), ("templates/Python.xml", "x" * length)])
    path = ROOT / name
    with zipfile.ZipFile(path) as zipped:
        info = zipped.getinfo('templates/Python.xml')
        local = info.header_offset
        bad_crc = info.CRC ^ 1
    data = bytearray(path.read_bytes())
    struct.pack_into('<I', data, local + 14, bad_crc)
    cursor = 0
    while (cursor := data.find(b'PK\x01\x02', cursor)) >= 0:
        name_length = struct.unpack_from('<H', data, cursor + 28)[0]
        if data[cursor + 46:cursor + 46 + name_length] == b'templates/Python.xml':
            struct.pack_into('<I', data, cursor + 16, bad_crc)
            break
        cursor += 4
    path.write_bytes(data)
