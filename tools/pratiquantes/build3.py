import sys, math, json
sys.path.insert(0, ".")
import bpy
from mathutils import Vector
from common import boot, mod
boot()
HS = mod("mpfb.services.humanservice", "HumanService")
HOP = mod("mpfb.entities.objectproperties", "HumanObjectProperties")
TS = mod("mpfb.services.targetservice", "TargetService")

def age_value(years):
    # Échelle MakeHuman : 1 an → 0, 11 → 0.1875, 25 → 0.5, 90 → 1
    if years <= 25:
        return 0.1875 + (years - 11) / (25 - 11) * (0.5 - 0.1875)
    return 0.5 + (years - 25) / (90 - 25) * 0.5

CHARS = json.load(open(sys.argv[1]))
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
out = {}
for i, c in enumerate(CHARS):
    h = HS.create_human()
    h.name = c["id"]
    vals = dict(c["macro"]); vals["age"] = age_value(c["age"])
    for k, v in vals.items():
        HOP.set_value(k, v, entity_reference=h)
    TS.reapply_macro_details(h)
    if c.get("skin"):
        D = "/root/.config/blender/5.3/extensions/.user/user_default/mpfb/data"
        HS.set_character_skin(f"{D}/skins/{c['skin']}/{c['skin']}.mhmat", h, skin_type="GAMEENGINE")
        eyes = HS.add_mhclo_asset(f"{D}/eyes/high-poly/high-poly.mhclo", h, asset_type="Eyes", subdiv_levels=0, material_type="PROCEDURAL_EYES")
        IRIS = {"brown": (0.12, 0.06, 0.02), "bluegreen": (0.12, 0.3, 0.3), "brownlight": (0.25, 0.14, 0.05)}[c["eyes"]]
        for slot in eyes.material_slots:
            for n in slot.material.node_tree.nodes:
                if n.type == "GROUP":
                    for k in ("IrisMinorColor", "IrisMajorColor"):
                        if k in n.inputs:
                            f = 1.0 if k == "IrisMajorColor" else 0.6
                            n.inputs[k].default_value = (IRIS[0] * f, IRIS[1] * f, IRIS[2] * f, 1)
        for kind, path in [("Eyebrows", f"{D}/eyebrows/{c['eyebrows']}/{c['eyebrows']}.mhclo"),
                           ("Eyelashes", f"{D}/eyelashes/eyelashes02/eyelashes02.mhclo"),
                           ("Hair", f"{D}/hair/{c['hair']}")]:
            o = HS.add_mhclo_asset(path, h, asset_type=kind, subdiv_levels=0, material_type="MAKESKIN")
            if kind == "Hair":
                o.name = c["id"] + "_cheveux"
                for slot in o.material_slots:
                    nt = slot.material.node_tree
                    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
                    link = next((l for l in nt.links if bsdf and l.to_node == bsdf and l.to_socket.name == "Base Color"), None)
                    if link:
                        hsv = nt.nodes.new("ShaderNodeHueSaturation")
                        hsv.inputs["Value"].default_value = c.get("hair_value", 1.0)
                        hsv.inputs["Saturation"].default_value = c.get("hair_sat", 1.0)
                        nt.links.new(link.from_socket, hsv.inputs["Color"]); nt.links.new(hsv.outputs["Color"], bsdf.inputs["Base Color"])
            else:
                o.name = c["id"] + "_" + kind.lower()
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    ev = h.evaluated_get(dg)
    zs = [(h.matrix_world @ v.co).z for v in ev.data.vertices]
    out[c["id"]] = round(max(zs) - min(zs), 3)
    h.location.x = (i - (len(CHARS) - 1) / 2) * 1.15
print("HAUTEURS", out)
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2])
