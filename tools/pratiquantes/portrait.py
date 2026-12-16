import sys, math
import bpy
from mathutils import Vector, Euler
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
out = sys.argv[2]
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 64
try: sc.cycles.use_denoising = True
except Exception: pass
sc.render.resolution_x, sc.render.resolution_y = 600, 760
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.05, 0.045, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
for name, loc, energy, size in [("key", (-1.2, -1.6, 2.4), 120, 1.2), ("fill", (1.6, -1.2, 1.7), 45, 1.5), ("rim", (0.3, 1.5, 2.2), 90, 1)]:
    L = bpy.data.lights.new(name, "AREA"); L.energy = energy; L.size = size
    lo = bpy.data.objects.new(name, L); sc.collection.objects.link(lo); lo.location = loc
import os
for base in ("confirmee", "eleve", "maitresse", "combattante"):
    b = bpy.data.objects[base]
    dg = bpy.context.evaluated_depsgraph_get()
    zs = [ (b.matrix_world @ v.co).z for v in b.evaluated_get(dg).data.vertices ]
    top = max(zs)
    head = Vector((b.location.x, -0.02, top - 0.19))
    cam = bpy.data.cameras.new("c" + base); cam.lens = 85
    co = bpy.data.objects.new("c" + base, cam); sc.collection.objects.link(co); sc.camera = co
    co.location = head + Vector((-0.5, -1.25, 0.04))
    co.rotation_euler = (head - co.location).to_track_quat("-Z", "Y").to_euler()
    for o in bpy.data.objects:
        if o.type == "LIGHT":
            pass
    for o in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        o.location.x = b.location.x + (o.location.x - (o.get("x0", o.location.x)))
    for o in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        if "x0" not in o: o["x0"] = o.location.x
        o.location.x = o["x0"] + b.location.x
        o.rotation_euler = (head - o.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = f"{out}_{base}.png"
    bpy.ops.render.render(write_still=True)
print("portraits ok")
