import sys, math
import bpy
from mathutils import Vector, Euler
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
out = sys.argv[2]; yaw = float(sys.argv[3]) if len(sys.argv) > 3 else 0.0
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 40
try: sc.cycles.use_denoising = True
except Exception: pass
sc.render.resolution_x, sc.render.resolution_y = 2200, 1100
sc.render.film_transparent = False
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.05, 0.045, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
clay = bpy.data.materials.new("argile"); clay.use_nodes = True
b = clay.node_tree.nodes["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.5, 0.42, 0.36, 1); b.inputs["Roughness"].default_value = 0.55
for o in bpy.data.objects:
    if o.type == "MESH" and o.name in ("confirmee", "eleve", "maitresse", "combattante"):
        for p in o.data.polygons: p.use_smooth = True
        sub = o.modifiers.new("sub", "SUBSURF"); sub.levels = 1; sub.render_levels = 1
# Chaque personnage pivote autour de son propre axe.
for base in ("confirmee", "eleve", "maitresse", "combattante"):
    b = bpy.data.objects.get(base)
    if not b: continue
    piv = bpy.data.objects.new(base + "_pivot", None); sc.collection.objects.link(piv)
    piv.location = (b.location.x, 0, 0)
    bpy.context.view_layer.update()
    for o in bpy.data.objects:
        if o.name == base or o.name.startswith(base + "_") and o != piv:
            mw = o.matrix_world.copy(); o.parent = piv; o.matrix_parent_inverse = piv.matrix_world.inverted(); o.matrix_world = mw
    piv.rotation_euler = Euler((0, 0, math.radians(yaw)))
cam = bpy.data.cameras.new("cam"); cam.type = "ORTHO"; cam.ortho_scale = 4.7
co = bpy.data.objects.new("cam", cam); sc.collection.objects.link(co); sc.camera = co
co.location = (0, -8, 0.85); co.rotation_euler = Euler((math.radians(90), 0, 0))
for name, loc, energy, size in [("key", (-3, -4, 4), 700, 3), ("fill", (4, -3, 2), 220, 4), ("rim", (0, 4, 3), 700, 3)]:
    L = bpy.data.lights.new(name, "AREA"); L.energy = energy; L.size = size
    lo = bpy.data.objects.new(name, L); sc.collection.objects.link(lo); lo.location = loc
    d = Vector((0, 0, 1)) - Vector(loc); lo.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
plane = bpy.data.meshes.new("sol"); 
import bmesh; bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=10); bm.to_mesh(plane)
po = bpy.data.objects.new("sol", plane); sc.collection.objects.link(po)
m = bpy.data.materials.new("sol"); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.09, 0.075, 0.06, 1)
plane.materials.append(m)
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("rendu", out)
