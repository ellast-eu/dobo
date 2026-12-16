"""Rendu de contrôle : glb exporté, posé via le squelette (bras levés, garde)."""
import sys, math, bpy
from mathutils import Vector, Quaternion, Euler
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
out = sys.argv[2]
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
for pb in arm.pose.bones:
    pb.rotation_mode = "XYZ"
pose = {"upper_arm_R": (-70, 0, 20), "forearm_R": (-30, 0, 0), "upper_arm_L": (-60, 0, -20), "forearm_L": (-40, 0, 0),
        "thigh_L": (-35, 0, 0), "shin_L": (40, 0, 0), "chest": (0, 15, 0)}
if "--repos" not in sys.argv:
    for n, e in pose.items():
        arm.pose.bones[n].rotation_euler = [math.radians(a) for a in e]
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 24
sc.render.resolution_x, sc.render.resolution_y = 900, 1000
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.48, 0.45, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 1.2
L = bpy.data.lights.new("k", "SUN"); L.energy = 3; lo = bpy.data.objects.new("k", L); sc.collection.objects.link(lo)
lo.rotation_euler = (0.8, 0.3, 2.6)
cam = bpy.data.cameras.new("c"); cam.lens = 50; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co)
sc.camera = co
co.location = Vector((1.6, 3.4, 1.1)); target = Vector((0, 0, 0.9))
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
