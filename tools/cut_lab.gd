extends SceneTree
## Calage des coupes : construit les poses de chaque étape à partir de cibles
## (tools/coupes_cibles.json : position du poing droit, direction de la lame),
## par cinématique inverse, et écrit le résultat au format de data/coupes.json.
##
## Entre deux étapes, des pas intermédiaires (« passage ») sont recalculés par
## cinématique inverse : la lame suit l'arc voulu au lieu que chaque articulation
## tourne par son plus court chemin (qui peut faire traverser le corps au sabre).
##
## Usage : godot --headless --path . -s tools/cut_lab.gd -- sortie.json

var _out_json := ""
var _out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out_json = args[0] if args.size() > 0 else "user://coupes_poses.json"
	if args.size() > 1:
		_out_dir = args[1]
		DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()


func _run() -> void:
	var db = root.get_node("ContentDB")
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/coupes_cibles.json"))
	var PV = load("res://src/scene3d/pose_view.gd")
	var MQ = load("res://src/scene3d/mannequin.gd")
	var view = PV.new()
	if _out_dir != "":
		view.size = Vector2(700, 800)
		root.size = Vector2i(700, 800)
	root.add_child(view)
	await process_frame
	var m = view.mannequin
	_mq = MQ
	_m = m
	var result := {}
	for cid in spec.coupes:
		# Posture de base de la coupe (jambes) : celle du fichier, ou la sienne.
		_base_pose = db.posture(str(spec.coupes[cid].get("base", spec.base))).pose
		_root = Vector2.ZERO
		# 1) Cible de chaque étape : poing, lame, tranchant, buste, déplacement.
		var keys := []
		for st in spec.coupes[cid].etapes:
			var k := {"spec": st}
			if st.has("racine"):  # pas en avant / en arrière : [x, z] du bassin (avant = -z)
				_root = Vector2(float(st.racine[0]), float(st.racine[1]))
			k.root = _root
			if st.has("posture"):
				k.pose = db.posture(st.posture).pose.duplicate(true)
				if _root != Vector2.ZERO:
					k.pose["root"] = {"pos": [_root.x, 0, _root.y]}
				m.apply_pose(k.pose)
				var sw: Node3D = m.joint("sword")
				k.hand = sw.global_position
				k.dir = (m.sword_tip() - m.sword_base()).normalized()
				k.edge = -sw.global_transform.basis.y.normalized()
				k.bones = _quats(k.pose.get("bones", {}), ["chest", "spine"])
			else:
				k.bones = _quats(st.get("bones", {}), ["chest", "spine"])
				_apply_base(k.bones, _root)
				k.hand = _ref(m, str(st.ref)) + _v(st.main)
				k.dir = _v(st.lame).normalized()
				k.edge = _v(st.get("tranchant", [0, -1, 0])).normalized()
			keys.append(k)
		# 2) Étapes finales, avec pas intermédiaires (≤ 15° de lame, ≤ 8 cm de poing).
		var steps := []
		for i in keys.size():
			var k: Dictionary = keys[i]
			if i == 0:
				steps.append({"nom": k.spec.nom, "pose": k.pose})
				continue
			var p: Dictionary = keys[i - 1]
			var angle := rad_to_deg((p.dir as Vector3).angle_to(k.dir))
			if angle > 175.0:
				push_error("%s : trajet de %d° vers « %s », ajouter une étape de passage" % [cid, roundi(angle), k.spec.nom])
			var n := maxi(1, maxi(ceili(angle / 15.0), ceili((p.hand as Vector3).distance_to(k.hand) / 0.08)))
			var dur := float(k.spec.get("duree", 0.5)) / n
			for j in range(1, n + 1):
				var t := float(j) / n
				var pose: Dictionary
				if j == n and k.has("pose"):
					pose = k.pose
				else:
					var bones := {}
					for b in ["chest", "spine"]:
						var qa: Quaternion = p.bones.get(b, Quaternion.IDENTITY)
						var qb: Quaternion = k.bones.get(b, Quaternion.IDENTITY)
						bones[b] = qa.slerp(qb, t)
					var root: Vector2 = (p.root as Vector2).lerp(k.root, t)
					pose = _solve((p.hand as Vector3).lerp(k.hand, t), _slerp_dir(p.dir, k.dir, t), _slerp_dir(p.edge, k.edge, t), bones, root)
				var entry := {"nom": k.spec.nom, "pose": pose, "duree": snappedf(dur, 0.001)}
				if j < n or bool(k.spec.get("passage", false)):
					entry.passage = true
				steps.append(entry)
		for st in steps:
			if bool(st.get("passage", false)):
				continue
			m.apply_pose(st.pose)
			print("%-16s %-8s lame %+4d°  pointe (%.2f, %.2f, %.2f)  main G %s" % [
				cid, st.nom, roundi(m.blade_elevation()), m.sword_tip().x, m.sword_tip().y, m.sword_tip().z,
				"ok" if m.left_reachable else "TROP LOIN"])
		print("%-16s %d étapes au total" % [cid, steps.size()])
		result[cid] = steps
	var f := FileAccess.open(_out_json, FileAccess.WRITE)
	f.store_string(JSON.stringify(result, "  "))
	f.close()
	print("écrit : ", _out_json)
	quit()


var _mq
var _m
var _base_pose: Dictionary
var _root := Vector2.ZERO


func _quats(bones: Dictionary, only: Array) -> Dictionary:
	var q := {}
	for b in bones:
		if b in only:
			var e: Array = bones[b]
			q[b] = Quaternion.from_euler(Vector3(deg_to_rad(e[0]), deg_to_rad(e[1]), deg_to_rad(e[2])))
	return q


## Jambes de la posture de base + buste donné, bassin déplacé de `root`.
func _apply_base(bones: Dictionary, root := Vector2.ZERO) -> void:
	_m.apply_pose(_base_pose)
	var q: Dictionary = _m.get_quats()
	for b in bones:
		q[b] = bones[b]
	_m.apply_quats(q, root, "two_hands")


func _solve(hand: Vector3, dir: Vector3, edge: Vector3, bones: Dictionary, root := Vector2.ZERO) -> Dictionary:
	_apply_base(bones, root)
	_m.aim_sword(hand, dir, edge)
	return _mq.quats_to_pose(_m.get_quats(), "two_hands", root)


static func _slerp_dir(a: Vector3, b: Vector3, t: float) -> Vector3:
	var ang := a.angle_to(b)
	if ang < 0.01:
		return a
	if ang > deg_to_rad(178.0):
		return a.lerp(b, t).normalized()
	return a.slerp(b, t).normalized()


func _ref(m, name: String) -> Vector3:
	match name:
		"tete":
			return m.joint("head").global_position
		"epaule":
			return m.joint("upper_arm.R").global_position * Vector3(0, 1, 1)
		_:
			return m.joint("hips").global_position * Vector3(0, 1, 1)


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
