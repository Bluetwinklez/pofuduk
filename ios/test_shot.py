from pathlib import Path
import struct
import tempfile
import zlib

from check_shot import check


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def screenshot(spread):
    header = struct.pack(">IIBBBBB", 64, 64, 8, 6, 0, 0, 0)
    row = b"\0" + bytes([30, 80, 120, 255, 30 + spread, 80, 120, 255]) * 32
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
            + chunk(b"IDAT", zlib.compress(row * 64)) + chunk(b"IEND", b""))


with tempfile.TemporaryDirectory() as folder:
    shot = Path(folder) / "simulator_50.png"
    earlier = shot.with_name("simulator_30.png")
    for spread, expected in [(0, 1), (8, 1), (9, 0), (200, 0)]:
        shot.write_bytes(screenshot(spread))
        assert check(shot) == expected
        earlier.write_bytes(shot.read_bytes())
        assert check(shot) == expected
    print("RESULT test_shot: ok")
