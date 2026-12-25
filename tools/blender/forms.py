"""Small mesh construction toolkit. Coordinates are X across, +Y forward, Z up."""

import bpy
import bmesh
import json
import struct
from math import pi, sin, cos, tau, sqrt, copysign
from mathutils import Vector as V, Euler, Matrix
from pathlib import Path
from collections import defaultdict

OUT = Path(__file__).resolve().parents[2] / "assets/models"
OUT.mkdir(exist_ok=True, parents=True)
scene = bpy.context.scene
scene.render.fps = 30


def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.data.orphans_purge(do_recursive=True)
    materials.clear()
    pieces.clear()


materials = {}
pieces = defaultdict(list)


def linear(hexcode):
    return [
        ((c / 255 + 0.055) / 1.055) ** 2.4 if c > 10 else c / 3294.6 for c in bytes.fromhex(hexcode)
    ] + [1.0]


def paint(name, color, rough=0.78, metal=0, image=None):
    mat = bpy.data.materials.new(name)
    materials[name] = mat
    mat.use_nodes = True
    mat.use_backface_culling = True
    node = mat.node_tree.nodes.get("Principled BSDF")
    node.inputs["Base Color"].default_value = mat.diffuse_color = linear(color)
    node.inputs["Roughness"].default_value = rough
    node.inputs["Metallic"].default_value = metal
    if image:
        tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        mat.node_tree.links.new(tex.outputs[0], node.inputs["Base Color"])
    return mat


def add(group, mat, verts, faces, smooth=True, bone=None):
    pieces[group].append((mat, verts, faces, smooth, bone))


def mesh(group):
    parts = pieces.pop(group)
    verts, faces, bones, info, slots = [], [], defaultdict(list), [], []
    for mat, points, polys, smooth, bone in parts:
        n = len(verts)
        if bone:
            bones[bone].extend(range(n, n + len(points)))
        if mat not in slots:
            slots.append(mat)
        verts.extend(points)
        faces.extend([i + n for i in face] for face in polys)
        info.extend([(slots.index(mat), smooth)] * len(polys))
    data = bpy.data.meshes.new(group)
    data.from_pydata(verts, [], faces)
    for name in slots:
        data.materials.append(materials[name])
    for poly, (index, smooth) in zip(data.polygons, info):
        poly.material_index, poly.use_smooth = index, smooth
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new(group, data)
    bpy.context.collection.objects.link(obj)
    for bone, ids in bones.items():
        obj.vertex_groups.new(name=bone).add(ids, 1, "REPLACE")
    return obj


def signed(v, p):
    return copysign(abs(v) ** p, v)


def connect(count, rows, closed=False):
    faces = []
    for r in range(rows if closed else rows - 1):
        a, b = r * count, ((r + 1) % rows) * count
        for i in range(count):
            j = (i + 1) % count
            faces.append((a + i, a + j, b + j, b + i))
    return faces


def loft(group, mat, rows, smooth=True, bone=None, loop=False):
    n = len(rows[0])
    faces = connect(n, len(rows), loop)
    if not loop:
        faces += [tuple(reversed(range(n))), tuple(range(n * (len(rows) - 1), n * len(rows)))]
    add(group, mat, [v for ring in rows for v in ring], faces, smooth, bone)


def oval(group, mat, center, radii, n=12, m=8, power=1, rot=(0, 0, 0), bone=None, warp=None):
    trans = Euler(rot).to_matrix()

    def pt(u, v, w):
        p = V((u * radii[0], v * radii[1], w * radii[2]))
        if warp:
            p = V(warp(*p))
        return V(center) + trans @ p

    points = []
    for j in range(1, m):
        b = pi * (j / m - 0.5)
        r = signed(cos(b), power)
        for i in range(n):
            a = tau * i / n
            points.append(
                pt(r * signed(cos(a), power), r * signed(sin(a), power), signed(sin(b), power))
            )
    faces = connect(n, m - 1)
    end = len(points)
    points.extend((pt(0, 0, -1), pt(0, 0, 1)))
    for i in range(n):
        j = (i + 1) % n
        faces.extend([(j, i, end), (end - n + i, end - n + j, end + 1)])
    add(group, mat, points, faces, True, bone)


def tube(group, mat, path, radii, n=8, axis=(1, 0, 0), bone=None, loop=False, flat=1):
    rows = []
    guide = V(axis)
    pts = list(map(V, path))
    for i, p in enumerate(pts):
        d = (
            pts[(i + 1) % len(pts) if loop else min(i + 1, len(pts) - 1)]
            - pts[i - 1 if loop else max(0, i - 1)]
        ).normalized()
        v = d.cross(guide).normalized()
        guide = v.cross(d).normalized()
        r = radii[i] if isinstance(radii, (tuple, list)) else radii
        rows.append([p + r * (cos(tau * j / n) * guide + sin(tau * j / n) * flat * v) for j in range(n)])
    loft(group, mat, rows, bone=bone, loop=loop)


def export(name, rig=None):
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    for obj in list(scene.objects):
        if obj != root and obj.parent is None:
            obj.parent = root
    dest = OUT / (name + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=str(dest),
        export_format="GLB",
        export_yup=True,
        export_apply=not rig,
        export_animations=bool(rig),
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        export_frame_range=False,
        export_anim_single_armature=True,
    )
    blob = dest.read_bytes()
    doc = json.loads(blob[20 : 20 + struct.unpack_from("<I", blob, 12)[0]])
    tris = sum(
        doc["accessors"][p["indices"]]["count"] // 3 for m in doc["meshes"] for p in m["primitives"]
    )
    print("BUILT", name, tris, [a["name"] for a in doc.get("animations", [])], flush=True)
