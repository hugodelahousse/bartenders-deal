"""Turntable check of exported USDZ files under neutral, RealityKit-like lighting.
Usage: blender -b --factory-startup --python preview.py -- [ids...]  -> artifacts/catalog-3d/usdz-preview/<id>.png"""
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "artifacts/catalog-3d/usdz-preview")


def shot(iid, angle):
    scene = bpy.context.scene
    objs = [o for o in scene.objects if o.type == "MESH"]
    zmax = max((o.matrix_world @ Vector(c)).z for o in objs for c in o.bound_box)
    zmin = min((o.matrix_world @ Vector(c)).z for o in objs for c in o.bound_box)
    h = zmax - zmin
    d = h * 2.6
    cam = scene.camera
    a = math.radians(angle)
    cam.location = (d * math.sin(a), -d * math.cos(a), zmin + h * 0.55)
    cam.rotation_euler = (Vector((0, 0, zmin + h * 0.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    path = os.path.join(OUT, f"{iid}.{angle}.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def main():
    ids = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    os.makedirs(OUT, exist_ok=True)
    for iid in ids:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.wm.usd_import(filepath=os.path.join(ROOT, "Assets/catalog-3d", f"{iid}.usdz"))
        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        scene.cycles.samples = 32
        scene.cycles.use_denoising = True
        scene.render.resolution_x, scene.render.resolution_y = 512, 768
        scene.view_settings.view_transform = "Standard"
        scene.world = bpy.data.worlds.new("env")
        scene.world.use_nodes = True
        wn = scene.world.node_tree
        wn.nodes["Background"].inputs["Color"].default_value = (0.35, 0.35, 0.35, 1)
        black = wn.nodes.new("ShaderNodeBackground")
        black.inputs["Color"].default_value = (0.02, 0.02, 0.02, 1)
        path, mix = wn.nodes.new("ShaderNodeLightPath"), wn.nodes.new("ShaderNodeMixShader")
        wn.links.new(path.outputs["Is Camera Ray"], mix.inputs["Fac"])
        wn.links.new(wn.nodes["Background"].outputs[0], mix.inputs[1])
        wn.links.new(black.outputs[0], mix.inputs[2])
        wn.links.new(mix.outputs[0], wn.nodes["World Output"].inputs["Surface"])
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        cam.data.lens = 50
        scene.collection.objects.link(cam)
        scene.camera = cam
        for angle in (0, 90, 180):
            print("preview", os.path.relpath(shot(iid, angle), ROOT), flush=True)


main()
