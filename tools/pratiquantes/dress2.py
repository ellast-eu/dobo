"""Dobok noir en pièces séparées, ajusté sur chaque corps MakeHuman :
veste ample (pans sur les hanches, manches larges), pantalon large resserré
à la cheville, col croisé gauche sur droite, ceinture plate nouée avec deux pans.

Usage : python3 dress2.py entree.blend sortie.blend [--export]
  --export : maillages plus légers (pas de subdivision), pour le temps réel.
"""
import sys
import math
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

SRC, DST = sys.argv[1], sys.argv[2]
EXPORT = "--export" in sys.argv
bpy.ops.wm.open_mainfile(filepath=SRC)
NAMES = ("confirmee", "eleve", "maitresse", "combattante")


def mat(name, rgb, rough=0.75, sheen=0.05, spec=0.25):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Sheen Weight"].default_value = sheen
    b.inputs["Specular IOR Level"].default_value = spec
    return m


FABRIC = mat("dobok", (0.0045, 0.0045, 0.0052))
COLLAR = mat("dobok_col", (0.006, 0.006, 0.007), 0.55, 0.02, 0.35)
BELT = mat("ceinture", (0.82, 0.81, 0.77), 0.7)


def seg(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    q = a + ab * t
    return (p - q).length, t, q


def smooth_field(bm, disp, iters):
    for _ in range(iters):
        nd = {}
        for i, d in disp.items():
            nb = [e.other_vert(bm.verts[i]).index for e in bm.verts[i].link_edges]
            nb = [k for k in nb if k in disp]
            nd[i] = (d + sum((disp[k] for k in nb), Vector())) / (1 + len(nb)) if nb else d
        disp = nd
    return disp


def make_obj(name, verts, faces, material, parent_mw, mods):
    me = bpy.data.meshes.new(name)
    me.from_pydata([parent_mw.inverted() @ v for v in verts], [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.matrix_world = parent_mw.copy()
    me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = True
    for mtype, kw in mods:
        m = o.modifiers.new(mtype, mtype)
        for k, v in kw.items():
            setattr(m, k, v)
    return o


def strip(points, normals, half_width, side_hint=None):
    """Bande de quads le long d'un chemin posé sur une surface (sans vrille)."""
    verts, faces = [], []
    n = len(points)
    ns = list(normals)
    for _ in range(6):  # normales lissées le long du chemin
        ns = [(ns[max(i - 1, 0)] + ns[i] * 2 + ns[min(i + 1, n - 1)]).normalized() for i in range(n)]
    prev = None
    for i in range(n):
        t = (points[min(i + 1, n - 1)] - points[max(i - 1, 0)]).normalized()
        s = ns[i].cross(t).normalized() if side_hint is None else side_hint
        if prev is not None and s.dot(prev) < 0:
            s = -s
        prev = s
        w = half_width(i / (n - 1)) if callable(half_width) else half_width
        verts += [points[i] - s * w, points[i] + s * w]
        if i:
            a = 2 * (i - 1)
            faces.append((a, a + 1, a + 3, a + 2))
    return verts, faces


def catmull(pts, per_seg=10):
    out = []
    P = [pts[0]] + pts + [pts[-1]]
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(per_seg):
            t = k / per_seg
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(pts[-1])
    return out


for body in [bpy.data.objects[n] for n in NAMES if n in bpy.data.objects]:
    for o in [o for o in bpy.data.objects if o.name.startswith(body.name + "_") and
              any(k in o.name for k in ("_dobok", "_veste", "_pantalon", "_col", "_ceinture"))]:
        bpy.data.objects.remove(o, do_unlink=True)
    for m in body.modifiers:
        m.show_viewport = False
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(body.evaluated_get(dg), depsgraph=dg)
    for m in body.modifiers:
        m.show_viewport = True
    MW = body.matrix_world.copy()
    R3 = MW.to_3x3()
    vg = {g.index: g.name for g in body.vertex_groups}
    groups = {}
    for v in body.data.vertices:
        for g in v.groups:
            groups.setdefault(vg[g.group], []).append(v.index)
    co = [MW @ v.co for v in me.vertices]
    nrm = [(R3 @ v.normal).normalized() for v in me.vertices]

    def J(name):
        ids = groups["joint-" + name]
        return sum((co[i] for i in ids), Vector()) / len(ids)
    j = {n: J(n) for n in ["neck", "pelvis", "spine-1", "spine-3", "head", "l-shoulder", "r-shoulder",
                           "l-hand", "r-hand", "l-upper-leg", "r-upper-leg", "l-ankle", "r-ankle"]}
    bodyset = set(groups["body"])
    waist_z = j["pelvis"].lerp(j["spine-1"], 0.55).z
    hem_z = j["pelvis"].z - 0.17
    neck_z = j["neck"].z - 0.015

    # --- Classement de chaque sommet du corps : tronc, bras ou jambe.
    kind = {}
    for i in bodyset:
        p = co[i]
        best = None
        for side in "lr":
            d, t, q = seg(p, j[f"{side}-shoulder"], j[f"{side}-hand"])
            if t > 0.04 and (best is None or d < best[0]):
                best = (d, "arm", t, q)
            d, t, q = seg(p, j[f"{side}-upper-leg"], j[f"{side}-ankle"])
            if t > 0.12 and (best is None or d < best[0]):
                best = (d, "leg", t, q)
        dt, tt, qt = seg(p, j["pelvis"], j["neck"])
        in_torso = j["pelvis"].z - 0.05 < p.z < j["neck"].z and dt < 0.19
        arm_near = best is not None and best[1] == "arm" and best[0] < 0.07 and best[2] > 0.12
        if best is None or (in_torso and not arm_near) or dt < best[0] - 0.02:
            best = (dt, "torso", tt, qt)
        kind[i] = best

    def pants_off(i):
        """Pantalon : jambe droite et large, rayon cible 10 → 12 cm, léger resserrement à la cheville."""
        d, k, t, q = kind[i]
        if k == "leg":
            target = 0.10 + 0.02 * t
            if t > 0.93:
                target -= 0.25 * (t - 0.93)
            return max(0.025, target - d)
        return 0.03

    def sleeve_off(i):
        """Manche : rayon cible 6,5 → 10 cm, évasée vers le poignet."""
        d, k, t, q = kind[i]
        return max(0.022, 0.065 + 0.035 * t ** 1.2 - d)

    # --- Col : chemin du col croisé (gauche sur droite).
    neck_ring = [co[i] for i in bodyset if abs(co[i].z - (neck_z - 0.03)) < 0.008]
    r_neck = sum(((p - j["neck"]) * Vector((1, 1, 0))).length for p in neck_ring) / max(len(neck_ring), 1)
    N = j["neck"]
    R = r_neck + 0.045
    front_y = min(co[i].y for i in bodyset if abs(co[i].z - (N.z - 0.16)) < 0.01 and abs(co[i].x - N.x) < 0.05)
    P = Vector((N.x - 0.015, front_y - 0.05, N.z - 0.175))              # croisement des pans
    W = Vector((N.x - 0.13, front_y - 0.05, waist_z + 0.01))            # fin du pan, sous la ceinture
    FL = N + Vector((+0.05, -R * 0.85, -0.045))                          # devant gauche (porteuse)
    FR = N + Vector((-0.05, -R * 0.85, -0.045))
    SL, SR = N + Vector((R, 0.01, -0.03)), N + Vector((-R, 0.01, -0.03))
    BK = N + Vector((0, R * 0.95, -0.015))

    def in_v(p):
        """Ouverture du col : triangle FL-FR-P vu de face, prolongé jusqu'au cou."""
        if p.y > N.y or p.z < P.z or p.z > neck_z + 0.05:
            return False
        h = (p.z - P.z) / max(FL.z - P.z, 1e-3)
        half = 0.012 + h * (FL.x - P.x - 0.012) if h < 1 else 1.0
        return abs(p.x - P.x) < half - 0.006

    # --- Veste et pantalon : copies du corps poussées vers l'extérieur.
    def build(part):
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        orig = bm.verts.layers.int.new("orig")
        for v in bm.verts:
            v[orig] = v.index
        new = {}
        for i in bodyset:
            d, k, t, q = kind[i]
            p, n = co[i], nrm[i]
            if p.z > neck_z or (k == "arm" and t > 0.91) or (k == "leg" and t > 0.985):
                continue
            radial = (p - q).normalized() if (p - q).length > 1e-6 else n
            if part == "veste":
                if k == "leg" and p.z < hem_z:
                    continue
                if k == "leg":  # pans de la veste : au-dessus du pantalon, sans dépasser l'aine
                    off, dirv = pants_off(i) + 0.022, (radial if t > 0.2 else n)
                if in_v(p):
                    continue
                if k == "arm":
                    off, dirv = sleeve_off(i), radial
                elif k == "leg":
                    pass
                else:
                    off, dirv = 0.04, n
                    if p.z < waist_z:  # pans qui s'évasent sur les hanches
                        off = max(off, pants_off(i) + 0.022)
            else:
                if k == "arm" or (k == "torso" and p.z > waist_z + 0.04):
                    continue
                off, dirv = pants_off(i), (radial if k == "leg" else n)
            new[i] = p + dirv * off
        disp = smooth_field(bm, {i: new[i] - co[i] for i in new}, 8)
        verts = {}
        for i, dv in disp.items():
            n = nrm[i]
            if dv.dot(n) < 0.014:
                dv = dv + n * (0.014 - dv.dot(n))
            verts[i] = co[i] + dv
        for v in bm.verts:
            if v.index in verts:
                v.co = MW.inverted() @ verts[v.index]
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in verts], context="VERTS")
        inv = MW.inverted()
        if part == "veste":  # encolure : bord lissé le long de la boucle (plus de dents de scie)
            neckb = [v for v in bm.verts if v.is_boundary and kind[v[orig]][1] != "arm"
                     and (MW @ v.co).z > P.z - 0.02]
            nb = set(neckb)
            for _ in range(12):
                upd = {}
                for v in neckb:
                    nbr = [e.other_vert(v) for e in v.link_edges if e.is_boundary and e.other_vert(v) in nb]
                    if len(nbr) == 2:
                        upd[v] = v.co * 0.5 + (nbr[0].co + nbr[1].co) * 0.25
                for v, c in upd.items():
                    v.co = c
        for v in bm.verts:
            if not v.is_boundary:
                continue
            w = MW @ v.co
            ko = kind[v[orig]][1]
            if part == "veste" and ko != "arm" and P.z - 0.02 < w.z < neck_z + 0.05 and w.y < N.y:
                # bords du V redressés sur les droites FL-P et FR-P
                h = min(1.0, (w.z - P.z) / max(FL.z - P.z, 1e-3))
                half = 0.012 + max(h, 0) * (FL.x - P.x - 0.012) - 0.006
                tx = P.x + (half if w.x > P.x else -half)
                if w.z < FL.z + 0.01 and abs(w.x - tx) < 0.035:
                    w.x = tx
            elif part == "veste" and ko != "arm" and w.z < waist_z - 0.03:          # bas de la veste
                w.z = hem_z + 0.004
            elif part == "pantalon" and w.z < j["l-ankle"].z + 0.15:  # bas du pantalon
                w.z = max(j["l-ankle"].z, j["r-ankle"].z) - 0.01
            elif part == "veste" and ko == "arm":          # poignets
                side = "l" if w.x > j["pelvis"].x else "r"
                a, b = j[f"{side}-shoulder"], j[f"{side}-hand"]
                ax = (b - a).normalized()
                plane = a.lerp(b, 0.905)
                w = w - ax * (w - plane).dot(ax)
            v.co = inv @ w
        m2 = bpy.data.meshes.new(f"{body.name}_{part}")
        bm.to_mesh(m2)
        bm.free()
        o = bpy.data.objects.new(f"{body.name}_{part}", m2)
        bpy.context.scene.collection.objects.link(o)
        o.matrix_world = MW.copy()
        m2.materials.append(FABRIC)
        for p in m2.polygons:
            p.use_smooth = True
        o.modifiers.new("epaisseur", "SOLIDIFY").thickness = 0.005
        if not EXPORT:
            o.modifiers.new("lissage", "SUBSURF").levels = 1
        return o

    pants = build("pantalon")
    jacket = build("veste")
    jv = [jacket.matrix_world @ v.co for v in jacket.data.vertices]
    bvh = BVHTree.FromPolygons(jv, [tuple(p.vertices) for p in jacket.data.polygons])

    def on_jacket(pts, lift=0.006):
        out, ns = [], []
        for p in pts:
            loc, n, _, _ = bvh.find_nearest(p)
            if loc is None:
                loc, n = p, Vector((0, -1, 0))
            # Normale tournée vers l'extérieur (côté opposé à l'axe du corps).
            axis = Vector((N.x, (N.y + j["pelvis"].y) / 2, loc.z))
            if n.dot(loc - axis) < 0:
                n = -n
            out.append(loc + n * lift)
            ns.append(n)
        return out, ns

    # Col : bande posée sur le vrai bord de l'encolure de la veste, puis pan
    # extérieur (côté gauche de la porteuse, +X) qui croise jusque sous la ceinture.
    jm = jacket.data
    deg = {}
    for p in jm.polygons:
        for ek in p.edge_keys:
            deg[ek] = deg.get(ek, 0) + 1
    adj = {}
    for (u, w), c in deg.items():
        if c != 1:
            continue
        if min(jv[u].z, jv[w].z) < P.z - 0.03 or (jv[u] - N).length > 0.3:
            continue
        adj.setdefault(u, []).append(w)
        adj.setdefault(w, []).append(u)
    start = min(adj, key=lambda k: jv[k].z)
    nxt = max(adj[start], key=lambda k: jv[k].x)    # on part vers le côté gauche (+X)
    loop, prev, cur = [start], start, nxt
    while cur != start and len(loop) < 2000:
        loop.append(cur)
        cand = [k for k in adj.get(cur, []) if k != prev]
        if not cand:
            break
        prev, cur = cur, cand[0]
    print(body.name, "encolure", len(loop), "sommets, ferme:", cur == start, "branches:", sum(1 for k in adj if len(adj[k]) != 2))
    edge = [jv[k] for k in loop]
    # rééchantillonnage régulier (1 cm) puis lissage
    def resample(pts, step=0.01):
        out = [pts[0]]
        acc = 0.0
        for i in range(1, len(pts)):
            a0, a1 = pts[i - 1], pts[i]
            L = (a1 - a0).length
            while acc + L >= step:
                t = (step - acc) / L
                a0 = a0.lerp(a1, t)
                out.append(a0)
                L = (a1 - a0).length
                acc = 0.0
            acc += L
        return out
    edge = resample(edge)
    for _ in range(6):
        edge = [edge[0]] + [(edge[i - 1] + edge[i] * 2 + edge[i + 1]) / 4 for i in range(1, len(edge) - 1)] + [edge[-1]]
    # le pan intérieur (côté droit) s'arrête sous le croisement : on coupe la fin
    edge = edge[: max(2, len(edge) - 3)]
    flap = []
    for k in range(1, 13):
        q = W.lerp(edge[0], k / 13)
        hit = bvh.ray_cast(Vector((q.x, q.y - 0.5, q.z)), Vector((0, 1, 0)), 1.0)
        if hit[0] is not None:
            flap.append(hit[0])
    pts = resample(flap + edge)
    for _ in range(4):
        pts = [pts[0]] + [(pts[i - 1] + pts[i] * 2 + pts[i + 1]) / 4 for i in range(1, len(pts) - 1)] + [pts[-1]]
    ns = []
    for p in pts:
        loc, n, _, _ = bvh.find_nearest(p)
        ax = Vector((N.x, N.y, p.z))
        if n.dot(p - ax) < 0:
            n = -n
        ns.append(n)
    pts = [p + n * 0.006 for p, n in zip(pts, ns)]
    cv, cf = strip(pts, ns, 0.024)
    make_obj(f"{body.name}_col", cv, cf, COLLAR, MW, [("SOLIDIFY", {"thickness": 0.007, "offset": 0.0})])

    # Ceinture : anneau plat posé sur la veste, nœud et deux pans devant.
    ring, rn = [], []
    cx, cy = j["pelvis"].x, j["pelvis"].y
    for k in range(48):
        a = 2 * math.pi * k / 48
        d = Vector((math.sin(a), -math.cos(a), 0))
        hit = bvh.ray_cast(Vector((cx, cy, waist_z)), d, 0.4)
        if hit[0] is not None:
            ring.append(hit[0] + d * 0.012)
            rn.append(d)
    ring.append(ring[0]); rn.append(rn[0])
    bv, bf = strip(ring, rn, 0.024, side_hint=Vector((0, 0, 1)))
    make_obj(f"{body.name}_ceinture", bv, bf, BELT, MW, [("SOLIDIFY", {"thickness": 0.007})])
    front = ring[0]
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=front + Vector((0, -0.012, 0)))
    knot = bpy.context.active_object
    knot.name = f"{body.name}_ceinture_noeud"
    knot.scale = (0.055, 0.03, 0.05)
    knot.data.materials.append(BELT)
    bev = knot.modifiers.new("arrondi", "BEVEL"); bev.width = 0.008; bev.segments = 3
    for sgn in (-1, 1):
        tail = [front + Vector((sgn * (0.012 + 0.04 * s), -0.03 - 0.015 * s, -0.02 - 0.26 * s)) for s in
                [k / 8 for k in range(9)]]
        tv, tf = strip(tail, [Vector((0, -1, 0))] * len(tail), 0.022)
        make_obj(f"{body.name}_ceinture_pan{'G' if sgn > 0 else 'D'}", tv, tf, BELT, MW,
                 [("SOLIDIFY", {"thickness": 0.006})])
    def band_around(center, axis, ref, radius_max, half, name, lift=0.006):
        axis = axis.normalized()
        u = (ref - axis * ref.dot(axis)).normalized()
        v = axis.cross(u)
        pts, nn = [], []
        for k in range(40):
            a = 2 * math.pi * k / 40
            d = u * math.cos(a) + v * math.sin(a)
            hit = bvh.ray_cast(center, d, radius_max)
            if hit[0] is not None:
                pts.append(hit[0] + d * lift); nn.append(d)
        if len(pts) > 10:
            pts.append(pts[0]); nn.append(nn[0])
            bv2, bf2 = strip(pts, nn, half, side_hint=axis)
            make_obj(name, bv2, bf2, COLLAR, MW, [("SOLIDIFY", {"thickness": 0.005})])
    for side in "lr":
        a, b = j[f"{side}-shoulder"], j[f"{side}-hand"]
        c = a.lerp(b, 0.885)
        band_around(c, b - a, Vector((0, 0, 1)), 0.2, 0.016, f"{body.name}_col_poignet_{side}")
        lg = j[f"{side}-upper-leg"].lerp(j[f"{side}-ankle"], 0.0)
    print(body.name, "dobok :", len(jacket.data.vertices), "+", len(pants.data.vertices), "sommets")

bpy.ops.wm.save_as_mainfile(filepath=DST)
print("habillé")
