"""Deterministic, tileable pigment and weave maps, packed into the exported files."""

import os
import tempfile
import numpy as np
import zlib
import struct
from forms import *

cache = {}


def pigment(code):
    return np.array(list(bytes.fromhex(code)), dtype=float)


def texture(kind):
    if kind in cache:
        im = bpy.data.images.get(kind)
        if im:
            return im
    else:
        n = 512 if kind not in ("Kilim", "Grain") else 1024
        y, x = (np.indices((n, n)) + 0.5) / n
        rng = np.random.default_rng(87)

        def noise(f, g=None):
            g = g or f
            a = rng.normal(size=(g, f))
            xx = (x * f).astype(int)
            yy = (y * g).astype(int)
            u, v = (x * f) % 1, (y * g) % 1
            return sum(
                a[(yy + j) % g, (xx + i) % f] * (u if i else 1 - u) * (v if j else 1 - v)
                for i in range(2)
                for j in range(2)
            )

        dust = rng.normal(size=x.shape)
        weave = 4 * dust + 6 * np.sin(tau * x * 128) * np.cos(tau * y * 128) + 2 * noise(31)
        if kind == "Grain":
            phase = y + 0.013 * noise(3, 9) + 0.002 * noise(12, 24)
            grain = np.sin(tau * phase * 34) + 0.6 * np.sin(tau * phase * 91)
            tone = 6 * grain + 5 * noise(8, 154) + 6 * noise(5, 27) + 2 * dust
            pixels = pigment("976140") + tone[:, :, None]
        elif kind == "Sandstone":
            tone = 6 * noise(6) + 5 * noise(13) + 3 * noise(34) + 3 * noise(87) + 3 * dust
            edge = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
            tone += np.interp(edge, [0, 0.004, 0.008, 0.015, 0.03], [-49, -38, 10, 0, 0])
            pixels = pigment("ca9d75") + tone[:, :, None]
        elif kind == "Garden":
            pixels = pigment("fff3ce") + (pigment("bedfeb") - pigment("fff3ce")) * y[:, :, None]
            pixels[y < 0.39 + 0.09 * np.sin(9 * x) + 0.02 * noise(10)] = pigment("bacc91")
            pixels += (7 * noise(24) + 9 * noise(8))[:, :, None]
        elif kind in ("Kilim", "Diamonds"):
            kilim = kind == "Kilim"
            u, v = (x * 9, y * 7) if kilim else (x * 3, y * 3)
            d = abs(u % 1 - 0.5) + abs(v % 1 - 0.5)
            other = abs((u + 0.5) % 1 - 0.5) + abs((v + 0.5) % 1 - 0.5)
            ids = np.select(
                [d < 0.07, d < 0.14, d < 0.18, d < 0.28, d < 0.31, d < 0.39, other < 0.08, other < 0.14],
                [3, 2, 0, 1, 2, 0, 1, 2],
                0,
            )
            if kilim:
                border = np.minimum(np.minimum(u, 9 - u), np.minimum(v, 7 - v))
                ids = np.select(
                    [
                        border < 0.044,
                        border < 0.09,
                        border < 0.145,
                        border < 0.365,
                        border < 0.40,
                        border < 0.46,
                    ],
                    [
                        3,
                        2,
                        4,
                        np.where(abs((u * 4 + v * 4) % 1 - 0.5) + abs(border - 0.25) * 4 < 0.33, 2, 3),
                        4,
                        3,
                    ],
                    ids,
                )
            palette = (
                ["d6b397", "cda687", "edcfac", "924c46", "633d39"]
                if kilim
                else ["f8e8cc", "dc9267", "eabe87", "508785", "874c3c"]
            )
            pixels = np.array([pigment(c) for c in palette])[ids] + weave[:, :, None]
        else:
            base = dict(
                Lagoon="529190",
                DeepTeal="417d7a",
                Linen="efdbba",
                Apricot="e4a57a",
                Moss="6c9780",
                Velvet="b7684f",
            )
            pixels = pigment(base[kind]) + weave[:, :, None]
        data = np.uint8(np.clip(np.rint(pixels), 0, 255))

        def chunk(tag, body):
            return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body))

        raw = b"".join(b"\0" + row.tobytes() for row in data)
        cache[kind] = (
            b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">2I5B", n, n, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw))
            + chunk(b"IEND", b"")
        )
    with tempfile.TemporaryDirectory(dir=Path(__file__).parent) as folder:
        filename = Path(folder) / (kind + ".png")
        filename.write_bytes(cache[kind])
        image = bpy.data.images.load(str(filename), check_existing=False)
        image.name = kind
        image.pack()
        return image


def unwrap(obj):
    data = obj.data
    uv = data.uv_layers.new(name="Cloth")
    for poly in data.polygons:
        name = data.materials[poly.material_index].name
        axis = max(range(3), key=lambda i: abs(poly.normal[i]))
        for j in poly.loop_indices:
            x, y, z = data.vertices[data.loops[j].vertex_index].co
            if name == "Diamonds":
                u, v = x / 0.42 + 0.5, z / 0.4 + 0.5
            elif name == "Kilim":
                u, v = x / 3.6 + 0.5, y / 2.8 + 0.5
            elif name == "Sandstone":
                u, v = x * 2 + 0.5, y * 2 + 0.5
            elif name == "Garden":
                u, v = x / 3 + 0.5, 1 - z / 1.95
            elif name == "Grain" and obj.name.startswith("Leg"):
                u, v = z * 0.87, (x + y) * 1.6
            else:
                u, v = [(y, z), (x, z), (x, y)][axis]
                if name != "Grain":
                    u, v = u * 1.55, v * 1.55
            uv.data[j].uv = (u, v)
