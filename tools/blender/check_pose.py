"""Measure the skinned silhouette after glTF round-trip, including all moving locks."""

import sys, os

sys.path.insert(0, os.path.dirname(__file__))
from forms import *
from ozzie import CLIPS
import re

manifest = (OUT.parents[1] / "docs/design/GDD_3D.md").read_text()
rows = re.findall(r"\| `(\w+).glb` \| ([0-9. ×]+) \| ([0-9,]+) \|", manifest)
assert len(rows) == 17
for name, dimensions, limit in rows:
    raw = (OUT / (name + ".glb")).read_bytes()
    assert raw[:4] == b"glTF"
    doc = json.loads(raw[20 : 20 + struct.unpack_from("<I", raw, 12)[0]])
    assert all("bufferView" in image for image in doc.get("images", []))
    root = doc["nodes"][doc["scenes"][0]["nodes"][0]]
    assert root["name"] == name
    parts = [p for m in doc["meshes"] for p in m["primitives"]]
    triangles = sum(doc["accessors"][p["indices"]]["count"] // 3 for p in parts)
    assert triangles <= int(limit.replace(",", "")), name
    assert all("material" in p and "NORMAL" in p["attributes"] for p in parts), name
    attrs = [doc["accessors"][p["attributes"]["POSITION"]] for p in parts]
    lo = [min(a["min"][i] for a in attrs) for i in (0, 2, 1)]
    hi = [max(a["max"][i] for a in attrs) for i in (0, 2, 1)]
    expected = list(map(float, dimensions.split(" × ")))
    assert all(abs(hi[i] - lo[i] - expected[i]) < 1e-5 for i in range(3)), name
    assert abs(lo[0] + hi[0]) + abs(lo[1] + hi[1]) < 1e-5, name
    base = (
        -1
        if name in ("rug", "floor_tile")
        else -0.5
        if name in ("throw_pillow", "croc_white", "bone_toy", "biscuit")
        else 0
    )
    assert abs(lo[2] - base * expected[2]) < 1e-5, name
    print(name, dimensions, triangles)

reset()
bpy.ops.import_scene.gltf(filepath=str(OUT / "ozzie.glb"))
rig = next(o for o in scene.objects if o.type == "ARMATURE")
dog = next(o for o in scene.objects if o.type == "MESH")
deps = bpy.context.evaluated_depsgraph_get()
assert {a.name for a in bpy.data.actions} == set(CLIPS)
for a in bpy.data.actions:
    rig.animation_data.action = a
    bounds = []
    for f in range(int(a.frame_range[1]) + 1):
        scene.frame_set(f)
        box = dog.evaluated_get(deps).bound_box
        bounds.append([*box[0], *box[6]])
    extremes = [round((min if i < 3 else max)(r[i] for r in bounds), 4) for i in range(6)]
    print(a.name, extremes)

    if a.name == "scamper_low":
        assert extremes[5] <= 0.30 and extremes[3] - extremes[0] <= 0.40
    assert extremes[2] >= -0.002, a.name
