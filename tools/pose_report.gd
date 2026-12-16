extends SceneTree
## Rapport de calibration : mesure chaque posture de data/postures.json.
## Usage : godot --headless --path . -s tools/pose_report.gd
## Avec affichage (xvfb-run) et un dossier en argument, enregistre aussi une
## capture face + profil par posture :  … -s tools/pose_report.gd -- dossier/

var _out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var db = root.get_node("ContentDB")
	var PV = load("res://src/scene3d/pose_view.gd")
	var view = PV.new()
	if _out != "":
		view.size = Vector2(900, 900)
		root.size = Vector2i(1800, 900)
	root.add_child(view)
	await process_frame
	for p in db.postures:
		if p.pose == null:
			print("%-12s  (pose non calibrée)" % p.id)
			continue
		view.show_pose(p.pose, false)
		var m = view.mannequin
		var hr: Vector3 = m.joint("hand.R").global_position
		var tip: Vector3 = m.sword_tip()
		var base: Vector3 = m.sword_base()
		var d := (tip - base).normalized()
		var yaw := rad_to_deg(atan2(d.x, -d.z))
		var lifted: String = m.lifted_foot()
		print("%-12s lame %+4d° cap %+4d°  pointe y=%.2f  main D (%.2f, %.2f, %.2f)  main G %s  poids D %3d %%%s  bassin y=%.2f" % [
			p.id, roundi(m.blade_elevation()), roundi(yaw), tip.y, hr.x, hr.y, hr.z,
			"ok" if m.left_reachable else "TROP LOIN",
			roundi(m.weight_on_right() * 100), ("  (pied %s levé)" % lifted) if lifted != "" else "",
			m.joint("hips").position.y])
		if _out != "":
			for v in ["trois_quarts", "profil"]:
				view.set_view(v, false)
				for i in 3:
					await process_frame
				root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, p.id, v])
	quit()
