"""Read the actual GLBs back into a fresh scene for softbox contact sheets."""

import sys, os

sys.path.insert(0, os.path.dirname(__file__))
from forms import *

out = OUT / "_previews"
out.mkdir(exist_ok=True)
reset()
scene.render.engine = "CYCLES"
scene.cycles.samples = 11
scene.view_settings.exposure = -0.55
scene.cycles.max_bounces = 3
scene.cycles.use_denoising = True
scene.world.use_nodes = True
scene.world.node_tree.nodes.get("Background").inputs[0].default_value = (0.76, 0.83, 1, 1)
scene.world.node_tree.nodes.get("Background").inputs[1].default_value = 0.55
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"


def model(name, loc=(0, 0, 0), yaw=0, scale=1, clip=None, frame=0):
    actions = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=str(OUT / (name + ".glb")))
    objs = list(bpy.context.selected_objects)
    root = next(o for o in objs if not o.parent)
    if clip:
        arm = next(o for o in objs if o.type == "ARMATURE")
        action = next(a for a in set(bpy.data.actions) - actions if a.name.startswith(clip))
        arm.animation_data.action = action
        scene.frame_set(frame)
        deps = bpy.context.evaluated_depsgraph_get()
        skin = next(o for o in objs if o.type == "MESH")
        evaluated = skin.evaluated_get(deps)
        data = bpy.data.meshes.new_from_object(evaluated)
        static = bpy.data.objects.new(clip, data)
        bpy.context.collection.objects.link(static)
        for o in objs:
            bpy.data.objects.remove(o, do_unlink=True)
        root = static
    root.location = loc
    root.rotation_mode = "XYZ"
    root.rotation_euler.z = yaw
    root.scale = (scale,) * 3
    return root


def studio(name, target, view, width, res, back="567f83"):
    bpy.ops.object.camera_add(location=V(target) + V(view).normalized() * width * 2)
    cam = bpy.context.object
    cam.rotation_euler = (-V(view)).to_track_quat("-Z", "Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = width
    scene.camera = cam
    for pos, power, color, size in [
        ((0.52, 0.61, 1.2), 30, (1, 0.83, 0.65), 0.85),
        ((-0.52, -0.32, 0.69), 23, (1, 0.91, 0.74), 0.5),
        ((-0.56, 0.6, 0.6), 8, (0.70, 0.86, 1), 0.7),
    ]:
        bpy.ops.object.light_add(type="AREA", location=V(target) + V(pos) * width)
        lamp = bpy.context.object
        lamp.rotation_euler = (-V(pos)).to_track_quat("-Z", "Y").to_euler()
        lamp.data.energy = power * width**2
        lamp.data.color = color
        lamp.data.shape = "DISK"
        lamp.data.size = size * width
    bpy.ops.mesh.primitive_plane_add(size=width * 20, location=(0, 0, -0.002))
    bpy.context.object.data.materials.append(paint("Sweep", back))
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(out / (name + ".png"))
    bpy.ops.render.render(write_still=True)


def portraits():
    model("ozzie", (0.91, -0.91, 0), -0.47, clip="idle_pant", frame=4)
    model("ozzie", (0, -0.91, 0), 1.5, clip="run", frame=5)
    model("ozzie", (-0.93, -0.91, 0), 2.58, clip="idle_pant", frame=7)
    model("ozzie", (0.72, 0.95, 0.14), -1.08, clip="air", frame=6)
    model("ozzie", (-0.62, 0.95, 0), 0.97, clip="scamper_low", frame=3)
    studio("ozzie", (0, 0, 0.32), (0, 1, 0.51), 2.94, (1750, 1110))


def living():
    tile = model("floor_tile", (-4, -2, 0))
    for i in range(-8, 9):
        for j in range(-4, 9):
            if (i, j) == (-8, -4):
                continue
            for obj in tile.children:
                copy = obj.copy()
                bpy.context.collection.objects.link(copy)
                copy.parent = None
                copy.location = (i * 0.5, j * 0.5, 0)
                copy.rotation_euler.z = ((i * i + 3 * j + 2 * i * j) % 4) * pi / 2
    model("couch_teal", (0.62, -0.54, 0))
    model("side_table", (2.57, -0.58, 0))
    for x, y, angle in [(-0.37, -0.68, 0.23), (0.036, -0.72, pi - 0.19), (1.57, -0.61, pi - 0.29)]:
        model("throw_pillow", (x, y, 0.66), angle)
    model("ozzie", (0.55, 0.54, 0.65), -1.10, 1, "air", 4)
    model("tote_red", (-1.39, -0.46, 0), -0.26)
    for i in range(2):
        model("croc_white", (-1.7 - 0.24 * i, 0.14 + i * 0.076, 0.065), 0.5 - i * 0.45)
    model("rug", (-0.16, 1.93, 0.005))
    model("coffee_table", (-0.6, 2, 0.006))
    model("blanket_pile", (1.59, 1.60, 0.005), -0.33)
    model("bone_toy", (0.62, 1.13, 0.056), 0.46)
    studio("living_room", (0.43, 0.55, 0.51), (1, 2.35, 1.36), 6.04, (1760, 1010), "e8c69d")


def furniture():
    model("window", (0.58, -1.17, 0))
    model("wall", (-1.42, -1.17, 0), 0, 0.606)
    model("dining_table", (-0.39, 0.06, 0))
    model("dining_chair", (-1.94, -0.1, 0), -0.43)
    model("dining_chair", (1.42, -0.05, 0), 0.6)
    model("ottoman", (1.19, 1.12, 0))
    model("blanket_pile", (-0.61, 1.48, 0), -0.25)
    studio("furniture", (0, 0.20, 0.64), (0.44, 2, 1.1), 5.52, (1610, 1070), "d7af8f")


def details():
    model("tote_red", (0.55, -0.45, 0), -0.4)
    model("throw_pillow", (-0.29, -0.4, 0.24), 0.41, 1.2)
    model("throw_pillow", (-0.77, -0.42, 0.24), pi - 0.24, 1.2)
    model("croc_white", (0.82, 0.38, 0.102), -0.72, 1.57)
    model("croc_white", (0.54, 0.44, 0.102), -0.59, 1.57)
    model("bone_toy", (-0.04, 0.45, 0.082), -0.35, 1.6)
    model("biscuit", (-0.68, 0.38, 0.154), 0.29, 2.55)
    studio("details", (0, 0, 0.225), (0, 2, 1.36), 2.44, (1550, 905), "577f85")


def actions():
    poses = [
        ("idle_pant", 8),
        ("run", 2),
        ("scamper_low", 5),
        ("jump", 4),
        ("air", 6),
        ("land", 4),
        ("skid", 6),
        ("pounce", 3),
        ("belly_flop", 38),
    ]
    for i, (clip, frame) in enumerate(poses):
        height = 0.12 if clip == "air" else 0.04 if clip == "jump" else 0
        model("ozzie", ((1 - i % 3) * 1.035, (i // 3 - 1) * 1.54, height), -0.94, 1, clip, frame)
    studio("actions", (0, 0, 0.26), (0, 1, 0.49), 3.18, (1590, 1160))


if __name__ == "__main__":
    for sheet in [portraits, living, furniture, details, actions]:
        reset()
        sheet()
