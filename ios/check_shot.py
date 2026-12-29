from pathlib import Path
import struct
import sys
import zlib


def pixels(png):
    if not png.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError("Invalid PNG signature")
    offset = 8
    data = bytearray()
    while True:
        size, kind = struct.unpack_from(">I4s", png, offset)
        end = offset + 8 + size
        chunk = png[offset + 8:end]
        if zlib.crc32(kind + chunk) != struct.unpack_from(">I", png, end)[0]:
            raise ValueError("Invalid PNG checksum")
        offset = end + 4
        if kind == b"IHDR":
            width, height, depth, color, compression, method, interlace = struct.unpack(">IIBBBBB", chunk)
            channels = {0: 1, 2: 3, 4: 2, 6: 4}.get(color)
            if not width or not height or not channels or depth != 8 or compression or method or interlace:
                raise ValueError("Unsupported PNG format")
        elif kind == b"IDAT":
            data.extend(chunk)
        elif kind == b"IEND":
            break
    stride = width * channels
    raw = zlib.decompress(data)
    if len(raw) != height * (stride + 1):
        raise ValueError("Invalid PNG size")
    return width, height, channels, raw


def unfilter(row, previous, channels, mode):
    if mode == 0:
        return
    if mode > 4:
        raise ValueError("Invalid PNG filter")
    for i in range(len(row)):
        left = row[i - channels] if i >= channels else 0
        above = previous[i]
        if mode == 1:
            predictor = left
        elif mode == 2:
            predictor = above
        elif mode == 3:
            predictor = (left + above) // 2
        else:
            corner = previous[i - channels] if i >= channels else 0
            estimate = left + above - corner
            a, b, c = abs(estimate - left), abs(estimate - above), abs(estimate - corner)
            predictor = left if a <= b and a <= c else above if b <= c else corner
        row[i] = (row[i] + predictor) & 255


def blank(png):
    width, height, channels, raw = pixels(png)
    xs = [(2 * i + 1) * width // 128 * channels for i in range(64)]
    ys = {(2 * i + 1) * height // 128 for i in range(64)}
    stride = width * channels
    previous = bytearray(stride)
    colors = 1 if channels < 3 else 3
    low, high = [255] * colors, [0] * colors
    for y in range(height):
        start = y * (stride + 1)
        row = bytearray(raw[start + 1:start + 1 + stride])
        unfilter(row, previous, channels, raw[start])
        previous = row
        if y in ys:
            for x in xs:
                for c in range(colors):
                    value = row[x + c]
                    low[c] = min(low[c], value)
                    high[c] = max(high[c], value)
                    if high[c] - low[c] > 8:
                        return False
    return True


def check(path):
    png = path.read_bytes()
    if not blank(png):
        return 0
    earlier = path.with_name("simulator_30.png")
    if earlier.is_file() and earlier.read_bytes() == png:
        print("FAIL blank screenshots at 30 and 50 seconds are identical")
    else:
        print("FAIL blank screenshot", path)
    return 1


if __name__ == "__main__":
    try:
        sys.exit(check(Path(sys.argv[1])))
    except (OSError, ValueError, struct.error, zlib.error) as error:
        sys.exit(f"FAIL {error}")
