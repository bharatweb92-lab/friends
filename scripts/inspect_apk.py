#!/usr/bin/env python3
"""Inspect a Godot-exported Android APK and report its full contents.

Prints:
  - the complete list of APK (zip) entries with sizes,
  - for each .pck found, the list of packaged game resources
    (project.godot, .tscn, .gd, .json, ...) parsed from the Godot .pck v1
    header, so we can confirm the game resources are actually packaged.

Exit code is 0 if the APK was inspected (even if resources are missing),
so the workflow can always capture the report.
"""
import sys
import zipfile


def list_pck_entries(data: bytes, label: str) -> None:
    """Parse a Godot .pck v1 file and list its entries.

    Format: 4-byte magic 'PKG1', 4-byte big-endian file count, then for each
    file: 4-byte name-length, name bytes, 4-byte big-endian offset, 4-byte
    big-endian size.
    """
    print(f"\n--- pck: {label} ---")
    if data[:4] != b'PKG1':
        print(f"  (pck magic not PKG1: {data[:4]!r}) -- cannot parse")
        return
    count = int.from_bytes(data[4:8], 'big')
    print(f"  pck entries: {count}")
    pos = 8
    for _ in range(count):
        if pos + 4 > len(data):
            print("  (truncated pck header)")
            break
        nl = int.from_bytes(data[pos:pos + 4], 'big')
        pos += 4
        name = data[pos:pos + nl].decode('utf-8', 'replace')
        pos += nl
        off = int.from_bytes(data[pos:pos + 4], 'big')
        pos += 4
        sz = int.from_bytes(data[pos:pos + 4], 'big')
        pos += 4
        print(f"    {name}  ({sz} bytes)")


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: inspect_apk.py <path-to.apk>")
        return 1
    path = sys.argv[1]
    try:
        z = zipfile.ZipFile(path)
    except Exception as e:
        print(f"cannot open APK as zip: {e}")
        return 1

    names = z.namelist()
    print(f"total entries: {len(names)}")
    for n in sorted(names):
        info = z.getinfo(n)
        print(f"  {n}  ({info.file_size} bytes)")

    pck_names = [n for n in names if n.endswith('.pck')]
    if not pck_names:
        print("\nNO .pck found in APK -- game resources are NOT packaged!")
        return 0
    for p in pck_names:
        list_pck_entries(z.read(p), p)
    return 0


if __name__ == '__main__':
    sys.exit(main())
