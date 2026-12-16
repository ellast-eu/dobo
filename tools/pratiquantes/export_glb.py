"""Exporte une pratiquante habillée en .glb temps réel, avec un squelette calqué
sur les pivots du Mannequin de l'application (mêmes noms, même hiérarchie).

Usage : python3 export_glb.py habillees.blend chars.json ID DOSSIER_SORTIE

- squelette « game_engine » de MPFB (poids de MakeHuman), doigts refermés en
  poing pour tenir la poignée, puis groupes de sommets fusionnés vers les
  18 pivots du Mannequin ;
- vêtements, cheveux, yeux : poids transférés depuis le corps ;
- peau cachée sous le dobok supprimée (plus léger, pas de peau qui traverse) ;
- personnage tourné pour regarder vers -Z dans Godot, bassin à l'origine ;
- matériaux simples (Principled + texture réduite) que glTF sait exporter ;
- un .json à côté : longueur du poing, semelle, taille.
"""
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
from common import boot, mod
from PIL import Image, ImageEnhance

SRC, CHARS, CID, OUT = sys.argv[1:5]
os.makedirs(OUT, exist_ok=True)
TEX = 1024
boot()
HumanService = mod("services.humanservice", "HumanService")
bpy.ops.wm.open_mainfile(filepath=SRC)
spec = {c["id"]: c for c in json.load(open(CHARS))}[CID]

# --- 1. Ne garder que ce personnage ------------------------------------------
for o in list(bpy.data.objects):
    if not (o.name == CID or o.name.startswith(CID + "_") or o.name.startswith(CID + ".")):
        bpy.data.objects.remove(o, do_unlink=True)
body = bpy.data.objects[CID]
parts = [o for o in bpy.data.objects if o is not body and o.type == "MESH"]

# --- 2. Squelette MPFB + poing fermé -----------------------------------------
rig = HumanService.add_builtin_rig(body, "game_engine")
bpy.context.view_layer.update()
RW = rig.matrix_world


def head(name):
    return RW @ rig.data.bones[name].head_local


for side in "lr":
    for f in ("index", "middle", "ring", "pinky", "thumb"):
        for k in (1, 2, 3):
            pb = rig.pose.bones[f"{f}_0{k}_{side}"]
            b = pb.bone
            pb.rotation_mode = "QUATERNION"
            # axe de flexion : perpendiculaire au doigt et à la normale de la paume
            palm = (head(f"middle_01_{side}") - head(f"hand_{side}")).normalized()
            across = (head(f"index_01_{side}") - head(f"pinky_01_{side}")).normalized()
            normal = palm.cross(across) if side == "l" else across.cross(palm)
            axis_w = (RW.to_3x3() @ (b.tail_local - b.head_local)).normalized().cross(normal)
            ang = (0.55 if f == "thumb" else 1.25) * (1.0 if k > 1 or f != "thumb" else 0.6)
            axis_l = (b.matrix_local.to_3x3().inverted() @ (RW.to_3x3().inverted() @ axis_w)).normalized()
            pb.rotation_quaternion = Quaternion(axis_l, ang * float(spec.get("poing", 1.0)))
bpy.context.view_layer.update()

# repères du personnage (repère Blender, avant rotation)
J = {
    "hips": head("pelvis"), "spine": head("spine_01"), "chest": head("spine_02"),
    "neck": head("neck_01"), "head": head("head"),
}
for s, S in (("r", "R"), ("l", "L")):
    J[f"upper_arm_{S}"] = head(f"upperarm_{s}")
    J[f"forearm_{S}"] = head(f"lowerarm_{s}")
    J[f"hand_{S}"] = head(f"hand_{s}")
    J[f"thigh_{S}"] = head(f"thigh_{s}")
    J[f"shin_{S}"] = head(f"calf_{s}")
    J[f"foot_{S}"] = head(f"foot_{s}")
    J[f"_fist_{S}"] = head(f"middle_01_{s}").lerp(head(f"hand_{s}"), 0.1)
    J[f"_ball_{S}"] = head(f"ball_{s}")
PARENT = {"hips": None, "spine": "hips", "chest": "spine", "neck": "chest", "head": "neck"}
for S in "RL":
    PARENT.update({f"upper_arm_{S}": "chest", f"forearm_{S}": f"upper_arm_{S}", f"hand_{S}": f"forearm_{S}",
                   f"thigh_{S}": "hips", f"shin_{S}": f"thigh_{S}", f"foot_{S}": f"shin_{S}"})
MERGE = {"Root": "hips", "pelvis": "hips", "spine_01": "spine", "spine_02": "chest", "spine_03": "chest",
         "clavicle_l": "chest", "clavicle_r": "chest", "neck_01": "neck", "head": "head"}
for s, S in (("r", "R"), ("l", "L")):
    MERGE.update({f"upperarm_{s}": f"upper_arm_{S}", f"lowerarm_{s}": f"forearm_{S}", f"hand_{s}": f"hand_{S}",
                  f"thigh_{s}": f"thigh_{S}", f"calf_{s}": f"shin_{S}", f"foot_{s}": f"foot_{S}",
                  f"ball_{s}": f"foot_{S}"})
    for f in ("index", "middle", "ring", "pinky", "thumb"):
        for k in (1, 2, 3):
            MERGE[f"{f}_0{k}_{s}"] = f"hand_{S}"


# --- 3. Maillages figés (formes, masque, épaisseur, poing appliqués) ----------
def freeze(o):
    for m in o.modifiers:
        if m.type == "SUBSURF":
            m.show_viewport = False
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    me.transform(o.matrix_world)
    names = [g.name for g in o.vertex_groups]
    n = bpy.data.objects.new(o.name + "_x", me)
    bpy.context.scene.collection.objects.link(n)
    for g in names:
        n.vertex_groups.new(name=g)
    return n


fb = freeze(body)
# le masque « Hide helpers » est appliqué : on vérifie qu'il ne reste que le corps
fparts = {o.name: freeze(o) for o in parts}

# --- 4. Groupes fusionnés vers les pivots du Mannequin -------------------------
def merge_groups(o):
    me = o.data
    old = {g.index: g.name for g in o.vertex_groups}
    acc = []
    for v in me.vertices:
        w = {}
        for g in v.groups:
            tgt = MERGE.get(old[g.group])
            if tgt and g.weight > 0:
                w[tgt] = w.get(tgt, 0) + g.weight
        acc.append(w)
    o.vertex_groups.clear()
    groups = {n: o.vertex_groups.new(name=n) for n in PARENT}
    for i, w in enumerate(acc):
        tot = sum(w.values())
        if tot <= 0:
            continue
        for n, x in w.items():
            groups[n].add([i], x / tot, "REPLACE")


merge_groups(fb)

# --- 5. Peau cachée sous le dobok ---------------------------------------------
cloth = [o for n, o in fparts.items() if any(k in n for k in ("_veste", "_pantalon", "_col"))]
cv, cf = [], []
for o in cloth:
    base = len(cv)
    cv += [v.co.copy() for v in o.data.vertices]
    cf += [tuple(base + i for i in p.vertices) for p in o.data.polygons]
cbvh = BVHTree.FromPolygons(cv, cf)
bm = bmesh.new(); bm.from_mesh(fb.data); bm.verts.ensure_lookup_table(); bm.normal_update()
covered = set()
for v in bm.verts:
    hit = cbvh.ray_cast(v.co + v.normal * 0.002, v.normal, 0.14)
    if hit[0] is not None:
        hit2 = cbvh.ray_cast(v.co + v.normal * 0.002, (v.normal + Vector((0, 0, 0.6))).normalized(), 0.2)
        hit3 = cbvh.ray_cast(v.co + v.normal * 0.002, (v.normal - Vector((0, 0, 0.6))).normalized(), 0.2)
        if hit2[0] is not None and hit3[0] is not None:
            covered.add(v.index)
dead = [f for f in bm.faces if all(v.index in covered for v in f.verts)]
# on garde une marge : seules les faces dont les voisines sont aussi couvertes partent
bmesh.ops.delete(bm, geom=dead, context="FACES_ONLY")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(fb.data); bm.free()
print("corps :", len(fb.data.vertices), "sommets visibles")

# --- 6. Poids des vêtements et accessoires -------------------------------------
def transfer(dst):
    dst.vertex_groups.clear()
    for n in PARENT:
        dst.vertex_groups.new(name=n)
    m = dst.modifiers.new("dt", "DATA_TRANSFER")
    m.object = fb_full
    m.use_vert_data = True
    m.data_types_verts = {"VGROUP_WEIGHTS"}
    m.vert_mapping = "POLYINTERP_NEAREST"
    m.layers_vgroup_select_src = "ALL"
    m.layers_vgroup_select_dst = "NAME"
    with bpy.context.temp_override(object=dst, active_object=dst):
        bpy.ops.object.modifier_apply(modifier="dt")


# source complète (corps avant suppression) pour le transfert
fb_full = freeze(body); fb_full.name = "src_poids"
merge_groups(fb_full)
for n, o in fparts.items():
    rigid_head = any(k in n for k in ("cheveux", "eyebrows", "eyelashes", "high-poly"))
    if rigid_head:
        o.vertex_groups.clear()
        for b in PARENT:
            o.vertex_groups.new(name=b)
        o.vertex_groups["head"].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    else:
        transfer(o)
bpy.data.objects.remove(fb_full, do_unlink=True)

# --- 7. Rotation (regard vers +Y Blender = -Z Godot), bassin à l'origine -------
c = J["hips"]
T = Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation(Vector((-c.x, -c.y, 0)))
for o in [fb] + list(fparts.values()):
    o.data.transform(T)
    o.matrix_world = Matrix.Identity(4)
J = {k: T @ v for k, v in J.items()}

# --- 8. Armature aux noms des pivots --------------------------------------------
for o in list(bpy.data.objects):
    if o.type == "ARMATURE" or o in parts or o is body:
        bpy.data.objects.remove(o, do_unlink=True)
arm = bpy.data.armatures.new(CID + "_squelette")
ao = bpy.data.objects.new(CID + "_squelette", arm)
bpy.context.scene.collection.objects.link(ao)
bpy.context.view_layer.objects.active = ao
bpy.ops.object.mode_set(mode="EDIT")
CHILD = {"hips": "spine", "spine": "chest", "chest": "neck", "neck": "head"}
for S in "RL":
    CHILD.update({f"upper_arm_{S}": f"forearm_{S}", f"forearm_{S}": f"hand_{S}", f"thigh_{S}": f"shin_{S}",
                  f"shin_{S}": f"foot_{S}"})
for n in PARENT:
    eb = arm.edit_bones.new(n)
    eb.head = J[n]
    if n in CHILD:
        eb.tail = J[CHILD[n]]
    elif n == "head":
        eb.tail = J[n] + Vector((0, 0, 0.2))
    elif n.startswith("hand"):
        eb.tail = J["_fist_" + n[-1]]
    else:  # pied
        eb.tail = J["_ball_" + n[-1]]
    if (eb.tail - eb.head).length < 0.01:
        eb.tail = eb.head + Vector((0, 0, 0.05))
for n, p in PARENT.items():
    if p:
        arm.edit_bones[n].parent = arm.edit_bones[p]
bpy.ops.object.mode_set(mode="OBJECT")
for o in [fb] + list(fparts.values()):
    o.parent = ao
    m = o.modifiers.new("squelette", "ARMATURE")
    m.object = ao


# --- 9. Matériaux exportables ----------------------------------------------------
def small(path, name, value=1.0, sat=1.0, alpha=False, size=TEX):
    im = Image.open(bpy.path.abspath(path))
    im = im.convert("RGBA" if alpha or im.mode in ("RGBA", "LA") else "RGB")
    im.thumbnail((size, size))
    if sat != 1.0 or value != 1.0:
        rgb = im.convert("RGB")
        rgb = ImageEnhance.Color(rgb).enhance(sat)
        rgb = ImageEnhance.Brightness(rgb).enhance(value)
        if im.mode == "RGBA":
            rgb.putalpha(im.getchannel("A"))
        im = rgb
    ext = "png" if im.mode == "RGBA" else "jpg"
    dst = os.path.join(OUT, "tex", f"{name}.{ext}")
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    im.save(dst, quality=88) if ext == "jpg" else im.save(dst, optimize=True)
    return dst


def simple(name, color=None, img=None, rough=0.8, alpha=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    if color:
        b.inputs["Base Color"].default_value = (*color, 1)
    if img:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(img)
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
        if alpha:
            nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
            m.blend_method = "HASHED" if hasattr(m, "blend_method") else None
    return m


def first_image(o):
    for ms in o.data.materials:
        if ms and ms.node_tree:
            for n in ms.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    return n.image.filepath
    return None


skin = first_image(fb)
fb.data.materials.clear()
fb.data.materials.append(simple("peau", img=small(skin, "peau"), rough=0.6))
EYES = os.path.expanduser("~/.config/blender/5.3/extensions/.user/user_default/mpfb/data/eyes/materials")
for n, o in fparts.items():
    img = first_image(o)
    o.data.materials.clear()
    if "high-poly" in n:
        cands = [f for f in os.listdir(EYES) if f == spec.get("eyes", "brown") + "_eye.png"]
        path = os.path.join(EYES, cands[0]) if cands else None
        o.data.materials.append(simple("yeux", img=small(path, "yeux", size=256) if path else None, color=None if path else (0.3, 0.2, 0.1), rough=0.2))
    elif "cheveux" in n:
        o.data.materials.append(simple("cheveux", img=small(img, "cheveux", spec.get("hair_value", 1), spec.get("hair_sat", 1), True, size=512), rough=0.55, alpha=True))
    elif "eyebrows" in n or "eyelashes" in n:
        o.data.materials.append(simple("sourcils" if "eyebrows" in n else "cils", img=small(img, n.split("_")[1], alpha=True, size=256), alpha=True))
    elif "ceinture" in n:
        o.data.materials.append(bpy.data.materials.get("ceinture_x") or simple("ceinture_x", color=(0.85, 0.85, 0.82)))
        o.data.materials[0].name = "ceinture"
    elif "_col" in n:
        o.data.materials.append(bpy.data.materials.get("dobok_col_x") or simple("dobok_col_x", color=(0.012, 0.012, 0.014), rough=0.6))
    else:
        o.data.materials.append(bpy.data.materials.get("dobok_x") or simple("dobok_x", color=(0.01, 0.01, 0.012), rough=0.85))
    short = n.replace(CID + "_", "").replace(CID + ".", "")
    # noms sans suffixe « _col » : Godot en ferait des formes de collision
    o.name = {"col": "encolure", "col_poignet_l": "parement_l", "col_poignet_r": "parement_r",
              "high-poly": "yeux"}.get(short, short)
fb.name = "corps"
for m in bpy.data.materials:
    if m.name.endswith("_x"):
        m.name = m.name[:-2]

# --- 10. Export ----------------------------------------------------------------------
for o in bpy.data.objects:
    o.select_set(o is ao or o.parent is ao)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, CID + ".glb"), export_format="GLB", use_selection=True,
                          export_skins=True, export_animations=False, export_morph=False,
                          export_yup=True, export_image_format="AUTO")
hand_len = (J["_fist_R"] - J["hand_R"]).length
info = {
    "id": CID,
    "taille": round(max(v.co.z for o in [fb] for v in o.data.vertices), 3),
    "grip": round(hand_len * 0.85, 3),
    "talon": round(min(v.co.y for v in fb.data.vertices if v.co.z < 0.05), 3),
    "pointe": round(max(v.co.y for v in fb.data.vertices if v.co.z < 0.05), 3),
    "sommets": sum(len(o.data.vertices) for o in [fb] + list(fparts.values())),
}
json.dump(info, open(os.path.join(OUT, CID + ".json"), "w"), indent=1)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, CID + "_rig.blend"))
print("EXPORT", info)
