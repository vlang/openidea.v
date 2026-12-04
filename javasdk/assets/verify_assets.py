#!/usr/bin/env python3
"""Verify the exact upstream Java payloads used by the selected Rust source."""
import hashlib
import json
from pathlib import Path
import zipfile


def main():
    root = Path(__file__).resolve().parent
    source = json.loads((root / 'provenance.json').read_text(encoding='utf-8'))
    assert source['commit'] == '37e2e250e935cbf0f8db9d00535bae027d5045f3'
    assert len(source['assets']) == 6
    for entry in source['assets']:
        path = root / entry['name']
        data = path.read_bytes()
        assert len(data) == entry['bytes'], path
        assert hashlib.sha256(data).hexdigest() == entry['sha256'], path
        header = b'blob ' + str(len(data)).encode('ascii') + b'\0'
        assert hashlib.sha1(header + data).hexdigest() == entry['git_blob'], path
        with zipfile.ZipFile(path) as archive:
            assert len(archive.namelist()) == entry['archive_entries'], path
            assert archive.testzip() is None, path
        print(f"verified {path.name}: {len(data)} bytes, {entry['git_blob']}")
    build = (root / 'openidea-java-build.jar').read_bytes()
    value = 0xcbf29ce484222325
    for byte in build:
        value = ((value ^ byte) * 0x100000001b3) & ((1 << 64) - 1)
    assert f'{value:016x}' == '92cc5db683b0c231'
    print(f'Java build version: {value:016x}')


if __name__ == '__main__':
    main()
