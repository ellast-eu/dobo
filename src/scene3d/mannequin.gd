class_name Mannequin
extends Node3D
## Mannequin humanoïde low-poly, construit en code : une hiérarchie de pivots
## (bassin → cuisse → tibia → pied…), sans squelette animé ni skinning.
## Principe repris du personnage articulé de Règles vitales.
##
## Repère : le mannequin regarde vers -Z, sa droite est +X, le haut +Y.
## Au repos, bras et jambes pendent (axe -Y du pivot). Une rotation X positive
## porte un membre vers l'avant (cuisse levée, bras tendu devant).
##
## Une pose (data/postures.json) :
##   {"v": 1, "skeleton": "mannequin_v1", "grip": "two_hands" | "right_hand",
##    "root": {"pos": [x, 0, z]},                 (optionnel, y recalculé)
##    "bones": {"thigh.R": [x, y, z], …}}           (degrés, ordre Euler YXZ)
## Seuls les pivots qui s'écartent du repos sont listés.
## En prise à deux mains, le bras gauche est placé automatiquement sur la
## poignée (cinématique inverse) : ses rotations éventuelles sont ignorées.
##
## Apparence : le mannequin de blocs, ou une pratiquante réaliste
## (assets/pratiquantes/<id>.glb, voir tools/pratiquantes). Le personnage a un
## squelette aux mêmes noms que les pivots ; les pivots prennent ses
## mensurations et pilotent ses os. Les poses restent les mêmes.

const SKELETON := "mannequin_v1"
const JOINTS := [
	"hips", "spine", "chest", "neck", "head",
	"upper_arm.R", "forearm.R", "hand.R", "sword",
	"upper_arm.L", "forearm.L", "hand.L",
	"thigh.R", "shin.R", "foot.R",
	"thigh.L", "shin.L", "foot.L",
]
const JOINT_LABELS := {
	"hips": "Bassin", "spine": "Dos (bas)", "chest": "Buste", "neck": "Cou", "head": "Tête",
	"upper_arm.R": "Bras droit", "forearm.R": "Avant-bras droit", "hand.R": "Poignet droit",
	"sword": "Sabre dans la main",
	"upper_arm.L": "Bras gauche", "forearm.L": "Avant-bras gauche", "hand.L": "Poignet gauche",
	"thigh.R": "Cuisse droite", "shin.R": "Genou droit", "foot.R": "Pied droit",
	"thigh.L": "Cuisse gauche", "shin.L": "Genou gauche", "foot.L": "Pied gauche",
}

# Mensurations (mètres) : adulte d'environ 1,70 m.
const UPPER_ARM := 0.29
const FOREARM := 0.26
const GRIP := 0.07  # du poignet au centre du poing
const THIGH := 0.43
const SHIN := 0.43
const ANKLE_H := 0.07
const HIPS_REST_Y := 0.95
# Sabre (mokgeom) : repère local du pivot « sword », lame vers -Z.
const BLADE_LEN := 0.74
const HILT_BACK := 0.23  # longueur de poignée derrière le poing droit
const LEFT_GRIP_Z := 0.17  # position de la main gauche sur la poignée

const COL_TOP := Color("#e9e5dc")
const COL_PANTS := Color("#2b3242")
const COL_SKIN := Color("#c4a88c")
const COL_WOOD := Color("#9a6b3f")
const COL_HILT := Color("#3a2a20")

## Apparences proposées dans les Réglages, montrées par leur vignette
## (assets/pratiquantes/vignette_<id>.png, tools/vignettes.gd).
const SKINS := ["mannequin", "eleve", "confirmee", "maitresse", "combattante"]
const SKIN_DIR := "res://assets/pratiquantes/"
const LIMBS := ["upper_arm.R", "forearm.R", "hand.R", "upper_arm.L", "forearm.L", "hand.L",
	"thigh.R", "shin.R", "thigh.L", "shin.L"]

# Mensurations (mètres) : celles du mannequin, ou celles de la pratiquante.
var upper_arm := UPPER_ARM
var forearm := FOREARM
var grip_len := GRIP
var thigh := THIGH
var shin := SHIN
var ankle_h := ANKLE_H
var hips_rest_y := HIPS_REST_Y
var toe_z := -0.18  # semelle, repère du pied (vers l'avant = -Z)
var heel_z := 0.06
var offsets := {
	"spine": Vector3(0, 0.08, 0), "chest": Vector3(0, 0.20, 0), "neck": Vector3(0, 0.21, 0),
	"head": Vector3(0, 0.08, 0), "upper_arm.R": Vector3(0.20, 0.17, 0), "upper_arm.L": Vector3(-0.20, 0.17, 0),
	"thigh.R": Vector3(0.10, -0.06, 0), "thigh.L": Vector3(-0.10, -0.06, 0),
}
var skin := "mannequin"

var joints := {}  # nom -> Node3D
var left_ik := false  # au repos, le sabre est tenu de la main droite seule
var left_reachable := true
var ghost := false

var _materials: Array[StandardMaterial3D] = []
var _belt_mat: StandardMaterial3D
var _belt_mat2: StandardMaterial3D  # bande du bas (ceintures bicolores)
var _belt_shader: ShaderMaterial  # ceinture de la pratiquante
var _belt_split := 0.0  # séparation des deux bandes, au-dessus du bassin
var _skin_root: Node3D
var _skel: Skeleton3D
var _bone := {}  # pivot -> indice de l'os
var _parent_joint := {}  # pivot -> pivot parent (pour les poses locales)
var _align := {}  # pivot -> base de l'os au repos du mannequin (repère du mannequin)
var _to_skel := Transform3D.IDENTITY  # repère du mannequin -> repère du squelette

static var _geometry_cache := {}  # id -> mensurations lues dans le .glb


## `skin_id` : "mannequin" ou l'identifiant d'une pratiquante. Le fantôme
## reprend les mensurations de la pratiquante mais reste en blocs translucides.
func _init(as_ghost := false, skin_id := "mannequin") -> void:
	ghost = as_ghost
	if skin_id != "mannequin" and SKINS.has(skin_id) and ResourceLoader.exists(SKIN_DIR + skin_id + ".glb"):
		skin = skin_id
		_load_skin()
	_build()


func _ready() -> void:
	update_derived()


func _process(_delta: float) -> void:
	if _skel:
		_sync_skin()


static func skin_thumbnail(id: String) -> Texture2D:
	var path := SKIN_DIR + "vignette_%s.png" % id
	return load(path) if ResourceLoader.exists(path) else null


# --- API ------------------------------------------------------------------

func joint(name: String) -> Node3D:
	return joints.get(name)


## Rotations actuelles de tous les pivots (pour interpolation / édition).
func get_quats() -> Dictionary:
	var q := {}
	for n in JOINTS:
		q[n] = joints[n].quaternion
	return q


## Applique des rotations (Quaternion par pivot ; pivots absents = repos).
func apply_quats(q: Dictionary, root_xz := Vector2.ZERO, grip := "two_hands") -> void:
	for n in JOINTS:
		joints[n].quaternion = q.get(n, Quaternion.IDENTITY)
	joints.hips.position = Vector3(root_xz.x, hips_rest_y, root_xz.y)
	left_ik = grip == "two_hands"
	update_derived()


func apply_pose(pose: Variant) -> void:
	var p: Dictionary = pose if pose is Dictionary else {}
	var root: Array = p.get("root", {}).get("pos", [0, 0, 0])
	apply_quats(pose_to_quats(p), Vector2(float(root[0]), float(root[2])), str(p.get("grip", "two_hands" if not p.is_empty() else "right_hand")))


## Pose de données -> {pivot: Quaternion}.
static func pose_to_quats(pose: Dictionary) -> Dictionary:
	var q := {}
	var bones: Dictionary = pose.get("bones", {})
	for n in bones:
		var e: Array = bones[n]
		q[n] = Quaternion.from_euler(Vector3(deg_to_rad(float(e[0])), deg_to_rad(float(e[1])), deg_to_rad(float(e[2]))))
	return q


## {pivot: Quaternion} -> pose de données (degrés arrondis, pivots au repos omis).
static func quats_to_pose(q: Dictionary, grip: String, root_xz := Vector2.ZERO) -> Dictionary:
	var bones := {}
	for n in JOINTS:
		if not q.has(n):
			continue
		if grip == "two_hands" and n in ["upper_arm.L", "forearm.L", "hand.L"]:
			continue  # calculé par IK
		var e: Vector3 = (q[n] as Quaternion).get_euler()
		var d := [roundi(rad_to_deg(e.x)), roundi(rad_to_deg(e.y)), roundi(rad_to_deg(e.z))]
		if d != [0, 0, 0]:
			bones[n] = d
	var pose := {"v": 1, "skeleton": SKELETON, "grip": grip, "bones": bones}
	if root_xz != Vector2.ZERO:
		pose["root"] = {"pos": [snappedf(root_xz.x, 0.01), 0, snappedf(root_xz.y, 0.01)]}
	return pose


## Place le poing droit en `target` (repère du mannequin) et oriente la lame
## selon `blade_dir` (cinématique inverse du bras droit). Sert aux outils de
## calage des coupes ; le résultat se relit avec get_quats() / quats_to_pose().
## `edge_hint` : direction vers laquelle tourner le tranchant (sens de la coupe).
func aim_sword(target: Vector3, blade_dir: Vector3, edge_hint := Vector3.ZERO) -> void:
	var ua: Node3D = joints["upper_arm.R"]
	var fa: Node3D = joints["forearm.R"]
	var hand: Node3D = joints["hand.R"]
	fa.quaternion = Quaternion.IDENTITY
	hand.quaternion = Quaternion.IDENTITY
	var s := ua.global_position
	var t := global_transform * target
	var a := upper_arm
	var b := forearm + grip_len
	var to := t - s
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.001)
	var dir := to.normalized()
	var body: Basis = joints.chest.global_transform.basis
	var pole := (body * Vector3(0.35, -1.0, 0.25)).normalized()
	var n := (pole - dir * pole.dot(dir))
	n = n.normalized() if n.length() > 1e-4 else body.z
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var elbow := s + dir * (a * cos_a) + n * (a * sqrt(1.0 - cos_a * cos_a))
	_aim_down(ua, elbow - s, body * Vector3.FORWARD)
	_aim_down(fa, (s + dir * d) - elbow, body * Vector3.FORWARD)
	# Lame : -Z local = blade_dir ; tranchant (-Y local) vers edge_hint.
	var z := -(global_transform.basis * blade_dir).normalized()
	var e := global_transform.basis * (edge_hint if edge_hint != Vector3.ZERO else Vector3.DOWN)
	var y := -(e - z * e.dot(z))
	if y.length() < 1e-3:
		y = Vector3.UP - z * z.y
	y = y.normalized()
	var x := y.cross(z).normalized()
	var sw: Node3D = joints.sword
	var gt := sw.global_transform
	gt.basis = Basis(x, y, z)
	sw.global_transform = gt
	update_derived()


## Main gauche sur la poignée + recalage au sol. À rappeler après toute modif.
func update_derived() -> void:
	if not is_inside_tree():
		return  # les positions globales n'existent qu'une fois dans l'arbre (_ready rappelle)
	if left_ik:
		_solve_left_arm()
	else:
		left_reachable = true
	_ground()
	if _skel:
		_sync_skin()


func set_belt_color(c: Color, bottom := Color(0, 0, 0, 0)) -> void:
	var c2 := c if bottom.a == 0.0 else bottom
	_belt_mat.albedo_color = c
	_belt_mat2.albedo_color = c2
	if _belt_shader:
		_belt_shader.set_shader_parameter("top", c)
		_belt_shader.set_shader_parameter("bottom", c2)


## Couleur(s) de la ceinture d'un grade (bande du haut, bande du bas).
func set_belt_grade(g: Dictionary) -> void:
	set_belt_color(Color(g.get("couleur_hex", "#ffffff")),
		Color(g.couleur2_hex) if g.has("couleur2_hex") else Color(0, 0, 0, 0))


## Matériaux translucides pour la comparaison « fantôme ».
func set_ghost_tint(c: Color) -> void:
	for m in _materials:
		m.albedo_color = Color(c, 0.33)


# --- Repères (pour les guides visuels) --------------------------------------

func sword_tip() -> Vector3:
	return joints.sword.global_transform * Vector3(0, 0, -BLADE_LEN - 0.06)


func sword_base() -> Vector3:
	return joints.sword.global_transform * Vector3(0, 0, -0.06)


## Angle de la lame par rapport à l'horizontale (degrés, positif = pointe vers le haut).
func blade_elevation() -> float:
	var d := (sword_tip() - sword_base()).normalized()
	return rad_to_deg(asin(clampf(d.y, -1.0, 1.0)))


## Point de contact au sol d'un pied (milieu de la semelle) et son orientation.
func foot_contact(side: String) -> Transform3D:
	var f: Node3D = joints["foot." + side]
	var t := f.global_transform
	t.origin = t * Vector3(0, -ankle_h, (toe_z + heel_z) / 2.0)
	return t


## Centre de masse approché : moyenne pondérée de quelques segments.
func center_of_mass() -> Vector3:
	var pts := {
		"chest": 0.30, "hips": 0.25, "head": 0.08,
		"thigh.L": 0.10, "thigh.R": 0.10, "shin.L": 0.05, "shin.R": 0.05,
		"forearm.L": 0.035, "forearm.R": 0.035,
	}
	var sum := Vector3.ZERO
	var w := 0.0
	for n in pts:
		var node: Node3D = joints[n]
		var mid := node.global_transform * Vector3(0, -0.15 if n != "chest" and n != "hips" and n != "head" else 0.1, 0)
		sum += mid * pts[n]
		w += pts[n]
	return sum / w


## Part du poids sur le pied droit (0..1), par projection du centre de masse
## sur le segment qui joint les deux pieds.
func weight_on_right() -> float:
	var l := foot_contact("L").origin
	var r := foot_contact("R").origin
	var c := center_of_mass()
	var a := Vector2(l.x, l.z)
	var b := Vector2(r.x, r.z)
	var p := Vector2(c.x, c.z)
	var ab := b - a
	if ab.length_squared() < 1e-4:
		return 0.5
	return clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)


## Pied le plus haut au-dessus du sol (m) : > 0,05 = pied levé (équilibre sur une jambe).
func lifted_foot() -> String:
	var l := foot_contact("L").origin.y
	var r := foot_contact("R").origin.y
	if absf(l - r) < 0.05:
		return ""
	return "L" if l > r else "R"


# --- Construction -----------------------------------------------------------

func _build() -> void:
	var blocks := ghost or _skel == null  # la pratiquante remplace les blocs
	var hips := _pivot("hips", self, Vector3(0, hips_rest_y, 0))
	_belt_mat = _mat(Color("#f2f2f2"))
	_belt_mat2 = _mat(Color("#f2f2f2"))
	if blocks:
		_part(hips, _box(Vector3(0.30, 0.16, 0.18)), Vector3(0, -0.02, 0), COL_PANTS)
		for i in 2:  # deux bandes : une seule couleur, ou ceinture bicolore
			var belt := MeshInstance3D.new()
			belt.mesh = _box(Vector3(0.315, 0.025, 0.195))
			belt.position = Vector3(0, 0.0825 - 0.025 * i, 0)
			belt.material_override = _belt_mat if i == 0 else _belt_mat2
			belt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			hips.add_child(belt)

	var spine := _pivot("spine", hips, offsets.spine)
	var chest := _pivot("chest", spine, offsets.chest)
	var neck := _pivot("neck", chest, offsets.neck)
	var head := _pivot("head", neck, offsets.head)
	if blocks:
		_part(spine, _box(Vector3(0.27, 0.20, 0.16)), Vector3(0, 0.09, 0), COL_TOP)
		_part(chest, _box(Vector3(0.36, 0.22, 0.19)), Vector3(0, 0.09, 0), COL_TOP)
		_part(neck, _capsule(0.045, 0.10), Vector3(0, 0.04, 0), COL_SKIN)
		_part(head, _sphere(0.105), Vector3(0, 0.11, -0.01), COL_SKIN)
		_part(head, _box(Vector3(0.06, 0.02, 0.02)), Vector3(0, 0.12, -0.11), COL_SKIN.darkened(0.25))  # indique le regard

	for side in ["R", "L"]:
		var ua := _pivot("upper_arm." + side, chest, offsets["upper_arm." + side])
		var fa := _pivot("forearm." + side, ua, Vector3(0, -upper_arm, 0))
		var hand := _pivot("hand." + side, fa, Vector3(0, -forearm, 0))
		var th := _pivot("thigh." + side, hips, offsets["thigh." + side])
		var sh := _pivot("shin." + side, th, Vector3(0, -thigh, 0))
		var ft := _pivot("foot." + side, sh, Vector3(0, -shin, 0))
		if blocks:
			_part(ua, _capsule(0.052, upper_arm + 0.06), Vector3(0, -upper_arm / 2.0, 0), COL_TOP)
			_part(fa, _capsule(0.043, forearm + 0.04), Vector3(0, -forearm / 2.0, 0), COL_TOP)
			_part(hand, _box(Vector3(0.07, 0.10, 0.08)), Vector3(0, -grip_len, 0), COL_SKIN)
			_part(th, _capsule(0.075, thigh + 0.08), Vector3(0, -thigh / 2.0, 0), COL_PANTS)
			_part(sh, _capsule(0.058, shin + 0.04), Vector3(0, -shin / 2.0, 0), COL_PANTS)
			_part(ft, _box(Vector3(0.10, ankle_h, heel_z - toe_z)),
				Vector3(0, -ankle_h / 2.0, (toe_z + heel_z) / 2.0), COL_SKIN)

	# Mokgeom dans le poing droit, lame vers -Z (vers l'avant quand le bras pend).
	var sword := _pivot("sword", joints["hand.R"], Vector3(0, -grip_len, 0))
	_part(sword, _box(Vector3(0.032, 0.036, HILT_BACK + 0.05)), Vector3(0, 0, (HILT_BACK - 0.05) / 2.0), COL_HILT)
	var guard := _cylinder(0.05, 0.012)
	_part(sword, guard, Vector3(0, 0, -0.055), COL_HILT.lightened(0.2), Vector3(PI / 2.0, 0, 0))
	_part(sword, _box(Vector3(0.022, 0.034, BLADE_LEN)), Vector3(0, 0, -0.06 - BLADE_LEN / 2.0), COL_WOOD)
	_part(sword, _box(Vector3(0.018, 0.024, 0.06)), Vector3(0, -0.003, -0.06 - BLADE_LEN - 0.02), COL_WOOD.darkened(0.1))

	if _skin_root and not ghost:
		add_child(_skin_root)
		for mi: MeshInstance3D in _skin_root.find_children("*", "MeshInstance3D", true, false):
			if mi.name.begins_with("ceinture"):
				mi.material_override = _belt_material(mi)
	elif _skin_root:
		_skin_root.free()
		_skin_root = null
		_skel = null


# --- Pratiquante réaliste ----------------------------------------------------

## Charge le personnage et adopte ses mensurations (os au repos -> pivots).
func _load_skin() -> void:
	var info := {}
	var f := FileAccess.open(SKIN_DIR + skin + ".json", FileAccess.READ)
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		info = parsed if parsed is Dictionary else {}
	_skin_root = (load(SKIN_DIR + skin + ".glb") as PackedScene).instantiate()
	var found := _skin_root.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		_skin_root.free()
		_skin_root = null
		return
	_skel = found[0]
	# Repère du squelette -> repère du mannequin (racine du .glb à l'origine).
	var k := _skel.transform
	var n := _skel.get_parent()
	while n != null and n != _skin_root:
		if n is Node3D:
			k = (n as Node3D).transform * k
		n = n.get_parent()
	_to_skel = k.affine_inverse()

	var rest := {}  # pivot -> repos global de l'os, repère du mannequin
	for j in JOINTS:
		if j == "sword":
			continue
		var b := _skel.find_bone(j.replace(".", "_"))
		if b < 0:
			push_warning("Pratiquante %s : os %s absent" % [skin, j])
			_skin_root.free()
			_skin_root = null
			_skel = null
			return
		_bone[j] = b
		rest[j] = k * _skel.get_bone_global_rest(b)
	for j in _bone:
		var pb := _skel.get_bone_parent(_bone[j])
		_parent_joint[j] = ""
		for o in _bone:
			if _bone[o] == pb:
				_parent_joint[j] = o
	var p := func(j: String) -> Vector3: return (rest[j] as Transform3D).origin
	hips_rest_y = p.call("hips").y
	offsets = {
		"spine": p.call("spine") - p.call("hips"), "chest": p.call("chest") - p.call("spine"),
		"neck": p.call("neck") - p.call("chest"), "head": p.call("head") - p.call("neck"),
	}
	for side in ["R", "L"]:
		offsets["upper_arm." + side] = p.call("upper_arm." + side) - p.call("chest")
		offsets["thigh." + side] = p.call("thigh." + side) - p.call("hips")
	upper_arm = (p.call("forearm.R") - p.call("upper_arm.R")).length()
	forearm = (p.call("hand.R") - p.call("forearm.R")).length()
	thigh = (p.call("shin.R") - p.call("thigh.R")).length()
	shin = (p.call("foot.R") - p.call("shin.R")).length()
	ankle_h = p.call("foot.R").y
	grip_len = float(info.get("grip", GRIP))
	# Semelle : « pointe » et « talon » sont comptés vers l'avant depuis le bassin.
	toe_z = -float(info.get("pointe", 0.18)) - p.call("foot.R").z
	heel_z = -float(info.get("talon", -0.06)) - p.call("foot.R").z
	# Base de chaque os quand le pivot est au repos : membres redressés le long
	# du corps (le personnage est modélisé bras écartés), le reste tel quel.
	for j in _bone:
		var basis: Basis = (rest[j] as Transform3D).basis.orthonormalized()
		if j in LIMBS:
			var d := basis.y.normalized()  # l'axe Y d'un os suit sa longueur
			basis = Basis(Quaternion(d, Vector3.DOWN)) * basis
		_align[j] = basis
	# Cheveux, cils, sourcils : découpe alpha (pas de tri de transparence).
	for mi: MeshInstance3D in _skin_root.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			# Yeux : la coque de la cornée est transparente dans la texture.
			if m and (m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mi.name.begins_with("yeux")):
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.45
				m.cull_mode = BaseMaterial3D.CULL_DISABLED


const BELT_SHADER := """
shader_type spatial;
uniform vec4 top : source_color = vec4(1.0);
uniform vec4 bottom : source_color = vec4(1.0);
uniform float split = 1.0;
varying float h;
void vertex() { h = VERTEX.y; }
void fragment() {
	ALBEDO = (h >= split ? top : bottom).rgb;
	ROUGHNESS = 0.85;
}
"""


## Ceinture de la pratiquante : bande du haut / bande du bas, séparées à
## mi-hauteur de la ceinture ; la séparation suit le bassin (_sync_skin).
## Le nœud se partage, les pans prennent la couleur du bas.
func _belt_material(mi: MeshInstance3D) -> ShaderMaterial:
	if _belt_shader == null:
		var sh := Shader.new()
		sh.code = BELT_SHADER
		_belt_shader = ShaderMaterial.new()
		_belt_shader.shader = sh
		_belt_shader.set_shader_parameter("top", _belt_mat.albedo_color)
		_belt_shader.set_shader_parameter("bottom", _belt_mat2.albedo_color)
	if mi.name == "ceinture":
		# hauteur de la séparation au-dessus de l'os du bassin, au repos
		var box := mi.mesh.get_aabb()
		_belt_split = box.position.y + box.size.y / 2.0 - _skel.get_bone_global_rest(_bone["hips"]).origin.y
	return _belt_shader


## Recopie l'attitude des pivots sur les os du personnage.
func _sync_skin() -> void:
	if not is_inside_tree():
		return
	var inv := global_transform.affine_inverse()
	var glob := {}
	for j in _bone:
		var t: Transform3D = inv * (joints[j] as Node3D).global_transform
		glob[j] = _to_skel * Transform3D(t.basis.orthonormalized() * (_align[j] as Basis), t.origin)
	for j in _bone:
		var g: Transform3D = glob[j]
		var parent: String = _parent_joint[j]
		var local := g if parent == "" else (glob[parent] as Transform3D).affine_inverse() * g
		_skel.set_bone_pose_position(_bone[j], local.origin)
		_skel.set_bone_pose_rotation(_bone[j], local.basis.get_rotation_quaternion())
		_skel.set_bone_pose_scale(_bone[j], Vector3.ONE)
	if _belt_shader:  # la séparation des bandes suit le bassin
		_belt_shader.set_shader_parameter("split", (glob["hips"] as Transform3D).origin.y + _belt_split)


func _pivot(name: String, parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name.replace(".", "_")
	n.position = pos
	parent.add_child(n)
	joints[name] = n
	return n


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = _mat(color)
	if ghost:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if ghost:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(Color("#6fb6ff"), 0.33)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = false
	_materials.append(m)
	return m


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 3
	return c


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s


static func _cylinder(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 12
	return c


# --- Dérivés : IK du bras gauche et recalage au sol ---------------------------

func _solve_left_arm() -> void:
	var ua: Node3D = joints["upper_arm.L"]
	var fa: Node3D = joints["forearm.L"]
	var hand: Node3D = joints["hand.L"]
	fa.quaternion = Quaternion.IDENTITY
	hand.quaternion = Quaternion.IDENTITY
	var s := ua.global_position
	var target: Vector3 = joints.sword.global_transform * Vector3(0, 0, LEFT_GRIP_Z)
	var a := upper_arm
	var b := forearm + grip_len
	var to := target - s
	var d := to.length()
	left_reachable = d <= a + b + 0.01
	d = clampf(d, absf(a - b) + 0.01, a + b - 0.001)
	var dir := to.normalized()
	# Le coude part vers le bas et un peu vers l'extérieur (gauche = -X du buste).
	var body: Basis = joints.chest.global_transform.basis
	var pole := (body * Vector3(-0.35, -1.0, 0.25)).normalized()
	var n := (pole - dir * pole.dot(dir))
	n = n.normalized() if n.length() > 1e-4 else body.z
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var elbow := s + dir * (a * cos_a) + n * (a * sqrt(1.0 - cos_a * cos_a))
	_aim_down(ua, elbow - s, body * Vector3.FORWARD)
	_aim_down(fa, (s + dir * d) - elbow, body * Vector3.FORWARD)


## Oriente le pivot pour que son axe -Y pointe vers `dir`.
static func _aim_down(node: Node3D, dir: Vector3, forward_hint: Vector3) -> void:
	var y := -dir.normalized()
	var x := y.cross(forward_hint)
	if x.length() < 1e-4:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	var gt := node.global_transform
	gt.basis = Basis(x, y, z)
	node.global_transform = gt


## Pose les pieds au sol : le point de semelle le plus bas passe à y = 0.
func _ground() -> void:
	var hips: Node3D = joints.hips
	var lowest := INF
	for side in ["L", "R"]:
		var f: Node3D = joints["foot." + side]
		for p in [Vector3(0.045, -ankle_h, heel_z), Vector3(-0.045, -ankle_h, heel_z),
				Vector3(0.045, -ankle_h, toe_z), Vector3(-0.045, -ankle_h, toe_z)]:
			var g: Vector3 = f.global_transform * p
			# Coordonnées relatives au mannequin (indépendant de sa place dans la scène).
			lowest = minf(lowest, (global_transform.affine_inverse() * g).y)
	if is_finite(lowest):
		hips.position.y -= lowest
		if left_ik:
			_solve_left_arm()
