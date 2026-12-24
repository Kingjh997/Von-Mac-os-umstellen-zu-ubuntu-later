#!/usr/bin/env python3
"""Verify an ARM64 iPhoneOS executable and its genuine SwiftUI linkage."""
import struct
import sys
from pathlib import Path

def verify(data):
    if len(data) < 32:
        raise ValueError("truncated Mach-O")
    magic, cpu, subtype, kind, ncmds, size, _, _ = struct.unpack_from("<IiiIIIII", data)
    if (magic, cpu, kind) != (0xFEEDFACF, 0x0100000C, 2):
        raise ValueError("not a thin ARM64 Mach-O executable")
    end = 32 + size
    if end > len(data):
        raise ValueError("truncated load commands")
    pos = 32
    platforms = []
    deps = []
    for _ in range(ncmds):
        if pos + 8 > end:
            raise ValueError("truncated command")
        cmd, length = struct.unpack_from("<II", data, pos)
        if length < 8 or pos + length > end:
            raise ValueError("invalid load command length")
        cmd &= 0x7fffffff
        if cmd == 0x32:
            if length < 24:
                raise ValueError("truncated LC_BUILD_VERSION")
            platforms.append(struct.unpack_from("<I", data, pos + 8)[0])
        if cmd in (0xC, 0x18, 0x1F, 0x23):
            if length < 24:
                raise ValueError("truncated dylib command")
            off = struct.unpack_from("<I", data, pos + 8)[0]
            if not 24 <= off < length:
                raise ValueError("invalid dylib path")
            deps.append(data[pos + off:pos + length].split(b"\0", 1)[0].decode("utf-8"))
        pos += length
    if pos != end or platforms != [2]:
        raise ValueError(f"expected only iPhoneOS device platform (2), got {platforms}")
    if not any("/SwiftUI.framework/SwiftUI" in d for d in deps):
        raise ValueError("no genuine SwiftUI framework load command")
    if any("/var/jb" in d or ".jbroot" in d for d in deps):
        raise ValueError("unexpected jailbreak dependency")
    print("PASS: arm64 iPhoneOS executable; SwiftUI linked")
    print("\n".join(deps))

if __name__ == "__main__":
    try:
        verify(Path(sys.argv[1]).read_bytes())
    except (ValueError, OSError, struct.error) as error:
        sys.exit(f"FAIL: {error}")
