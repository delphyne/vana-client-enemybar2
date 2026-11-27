"""A small PNG reader and writer (8-bit, non-interlaced), so the theme tool needs nothing but Python."""
import struct
import zlib

SIGNATURE = b"\x89PNG\r\n\x1a\n"
CHANNELS = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}


def _paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def read(path):
    """Returns (width, height, rows): rows of (r, g, b, a) tuples."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != SIGNATURE:
        raise ValueError(f"{path}: not a PNG")
    at, chunks = 8, {}
    idat = b""
    while at < len(data):
        (length,), kind = struct.unpack(">I", data[at:at + 4]), data[at + 4:at + 8]
        body = data[at + 8:at + 8 + length]
        if kind == b"IDAT":
            idat += body
        else:
            chunks[kind] = body
        at += 12 + length
    width, height, depth, colour, _, _, interlace = struct.unpack(">IIBBBBB", chunks[b"IHDR"])
    if depth != 8 or interlace != 0 or colour not in CHANNELS:
        raise ValueError(f"{path}: only 8-bit, non-interlaced PNGs are read")
    n = CHANNELS[colour]
    raw = zlib.decompress(idat)
    stride = width * n
    prev = bytearray(stride)
    lines = []
    for y in range(height):
        start = y * (stride + 1)
        kind, line = raw[start], bytearray(raw[start + 1:start + 1 + stride])
        for i in range(stride):
            a = line[i - n] if i >= n else 0
            b = prev[i]
            c = prev[i - n] if i >= n else 0
            if kind == 1:
                line[i] = (line[i] + a) & 255
            elif kind == 2:
                line[i] = (line[i] + b) & 255
            elif kind == 3:
                line[i] = (line[i] + (a + b) // 2) & 255
            elif kind == 4:
                line[i] = (line[i] + _paeth(a, b, c)) & 255
        lines.append(line)
        prev = line
    palette, alphas = chunks.get(b"PLTE", b""), chunks.get(b"tRNS", b"")
    rows = []
    for line in lines:
        row = []
        for x in range(width):
            p = line[x * n:x * n + n]
            if colour == 3:
                i = p[0]
                row.append((palette[i * 3], palette[i * 3 + 1], palette[i * 3 + 2], alphas[i] if i < len(alphas) else 255))
            elif colour == 0:
                row.append((p[0], p[0], p[0], 255))
            elif colour == 4:
                row.append((p[0], p[0], p[0], p[1]))
            elif colour == 2:
                row.append((p[0], p[1], p[2], 255))
            else:
                row.append(tuple(p))
        rows.append(row)
    return width, height, rows


def write(path, rows):
    """Writes rows of (r, g, b, a) tuples as an RGBA PNG."""
    height, width = len(rows), len(rows[0])
    raw = b"".join(b"\x00" + bytes(v for px in row for v in px) for row in rows)

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))

    with open(path, "wb") as f:
        f.write(SIGNATURE + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
