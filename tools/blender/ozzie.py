"""Ozzie. Clipped curls follow ellipsoid tangents, with swept locks on his face and plume."""

import sys, os

sys.path.insert(0, os.path.dirname(__file__))
from forms import *
from random import Random
from math import atan2

rng = Random(90)
pick = rng.choice
rnd = rng.uniform
coat = ["Porcelain", "Ivory", "Buttercream", "Ivory"]
ear = ["Biscotti", "Oat", "Honey"]
group = "Ozzie_Coat"


def palette():
    for name, color in zip(
        ["Porcelain", "Ivory", "Buttercream", "Oat", "Honey", "Biscotti", "Undercoat"],
        ["fff9ed", "fff3df", "f8e5c9", "f2d9b7", "e5bb90", "f9dfbe", "e9c9a5"],
    ):
        paint(name, color, 0.91)
    paint("Espresso", "251513", 0.19)
    paint("Chestnut", "603623", 0.32)
    paint("Liner", "46241c", 0.58)
    paint("Glint", "ffffff", 0.14)
    paint("Rosewood", "a86458", 0.39)
    paint("Blush", "ea9b84", 0.47)
    paint("Tongue", "f07b7c", 0.46)
    paint("Smile", "461e20", 0.63)


def puff(bone, mat, c, r, n=12, m=8, **kw):
    oval(group, mat, c, r, n, m, bone=bone, **kw)


def lock(bone, mat, start, direction, out, width, hook=0.18):
    # Four rounded cross sections taper off along a bent parting.
    p, d, normal = V(start), V(direction), V(out).normalized()
    axis = normal.cross(d).normalized()
    path = [
        p + d * t + normal * h * width + axis * hook * width * k
        for t, h, k in ((0, -0.4, 0), (0.28, 0.28, 0), (0.66, 0.57, 0.33), (1, 0.73, 1))
    ]
    tube(group, mat, path, [width * x for x in (0.62, 1, 0.83, 0.08)], 6, axis, bone, flat=0.74)


def fleece(bone, c, r, count, size, colors=coat, skip=lambda p: False):
    for i in range(count):
        z = 2 * (i + 0.5) / count - 1
        a = i * 2.39996 + rnd(-0.085, 0.085)
        u = V((sqrt(1 - z * z) * cos(a), sqrt(1 - z * z) * sin(a), z))
        if skip(u):
            continue
        p = V(c) + V([u[j] * r[j] for j in range(3)])
        out = V([u[j] / r[j] for j in range(3)]).normalized()
        fall = V((rnd(-0.5, 0.5), rnd(-1.05, -0.1), -1))
        fall = (fall - out * fall.dot(out)).normalized()
        w = size * rnd(1.08, 1.42)
        d = w * (fall * rnd(2.35, 3.06) + out * 0.24)
        lock(bone, pick(colors), p - 0.48 * d - 0.22 * w * out, d, out, w, rnd(-1.04, 1.04))


def face():
    b = "Head"
    c, r = (0, 0.212, 0.422), (0.141, 0.133, 0.132)
    puff(b, "Buttercream", c, r, 20, 14)
    fleece(b, c, r, 95, 0.025, skip=lambda p: p.y > 0.44 and p.z < 0.61)
    puff(b, "Oat", (0, 0.284, 0.365), (0.113, 0.082, 0.084), 16, 10)
    # A curved lower jaw and a little panting tongue under the moustache.
    puff("Jaw", "Ivory", (0, 0.329, 0.314), (0.075, 0.059, 0.031))
    puff("Jaw", "Smile", (0, 0.355, 0.331), (0.058, 0.037, 0.032), 16, 10)
    puff("Jaw", "Tongue", (0, 0.383, 0.312), (0.034, 0.026, 0.017), 14, 8, rot=(-0.28, 0, 0))
    puff("Jaw", "Tongue", (0, 0.395, 0.307), (0.029, 0.016, 0.015))
    for side, sign in [("L", 1), ("R", -1)]:
        x = sign
        e = "Ear_" + side
        center = (0.141 * x, 0.190, 0.423)
        puff(e, "Honey", center, (0.046, 0.075, 0.102), 14, 10, rot=(0.13, -x * 0.18, 0))
        fleece(e, center, (0.044, 0.071, 0.092), 29, 0.017, ear, lambda p: p.x * x < -0.2)
        for j in range(6):
            lock(
                e,
                pick(ear),
                (0.131 * x, 0.146 + j * 0.019, 0.498 - 0.001 * (j - 2) ** 2),
                (0.052 * x, 0.015, -0.132 + rnd(-0.015, 0.01)),
                (x * 0.8, 0.3, 0.42),
                0.022,
                0.39 * x,
            )
        # Warm eye socket and inset lacquer iris, two glints per eye.
        for mat, y, z, rx, ry, rz in [
            ("Undercoat", 0.313, 0.427, 0.044, 0.022, 0.045),
            ("Liner", 0.326, 0.428, 0.032, 0.017, 0.034),
            ("Chestnut", 0.332, 0.427, 0.029, 0.018, 0.031),
            ("Espresso", 0.339, 0.430, 0.025, 0.016, 0.027),
        ]:
            puff(b, mat, (x * 0.062, y, z), (rx, ry, rz), 16, 10, rot=(0, 0, -x * 0.21))
        for dx, z, s in [(-0.007, 0.443, 0.007), (0.011, 0.421, 0.003)]:
            puff(b, "Glint", (x * 0.062 + dx, 0.353, z), (s, 0.004, s), 8, 6)
        puff(b, "Ivory", (x * 0.043, 0.344, 0.369), (0.062, 0.056, 0.043), 16, 10)
        # Outward sweeping bridge, moustache, cheek fringe, and brows.
        for j in range(6):
            lock(
                b,
                pick(coat),
                (0.014 * x, 0.4 - j * 0.003, 0.394 + j * 0.001),
                ((0.026 + 0.012 * j) * x, 0.001 - j * 0.003, -0.054 + 0.001 * j),
                (0.18 * x, 1, 0.25),
                0.016,
                0.52 * x,
            )
        for j in range(6):
            lock(
                b,
                pick(coat),
                (0.082 * x, 0.314 - j * 0.010, 0.429 - j * 0.009),
                (0.036 * x, 0.013, -0.072),
                (0.66 * x, 0.76, 0),
                0.021,
                -x * 0.54,
            )
        for j in range(5):
            lock(
                b,
                pick(coat),
                (0.009 * x, 0.317 - 0.005 * j, 0.499 + 0.004 * j),
                ((0.03 + 0.015 * j) * x, 0.023 - 0.003 * j, -0.045 + 0.005 * j),
                (0.15 * x, 0.91, 0.6),
                0.017,
                x * 0.35,
            )
        for j in range(4):
            lock(
                b,
                pick(coat),
                (0.017 * x * j, 0.281, 0.534),
                (0.027 * x, 0.042, -0.048 + 0.005 * j),
                (0, 0.6, 0.8),
                0.018,
                x * 0.51,
            )
    puff(b, "Porcelain", (0, 0.338, 0.403), (0.032, 0.037, 0.036))
    puff(
        b,
        "Rosewood",
        (0, 0.4, 0.375),
        (0.038, 0.027, 0.026),
        20,
        12,
        power=0.81,
        warp=lambda x, y, z: (x * (1 + z * 11), y, z),
    )
    for s in (-1, 1):
        puff(
            b,
            "Liner",
            (0.017 * s, 0.423, 0.372),
            (0.007, 0.003, 0.005),
            10,
            6,
            rot=(0, -0.36 * s, -s * 0.38),
        )
    puff(b, "Blush", (-0.006, 0.421, 0.39), (0.013, 0.002, 0.003), 10, 6)


def plume():
    b = "Tail"
    path = [
        (0, -0.25, 0.309),
        (0, -0.323, 0.34),
        (0, -0.375, 0.408),
        (0, -0.378, 0.475),
        (0, -0.34, 0.518),
        (0, -0.287, 0.533),
        (0, -0.225, 0.52),
        (0, -0.185, 0.474),
        (0, -0.18, 0.434),
    ]
    for k in (0, 1):
        seg = slice(0, 5) if k == 0 else slice(4, 9)
        tube(
            group,
            "Oat",
            path[seg],
            [0.033, 0.039, 0.034, 0.038, 0.042, 0.043, 0.038, 0.027, 0.006][seg],
            10,
            bone=b if not k else "Plume",
        )
    for i in range(10):
        angle = tau * i / 10
        seq = []
        for j, pt in enumerate(path):
            t = (V(path[min(j + 1, 8)]) - V(path[max(j - 1, 0)])).normalized()
            normal = V((cos(angle), -t.z * sin(angle), t.y * sin(angle)))
            seq.append(
                V(pt) + normal * (0.024 + 0.017 * sin(j * pi / 8)) + V((0, 0, rnd(-0.006, 0.006)))
            )
        for k in range(2):
            part = seq[:6] if k == 0 else seq[3:]
            part = [
                p.lerp((part[j - 1] + part[j + 1]) * 0.5, 0.32) if 0 < j < 5 else p
                for j, p in enumerate(part)
            ]
            part[-1] += V((0.008 * cos(angle), 0.015 * sin(angle), 0.025 * cos(angle * 3)))
            # Round the outer arc with extra sections only where the silhouette turns.
            radii = (
                [0.012, 0.021, 0.023, 0.018, 0.017, 0.003]
                if not k
                else [0.012, 0.026, 0.025, 0.025, 0.016, 0.002]
            )
            for j in (3, 2, 1):
                part.insert(
                    j + 1, (part[j] + part[j + 1]) * 0.5625 - (part[j - 1] + part[j + 2]) * 0.0625
                )
                radii.insert(j + 1, (radii[j] + radii[j + 1]) * 0.5)
            tube(group, pick(coat), part, radii, 7, bone=b if not k else "Plume")
    for i in range(12):
        s = pick([-1, 1])
        lock(
            b,
            pick(coat),
            (0.019 * s, -0.319, 0.348 + i * 0.007),
            (0.022 * s, -0.069, 0.069),
            (0.5 * s, -1, 0),
            0.022,
        )


def dog():
    palette()
    c, r = (0, -0.036, 0.274), (0.136, 0.299, 0.137)
    puff("Spine", "Buttercream", c, r, 24, 14, power=0.84)
    fleece("Spine", c, r, 165, 0.027, skip=lambda p: p.y > 0.62 and p.z > 0.28)
    puff("Spine", "Oat", (0, 0.154, 0.309), (0.138, 0.125, 0.142), 14, 12)
    fleece(
        "Spine",
        (0, 0.162, 0.298),
        (0.137, 0.125, 0.134),
        55,
        0.024,
        skip=lambda p: p.y < -0.1 or p.z > 0.4,
    )
    for limb, y in [("Fore", 0.155), ("Hind", -0.222)]:
        for side, s in [("L", 1), ("R", -1)]:
            b = limb + "_" + side
            x = s * 0.087
            hind = limb == "Hind"
            c = (x, y, 0.165)
            r = (0.062 if hind else 0.055, 0.076 if hind else 0.055, 0.132)
            puff(b, "Oat", c, r, 12, 10, power=0.8)
            fleece(b, c, r, 28, 0.018, skip=lambda p: p.x * s < -0.6 or p.z > 0.6)
            f = "Paw_" + b
            puff(f, "Ivory", (x, y + 0.019, 0.049), (0.057, 0.072, 0.049), 12, 8, power=0.86)
            for i in range(-1, 2):
                puff(
                    f,
                    "Buttercream",
                    (x + 0.028 * i, y + 0.062 - 0.01 * abs(i), 0.027),
                    (0.023, 0.035, 0.027),
                    8,
                    6,
                )
            for i in range(5):
                lock(
                    f,
                    pick(coat),
                    (x + 0.016 * (i - 2), y + 0.015, 0.087),
                    (0.003, 0.048, -0.031),
                    (0, 1, 0.8),
                    0.014,
                )
    face()
    plume()
    obj = mesh(group)
    # Fit after sculpting, including the very tips of the curls.
    coords = [v.co for v in obj.data.vertices]
    lo, hi = [V([fn(p[i] for p in coords) for i in range(3)]) for fn in (min, max)]
    scale = V([dim / (hi[i] - lo[i]) for i, dim in enumerate((0.4, 0.86, 0.58))])

    def fit(p):
        return V([(p[i] - lo[i]) * scale[i] for i in range(3)]) - V((0.2, 0.43, 0))

    for v in obj.data.vertices:
        v.co = fit(v.co)
    return obj, fit


CLIPS = dict(
    idle_pant=60, run=12, scamper_low=10, air=18, jump=6, land=7, skid=10, pounce=6, belly_flop=45
)


def rig_dog(obj, fit):
    data = bpy.data.armatures.new("Ozzie")
    rig = bpy.data.objects.new("OzzieRig", data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, center, parent="Root"):
        b = data.edit_bones.new(name)
        b.head = fit(center) if parent else (0, 0, 0)
        b.tail = b.head + V((0, 0.035, 0))
        if parent:
            b.parent = data.edit_bones[parent]

    bone("Root", (0, 0, 0), None)
    bone("Spine", (0, -0.036, 0.274))
    bone("Head", (0, 0.212, 0.422))
    bone("Jaw", (0, 0.29, 0.343), "Head")
    bone("NoseMarker", (0, 0.427, 0.375), "Head")
    bone("Tail", (0, -0.25, 0.309))
    bone("Plume", (0, -0.34, 0.518), "Tail")
    for side, s in [("L", 1), ("R", -1)]:
        bone("Ear_" + side, (s * 0.113, 0.181, 0.488), "Head")
        for limb, y in [("Fore", 0.155), ("Hind", -0.222)]:
            b = limb + "_" + side
            bone(b, (s * 0.087, y, 0.265))
            bone("Paw_" + b, (s * 0.087, y, 0.05))
            bone("Marker_" + b, (s * 0.087, y + 0.036, 0), "Paw_" + b)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.parent = rig
    obj.modifiers.new("Skin", "ARMATURE").object = rig
    # Blend adjacent plume locks through the curl instead of hinging at a hard seam.
    tail, tip = (obj.vertex_groups[n] for n in ("Tail", "Plume"))
    for v in obj.data.vertices:
        if v.groups[0].group in (tail.index, tip.index):
            w = max(0, min(1, (v.co.z + 0.53 * v.co.y - 0.245) / 0.18))
            tail.add([v.index], 1 - w, "REPLACE")
            tip.add([v.index], w, "REPLACE")
    rig.animation_data_create()
    bones = rig.pose.bones

    def key(name, rot=(0, 0, 0), delta=(0, 0, 0), scale=(1, 1, 1)):
        b = bones[name]
        b.rotation_quaternion = Euler(rot).to_quaternion()
        b.location = delta
        b.scale = scale
        for path in ("location", "rotation_quaternion", "scale"):
            b.keyframe_insert(data_path=path, frame=frame, group=name)

    for clip, frames in CLIPS.items():
        action = bpy.data.actions.new(clip)
        action.use_fake_user = True
        rig.animation_data.action = action
        for frame in range(frames + 1):
            t = frame / frames
            phase = tau * t
            run = clip == "run"
            low = clip == "scamper_low"
            rest = clip == "belly_flop"
            skid = clip == "skid"
            impulse = sin(t * pi)
            fold = (
                1
                if low
                else 0.66 * impulse
                if skid
                else 0.4 * impulse
                if clip == "land"
                else 0.35 * t
                if clip == "pounce"
                else min(1, t * 4)
                if rest
                else 0
            )
            leap = (
                1
                if clip == "air"
                else (0.5 - 0.5 * cos(pi * t))
                if clip == "jump"
                else 1 - t
                if clip == "land"
                else impulse
                if clip == "pounce"
                else 0
            )
            bob = (
                0.026 * (1 - cos(phase * 2)) * 0.5
                if run
                else 0.004 * sin(phase * 2)
                if low
                else 0.004 * sin(phase)
                if clip == "idle_pant"
                else 0.012 * leap
            )
            # Body settling, independent of the world-space jump trajectory.
            dz = bob - 0.117 * fold
            yaw = 0.25 * impulse if skid else 0
            key(
                "Spine",
                (0.035 * sin(phase * 2) * run + 0.09 * leap, 0, yaw),
                (0, 0, dz),
                (1, 1, 0.99 - 0.27 * fold),
            )
            key(
                "Head",
                (
                    0.065 * leap + 0.026 * sin(phase * 2) * run,
                    0.056 * sin(phase) * (clip == "idle_pant"),
                    yaw * 0.6,
                ),
                (0, 0.053 * fold + 0.029 * leap, bob - 0.235 * fold + 0.012 * leap),
                (1 - 0.011 * fold, 1, 1 - 0.202 * fold),
            )
            key(
                "Jaw",
                (-0.046 - 0.079 * sin(phase * (5 if clip == "idle_pant" else 4 if rest else 1)), 0, 0),
            )
            wag = sin(phase * (4 if clip == "idle_pant" else 5 if rest else 1))
            key(
                "Tail",
                (0.08 * wag + 0.12 * leap, 0.35 * wag, yaw),
                (0, 0, dz - 0.022 * fold),
                (1, 1, 1 - 0.59 * fold),
            )
            key("Plume", (0.08 * cos(phase), 0.18 * cos(phase), 0.12 * wag))
            for side, s in [("L", 1), ("R", -1)]:
                key(
                    "Ear_" + side,
                    (
                        -0.72 * leap - 0.19 * run * (1 + sin(phase)) - 0.27 * fold,
                        -s * (0.18 * leap + 0.025 * wag),
                        0,
                    ),
                )
                for limb, sign in [("Fore", 1), ("Hind", -1)]:
                    b = limb + "_" + side
                    wave = phase + (pi if s * sign < 0 else 0)
                    stride = 0.135 if run else 0.078 if low else 0
                    reach = stride * cos(wave) + sign * (0.19 * leap + 0.077 * fold)
                    lift = stride * 0.61 * max(0, sin(wave)) + 0.058 * leap
                    if skid:
                        reach += 0.067 * impulse
                    start = data.bones[b].head_local
                    end = data.bones["Paw_" + b].head_local
                    shift = V((0, reach, lift))
                    vec = end + shift - (start + V((0, 0, dz)))
                    pitch = atan2(vec.y, -vec.z)
                    key(
                        b,
                        (pitch, 0, 0),
                        (0, 0, dz),
                        (1, 1 - 0.26 * fold, 0.978 * vec.length / (start - end).length),
                    )
                    key("Paw_" + b, (0.34 * leap * sign - 0.35 * lift, 0, yaw), shift)
    rig.animation_data.action = None
    return rig


if __name__ == "__main__":
    reset()
    export("ozzie", rig_dog(*dog()))
