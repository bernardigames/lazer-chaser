"""Measure in meters. Furniture faces Blender +Y, which becomes Godot -Z."""

import os, sys

sys.path.insert(0, os.path.dirname(__file__))
from textiles import texture, unwrap
from forms import *


def block(group, mat, c, d, r=0, steps=2):
    x, y, z = (a / 2 for a in d)
    verts = [(s * x, t * y, u * z) for u in (-1, 1) for t in (-1, 1) for s in (-1, 1)]
    faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)]
    if r:
        bm = bmesh.new()
        for v in verts:
            bm.verts.new(v)
        bm.verts.ensure_lookup_table()
        for face in faces:
            bm.faces.new([bm.verts[i] for i in face])
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=r, segments=steps, profile=0.5, affect="EDGES")
        bm.verts.index_update()
        verts = [v.co.copy() for v in bm.verts]
        faces = [[v.index for v in face.verts] for face in bm.faces]
        bm.free()
    add(group, mat, [V(v) + V(c) for v in verts], faces, steps > 1 and bool(r))


def ring(x, y, z, w, d, p=0.35, n=32):
    return [
        (x + w / 2 * signed(cos(tau * i / n), p), y + d / 2 * signed(sin(tau * i / n), p), z)
        for i in range(n)
    ]


def seam(group, mat, x, y, z, w, d, r=0.005, n=32, p=0.28):
    tube(group, mat, ring(x, y, z, w, d, p, n), r, 5, axis=(0, 0, 1), loop=True)


def spindle(g, m, x, y, profile, n=10):
    loft(g, m, [ring(x, y, z, 2 * r, 2 * r, 1, n) for z, r in profile])


def finish(name, size, origin="base"):
    colors = dict(
        Walnut="694633",
        Edge="ae7550",
        Oak="936445",
        Ink="493125",
        Braid="78b1aa",
        Patina="355655",
        Brass="d89c54",
        Ivory="fcf0d9",
        Plaster="ead6bb",
        Sage="809884",
        Thread="f5cda6",
        Coral="c9694a",
        Scarlet="dd3b2c",
        Vermilion="f45138",
        Lining="942527",
        Blue="2a5ca8",
        Denim="173c84",
        Sole="d8cbbc",
        Snow="fff8ec",
        Vent="766254",
        Butter="ffce48",
        Amber="df8425",
        Caramel="b85f25",
        Honey="f8b244",
    )
    names = {part[0] for group in pieces.values() for part in group}
    if name == "throw_pillow":
        names.add("Linen")
    if name == "tote_red":
        names.add("Lining")
    for m in sorted(names):
        if m in colors:
            paint(m, colors[m], 0.31 if m == "Brass" else 0.68, 0.62 if m == "Brass" else 0)
        else:
            paint(m, "ffffff", 0.5 if m == "Grain" else 0.86, image=texture(m))
    objects = [mesh(k) for k in list(pieces)]
    verts = [v for o in objects for v in o.data.vertices]
    lo, hi = [V([fn(v.co[i] for v in verts) for i in range(3)]) for fn in (min, max)]
    shift = dict(base=0, center=-0.5, top=-1)[origin]
    for v in verts:
        v.co = [
            ((v.co[i] - lo[i]) / (hi[i] - lo[i]) + (-0.5 if i < 2 else shift)) * size[i]
            for i in range(3)
        ]
    for o in objects:
        o.data.update()
        # Keep the shell connected for normal calculation before assigning the reverse.
        if o.name == "Pillow":
            o.data.materials.append(materials["Linen"])
            for f in o.data.polygons:
                if f.center.y < 0 and f.material_index == 0:
                    f.material_index = len(o.data.materials) - 1
        if o.name == "Canvas":
            o.data.materials.append(materials["Lining"])
            for f in o.data.polygons:
                if 90 <= f.index < 126 or f.index == 127:
                    f.material_index = 1
        unwrap(o)
        if name not in (
            "wall",
            "floor_tile",
            "rug",
            "tote_red",
            "blanket_pile",
            "throw_pillow",
            "croc_white",
        ):
            # Preserve broad flat panels while letting their roundovers catch soft light.
            mod = o.modifiers.new("Panel normals", "WEIGHTED_NORMAL")
            mod.weight = 38
            mod.keep_sharp = True
    export(name)


def floor_tile():
    block("Tile", "Sandstone", (0, 0, -0.01), (0.5, 0.5, 0.02))
    finish("floor_tile", (0.5, 0.5, 0.02), "top")


def rug():
    # Rounded corners, one continuous woven top.
    loft("Weave", "Kilim", [ring(0, 0, z, 3.6, 2.8, 0.115, 20) for z in (-0.01, 0)], False)
    finish("rug", (3.6, 2.8, 0.01), "top")


def wall():
    block("Panel", "Plaster", (0, -0.01, 1.60), (1, 0.08, 3.2))
    block("Skirting", "Ivory", (0, 0.04, 0.065), (1, 0.02, 0.13))
    block("Moulding", "Thread", (0, 0.038, 0.139), (1, 0.016, 0.018))
    finish("wall", (1, 0.1, 3.2))


def window():
    block("Beyond", "Garden", (0, -0.077, 0.98), (2.9, 0.006, 1.88))
    for x in (-1.41, -0.47, 0.47, 1.41):
        block("Frame", "Ivory", (x, -0.025, 0.975), (0.072, 0.092, 1.91), 0.009, 2)
    for z in (0.08, 0.95, 1.884):
        block("Frame", "Ivory", (0, -0.025, z), (2.9, 0.098, 0.058), 0.01, 2)
    block("Sill", "Ivory", (0, 0, 0.031), (3, 0.16, 0.062), 0.012)
    tube("Rail", "Brass", [(-1.49, 0.043, 1.93), (1.49, 0.043, 1.93)], 0.019, 10, (0, 1, 0))
    for s in (-1, 1):

        def fold(i, t):
            x = i / 26
            return (
                s * (1.47 - (0.48 - 0.17 * sin(pi * t)) * x),
                0.041 + 0.028 * cos(tau * 5 * x + 0.8 * t),
                0.093 + 1.83 * t + 0.02 * sin(5 * pi * x) * (1 - t) + 0.07 * x * (1 - t),
            )

        # Thin closed pleated fabric, cut following the scalloped hem.
        rows = []
        for t in (0, 0.03, 0.31, 0.56, 0.82, 1):
            front = [fold(i, t) for i in range(27)]
            rows.append(front + [(x, y - 0.011, z) for x, y, z in reversed(front)])
        loft("Drapes", "Linen", rows)
        for t in (0.46,):
            tube(
                "Drapes",
                "Brass" if t > 0.1 else "Thread",
                [V(fold(i, t)) + V((0, 0.003, 0)) for i in range(27)],
                0.009,
                5,
                (0, 0, 1),
            )
    finish("window", (3, 0.16, 1.95))


def couch_teal():
    for x in (-1.34, 1.34):
        for y in (-0.454, 0.454):
            block("Feet", "Walnut", (x, y, 0.065), (0.136, 0.136, 0.13), 0.015)
    block("Base", "DeepTeal", (0, 0, 0.2), (2.96, 1.16, 0.202), 0.057, 4)
    seam("Base", "Braid", 0, 0, 0.257, 2.948, 1.148, 0.005, 40, 0.125)
    block("Back", "DeepTeal", (0, -0.527, 0.50), (2.92, 0.146, 0.61), 0.064, 4)
    for i in (-1, 0, 1):
        x = i * 0.864
        g = "Seat_" + str(i + 2)
        block(g, "Lagoon", (x, 0.094, 0.37), (0.865, 1.008, 0.18), 0.071, 5)
        seam(g, "Braid", x, 0.094, 0.369, 0.862, 1.001, 0.005, 44, 0.16)
        block("Back", "Lagoon", (x, -0.499, 0.633), (0.867, 0.197, 0.414), 0.09, 5)
        path = [(a, -0.498, z + 0.633) for a, z, _ in ring(x, 0, 0, 0.865, 0.404, 0.26, 36)]
        tube("Back", "Braid", path, 0.0045, 5, (0, 1, 0), loop=True)
    for x in (-1.4, 1.4):
        block("Arms", "DeepTeal", (x, 0, 0.382), (0.20, 1.194, 0.536), 0.091, 5)
        path = [(a, 0.55, z + 0.382) for a, z, _ in ring(x, 0, 0, 0.183, 0.502, 0.45, 28)]
        tube("Arms", "Braid", path, 0.005, 6, (0, 1, 0), loop=True)
    finish("couch_teal", (3, 1.2, 0.84))


def table(dining):
    w, d, z, h = (2.1, 1.3, 0.78, 0.64) if dining else (2, 1.1, 0.54, 0.42)
    block("Top", "Walnut", (0, 0, h + 0.032), (w - 0.038, d - 0.038, 0.064), 0.018, 3)
    block("Top", "Edge", (0, 0, h + 0.051), (w - 0.012, d - 0.012, 0.023), 0.008)
    count = 5 if dining else 4
    for i in range(count):
        block(
            "Top",
            "Grain",
            (0, (i + 0.5 - count / 2) * d / count, (z + h + 0.054) / 2),
            (w, d / count, z - h - 0.054),
            0.013,
            2,
        )
    for i, x in enumerate((-0.5 * w + 0.05, 0.5 * w - 0.05)):
        for j, y in enumerate((-0.5 * d + 0.05, 0.5 * d - 0.05)):
            g = "Leg_" + str(2 * i + j + 1)
            if dining:
                spindle(
                    g,
                    "Patina",
                    x,
                    y,
                    [
                        (0, 0.033),
                        (0.025, 0.04),
                        (0.067, 0.031),
                        (0.12, 0.034),
                        (0.335, 0.044),
                        (0.363, 0.029),
                        (0.38, 0.046),
                        (0.406, 0.048),
                        (0.435, 0.033),
                        (0.47, 0.05),
                        (0.513, 0.047),
                        (0.54, 0.038),
                        (0.554, 0.049),
                        (0.64, 0.049),
                    ],
                    8,
                )
                spindle(g, "Brass", x, y, [(0.442, 0.04), (0.455, 0.044)], 8)
            else:
                block(g, "Grain", (x, y, h / 2), (0.1, 0.1, h), 0.009, 2)
                block(g, "Walnut", (x, y, 0.017), (0.098, 0.098, 0.034), 0.008, 1)
    finish("dining_table" if dining else "coffee_table", (w, d, z))


def dining_chair():
    for x in (-0.365, 0.365):
        for y in (-0.315, 0.315):
            block("Legs", "Patina", (x, y, 0.18), (0.07, 0.07, 0.36), 0.009)
        block("Back", "Patina", (x, -0.314, 0.696), (0.07, 0.07, 0.608), 0.016)
    block("Seat", "Grain", (0, 0, 0.398), (0.8, 0.7, 0.076), 0.028, 3)
    block("Seat", "Moss", (0, 0.018, 0.432), (0.773, 0.632, 0.056), 0.026, 3)
    block("Back", "Grain", (0, -0.314, 0.913), (0.789, 0.072, 0.159), 0.03, 3)
    for x in (-0.23, 0, 0.23):
        block("Back", "Patina", (x, -0.314, 0.652), (0.067, 0.042, 0.42), 0.015)
    finish("dining_chair", (0.8, 0.7, 1))


def side_table():
    block("Cabinet", "Walnut", (0, 0, 0.355), (0.603, 0.596, 0.573), 0.029, 3)
    block("Cabinet", "Oak", (0, 0, 0.075), (0.623, 0.61, 0.081), 0.021)
    block("Top", "Grain", (0, 0, 0.661), (0.66, 0.66, 0.078), 0.02, 3)
    for z in (0.236, 0.484):
        block("Drawers", "Grain", (0, 0.307, z), (0.542, 0.035, 0.227), 0.016)
        oval("Drawers", "Brass", (0, 0.341, z), (0.037, 0.025, 0.037), 10, 6)
    for x in (-0.243, 0.243):
        for y in (-0.244, 0.244):
            block("Feet", "Walnut", (x, y, 0.037), (0.086, 0.086, 0.074), 0.01, 1)
    finish("side_table", (0.66, 0.66, 0.70))


def ottoman():
    block("Foot", "Walnut", (0, 0, 0.046), (0.98, 0.78, 0.092), 0.031)
    block("Base", "Velvet", (0, 0, 0.198), (1.08, 0.88, 0.288), 0.09, 4)
    block("Seat", "Apricot", (0, 0, 0.354), (1.1, 0.9, 0.172), 0.08, 4)
    for z in (0.122, 0.356):
        seam(
            "Seat" if z > 0.3 else "Base",
            "Thread",
            0,
            0,
            z,
            1.096 if z > 0.3 else 1.069,
            0.896 if z > 0.3 else 0.87,
            0.006,
            32,
            0.21,
        )
    finish("ottoman", (1.1, 0.9, 0.44))


def throw_pillow():
    def pinch(x, y, z):
        u, v = x / 0.21, z / 0.2
        return x * (0.87 + 0.13 * v * v), y * (1 + 0.038 * cos(23 * u) * v**4), z * (0.92 + 0.08 * u * u)

    oval("Pillow", "Diamonds", (0, 0, 0), (0.21, 0.12, 0.2), 28, 16, 0.48, warp=pinch)
    # Reversible cushion. The back surface carries the plain material.
    path = [pinch(x, 0, z) for x, z, _ in ring(0, 0, 0, 0.42, 0.40, 0.48, 32)]
    tube("Pillow", "Thread", path, 0.0037, 4, (0, 1, 0), loop=True)
    finish("throw_pillow", (0.42, 0.24, 0.40), "center")


def blanket_pile():
    # Offset folds and uneven hems. Two closed surfaces, draped over low mounds.
    for layer, (cloth, w, d, dx, dy) in enumerate(
        [("Apricot", 1.5, 1.2, 0, 0), ("Linen", 1.15, 0.88, -0.115, 0.127)]
    ):

        def pt(t, r, z):
            u, v = signed(cos(t), 0.64), signed(sin(t), 0.64)
            x, y = r * u * w / 2, r * v * d / 2
            ripple = sin(7 * t + layer + 2 * r) + 0.42 * cos(11 * t - 2 * r)
            h = (
                0.037
                + 0.126 * layer
                + 0.11 * (1 - r * r)
                + 0.033 * ripple * r
                + 0.052 * cos(21 * x - 6 * y + layer) * sin(7 * y + layer)
                + 0.058 * sin(21 * y + 5 * x + sin(x * 11))
            )
            h += layer * (0.07 * (1 - r * r) + 0.04 * cos(x * 19 - 9 * y))
            h += 0.047 * abs(sin(5 * t + 8 * r)) * r
            return (
                dx + x + 0.031 * sin(5 * t + layer) * r,
                dy + y + 0.035 * cos(6 * t + layer) * r,
                max(0.014 + 0.108 * layer, h) + z,
            )

        path = [tau * i / 48 for i in range(48)]
        rows = [
            [pt(a, r, z) for a in path]
            for r, z in [
                (0.24, -0.036),
                (0.67, -0.04),
                (0.93, -0.036),
                (0.99, -0.006),
                (1, 0.013),
                (0.98, 0.028),
                (0.94, 0.035),
                (0.86, 0.04),
                (0.74, 0.043),
                (0.61, 0.046),
                (0.49, 0.05),
                (0.37, 0.05),
                (0.25, 0.05),
                (0.12, 0.05),
            ]
        ]
        loft("Fold_" + str(layer + 1), cloth, rows)
        tube(
            "Fold_" + str(layer + 1),
            "Thread" if not layer else "Ivory",
            [pt(a, 0.99, 0.023) for a in path],
            0.006,
            5,
            (0, 0, 1),
            loop=True,
        )
    # A rolled-over edge on the highest fold.
    tube(
        "Fold_2",
        "Linen",
        [
            (x, 0.08 + 0.095 * sin(7 * x), 0.24 + 0.06 * cos(8 * x))
            for x in [-0.58, -0.49, -0.38, -0.27, -0.16, -0.05, 0.06, 0.17, 0.28, 0.37]
        ],
        [0.012, 0.059, 0.09, 0.11, 0.087, 0.115, 0.086, 0.093, 0.051, 0.012],
        10,
        (0, 0, 1),
    )
    finish("blanket_pile", (1.5, 1.2, 0.28))


def tote_red():
    contour = [
        (-0.29, -0.19),
        (-0.23, -0.203),
        (-0.13, -0.214),
        (0.045, -0.201),
        (0.19, -0.216),
        (0.29, -0.19),
        (0.30, -0.13),
        (0.253, -0.018),
        (0.298, 0.113),
        (0.291, 0.194),
        (0.23, 0.216),
        (0.09, 0.204),
        (-0.086, 0.217),
        (-0.193, 0.203),
        (-0.29, 0.19),
        (-0.3, 0.105),
        (-0.257, 0.0),
        (-0.296, -0.11),
    ]

    def rim(z, k, wave):
        return [
            (
                x * k + 0.011 * sin(1.9 * i + z * 10) * wave,
                y * k + 0.009 * sin(i * 2 + z * 8) * wave,
                z + wave * (0.013 * sin(i * 2) + 0.007 * cos(i * 3)),
            )
            for i, (x, y) in enumerate(contour)
        ]

    layers = [
        rim(z, k, t)
        for z, k, t in [
            (0, 0.91, 0),
            (0.032, 0.987, 0.4),
            (0.117, 0.962, 1),
            (0.331, 0.99, 1),
            (0.462, 1, 0.83),
            (0.467, 0.968, 0.83),
            (0.442, 0.95, 0.8),
            (0.053, 0.91, 0),
        ]
    ]
    loft("Canvas", "Scarlet", layers)
    # Contrasting reverse faces inside the mouth.
    for z in (0.432, 0.466):
        tube("Hem", "Vermilion", rim(z, 1.009, 0.83), 0.005, 5, (0, 0, 1), loop=True)
    for s in (-1, 1):
        path = [(-0.144, 0.213 * s, 0.294), (-0.144, 0.218 * s, 0.449)]
        for i in range(13):
            a = pi * i / 12
            path.append((-0.144 * cos(a), s * (0.218 - 0.046 * sin(a)), 0.472 + 0.13 * sin(a)))
        path.extend([(0.144, 0.218 * s, 0.449), (0.144, 0.213 * s, 0.294)])
        tube("Handles", "Blue", path, 0.024, 8, axis=(1, 0, 0), flat=0.24)
        for x in (-0.144, 0.144):
            block("Handles", "Blue", (x, s * 0.216, 0.381), (0.046, 0.013, 0.17), 0.003, 1)
            for z in (0.313, 0.427):
                block("Handles", "Denim", (x, s * 0.224, z), (0.039, 0.003, 0.006))
    finish("tote_red", (0.60, 0.44, 0.62))


def croc_white():
    # A rounded moulded sole, high toe box, scooped footbed and heel sling.
    def outline(z, scale):
        return [
            (x * (1 + 0.18 * y / 0.16) * scale, y * scale, z)
            for x, y, _ in ring(0, 0, z, 0.138, 0.32, 0.78, 20)
        ]

    loft("Sole", "Sole", [outline(z, k) for z, k in [(0, 0.93), (0.009, 1), (0.034, 1), (0.041, 0.94)]])
    loft("Welt", "Snow", [outline(z, k) for z, k in [(0.014, 1.002), (0.023, 1.002)]])
    loft("Footbed", "Thread", [outline(z, k) for z, k in [(0.037, 0.91), (0.043, 0.89)]])
    rows = []
    for y, w, h in [
        (-0.036, 0.066, 0.121),
        (-0.017, 0.069, 0.124),
        (0.047, 0.074, 0.113),
        (0.102, 0.068, 0.091),
        (0.139, 0.046, 0.072),
        (0.154, 0.018, 0.059),
    ]:
        rows.append(
            [
                (w * cos(pi * i / 12), y, 0.032 + (h - 0.032) * sin(pi * i / 12) ** 0.69)
                for i in range(13)
            ]
        )
    loft("Upper", "Snow", rows)
    tube("Rim", "Ivory", rows[0], 0.004, 5, (0, 1, 0))
    for y, w, h in [(0.023, 0.072, 0.1175), (0.062, 0.072, 0.107), (0.097, 0.068, 0.093)]:
        for x in (-0.038, 0, 0.038):
            z = 0.032 + (h - 0.032) * (1 - (x / w) ** 2) ** 0.345
            oval("Vents", "Vent", (x, y, z), (0.0085, 0.009, 0.0028), 7, 3, rot=(-0.34, x * 11, 0))
    sling = [
        (0.069 * cos(pi * i / 14), -0.019 - 0.138 * sin(pi * i / 14), 0.082 + 0.032 * sin(pi * i / 14))
        for i in range(15)
    ]
    tube("Heel_strap", "Snow", sling, 0.016, 6, (0, 0, 1), flat=0.28)
    for x in (-0.069, 0.069):
        oval("Stud", "Vent", (x, -0.019, 0.082), (0.006, 0.015, 0.015), 8, 4)
        oval("Stud", "Ivory", (x * 1.065, -0.019, 0.082), (0.004, 0.008, 0.008), 7, 4)
    finish("croc_white", (0.15, 0.32, 0.13), "center")


def treat(biscuit):
    g = "Baked" if biscuit else "Rubber"
    mat = "Honey" if biscuit else "Butter"
    outline = [
        (0.60, 0.46),
        (0.71, 0.87),
        (0.85, 1),
        (0.96, 0.83),
        (1, 0.47),
        (0.98, 0.19),
        (0.91, 0),
        (0.98, -0.19),
        (1, -0.47),
        (0.96, -0.83),
        (0.85, -1),
        (0.71, -0.87),
        (0.6, -0.46),
    ]
    outline += [(-x, -y) for x, y in outline]

    def position(x, y, z):
        return (x, -z, y) if biscuit else (x, y, z)

    levels = (
        [(-1, 0.87), (-0.66, 1), (0.66, 1), (1, 0.87)]
        if biscuit
        else [(-1, 0.74), (-0.88, 0.89), (-0.5, 0.98), (0, 1), (0.5, 0.98), (0.88, 0.89), (1, 0.74)]
    )
    loft(g, mat, [[position(x * k, y * k, z) for x, y in outline] for z, k in levels])
    if biscuit:
        for x, y, r in [
            (0, -0.18, 0.165),
            (-0.225, 0.098, 0.072),
            (0, 0.216, 0.072),
            (0.225, 0.098, 0.072),
        ]:
            oval("Paw_stamp", "Caramel", position(x, y, -1), (r * 0.54, 0.035, r), 7, 4)
    else:
        for x in (-0.22, 0, 0.22):
            # Match the toy's cross section, keeping each molded grip proud of the body.
            path = [
                (x, 0.46 * k * sign, z)
                for sign in (1, -1)
                for z, k in (levels if sign == 1 else reversed(levels))
            ]
            tube("Grip", "Amber", path, 0.046, 4, (1, 0, 0), loop=True)
    if biscuit:
        finish("biscuit", (0.22, 0.08, 0.12), "center")
    else:
        finish("bone_toy", (0.32, 0.13, 0.10), "center")


if __name__ == "__main__":
    for build in [
        couch_teal,
        floor_tile,
        lambda: table(False),
        window,
        tote_red,
        wall,
        rug,
        lambda: table(True),
        side_table,
        dining_chair,
        ottoman,
        throw_pillow,
        blanket_pile,
        croc_white,
        lambda: treat(False),
        lambda: treat(True),
    ]:
        reset()
        build()
