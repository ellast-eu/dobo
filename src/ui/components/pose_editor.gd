extends VBoxContainer
## Éditeur de pose (mode développeur) : calibrer les rotations des pivots du
## mannequin, voir le résultat en direct, puis exporter vers postures.json.
## Crans de 5° et 15° (repris du gizmo « Orienter » de Règles vitales) ;
## contrôles de cohérence affichés en direct.
##
## Export : JSON copié dans le presse-papiers ET ajouté à user://pose_export.json,
## au format attendu par tools/apply_poses.py.

signal closed

const EXPORT_PATH := "user://pose_export.json"
const AXES := [
	["X", "avant (+) / arrière (−)"],
	["Y", "rotation sur l'axe vertical"],
	["Z", "écart latéral"],
]

var app: App
var posture: Dictionary
var _quats := {}
var _original := {}
var _grip := "two_hands"
var _joint := "thigh.R"

var _joint_chips: HFlowContainer
var _axis_rows: Array = []  # [{slider, value}]
var _warnings: Label
var _updating := false


func _init(the_app: App, p: Dictionary) -> void:
	app = the_app
	posture = p
	add_theme_constant_override("separation", 10)
	size_flags_vertical = SIZE_EXPAND_FILL
	var pose: Dictionary = p.pose if p.pose is Dictionary else {}
	_quats = Mannequin.pose_to_quats(pose)
	_original = _quats.duplicate()
	_grip = str(pose.get("grip", "two_hands"))


func _ready() -> void:
	var head := UiKit.hbox(10)
	head.add_child(UiKit.label("Éditeur · %s" % posture.roman, 26, UiKit.TEXT, true))
	head.add_child(UiKit.spacer())
	var close := UiKit.button("Fermer", 18, 56)
	close.custom_minimum_size.x = 110
	close.pressed.connect(func(): closed.emit())
	head.add_child(close)
	add_child(head)

	var content := UiKit.vbox(12)
	add_child(UiKit.scroller(content))

	content.add_child(UiKit.label("Prise", 18, UiKit.MUTED))
	content.add_child(DrillKit.chip_row([["two_hands", "Deux mains (main gauche auto)"], ["right_hand", "Main droite seule"]], _grip, func(v):
		_grip = v
		_rebuild_joint_chips()
		_refresh()))

	content.add_child(UiKit.label("Pivot", 18, UiKit.MUTED))
	_joint_chips = UiKit.flow(8)
	content.add_child(_joint_chips)
	_rebuild_joint_chips()

	for i in AXES.size():
		content.add_child(_axis_row(i))

	var tools := UiKit.flow(8)
	var reset_joint := UiKit.button("Pivot au repos", 18, 56)
	reset_joint.pressed.connect(func():
		_quats.erase(_joint)
		_refresh())
	tools.add_child(reset_joint)
	var undo := UiKit.button("Annuler tout", 18, 56)
	undo.pressed.connect(func():
		_quats = _original.duplicate()
		_refresh())
	tools.add_child(undo)
	var copy_from := OptionButton.new()
	copy_from.custom_minimum_size.y = 56
	copy_from.fit_to_longest_item = false
	copy_from.clip_text = true
	copy_from.add_item("Partir de…")
	for p in ContentDB.postures:
		if p.pose != null and p.id != posture.id:
			copy_from.add_item(p.roman)
			copy_from.set_item_metadata(copy_from.item_count - 1, p.id)
	copy_from.item_selected.connect(func(i):
		if i == 0:
			return
		var src := ContentDB.posture(copy_from.get_item_metadata(i))
		_quats = Mannequin.pose_to_quats(src.pose)
		_grip = str(src.pose.get("grip", "two_hands"))
		copy_from.select(0)
		_refresh())
	tools.add_child(copy_from)
	content.add_child(tools)

	_warnings = UiKit.label("", 18, UiKit.WARN, false, true)
	content.add_child(_warnings)

	var export := UiKit.button("Exporter la pose", 22, 72)
	export.pressed.connect(_export)
	add_child(export)

	app.pose_view.set_ghost_pose(posture.pose)  # fantôme = pose de départ
	_refresh()


func _rebuild_joint_chips() -> void:
	UiKit.clear(_joint_chips)
	var g := ButtonGroup.new()
	for n in Mannequin.JOINTS:
		if _grip == "two_hands" and n in ["upper_arm.L", "forearm.L", "hand.L"]:
			continue
		var c := UiKit.chip(Mannequin.JOINT_LABELS[n], g)
		c.custom_minimum_size = Vector2(0, 52)
		c.add_theme_font_size_override("font_size", 17)
		c.button_pressed = n == _joint
		c.pressed.connect(func():
			_joint = n
			_sync_sliders())
		_joint_chips.add_child(c)


func _axis_row(i: int) -> Control:
	var v := UiKit.vbox(4)
	var top := UiKit.hbox(8)
	top.add_child(UiKit.label("%s · %s" % AXES[i], 17, UiKit.MUTED))
	top.add_child(UiKit.spacer())
	var value := UiKit.label("0°", 20, UiKit.GOLD, true)
	top.add_child(value)
	v.add_child(top)
	var row := UiKit.hbox(6)
	for step in [-15, -5]:
		row.add_child(_step_button(i, step))
	var s := HSlider.new()
	s.min_value = -180
	s.max_value = 180
	s.step = 1
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	s.custom_minimum_size.y = 44
	s.value_changed.connect(func(x):
		if _updating:
			return
		_set_axis(i, x))
	row.add_child(s)
	for step in [5, 15]:
		row.add_child(_step_button(i, step))
	v.add_child(row)
	_axis_rows.append({"slider": s, "value": value})
	return v


func _step_button(i: int, step: int) -> Button:
	var b := UiKit.button("%+d" % step, 17, 52)
	b.custom_minimum_size.x = 58
	b.pressed.connect(func():
		var s: HSlider = _axis_rows[i].slider
		s.value = clampf(s.value + step, -180, 180))
	return b


func _euler(n: String) -> Vector3:
	var q: Quaternion = _quats.get(n, Quaternion.IDENTITY)
	var e := q.get_euler()
	return Vector3(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z))


func _set_axis(i: int, deg: float) -> void:
	var e := _euler(_joint)
	e[i] = deg
	_quats[_joint] = Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))
	_refresh(false)


func _sync_sliders() -> void:
	_updating = true
	var e := _euler(_joint)
	for i in 3:
		_axis_rows[i].slider.value = roundi(e[i])
		_axis_rows[i].value.text = "%+d°" % roundi(e[i])
	_updating = false


func _refresh(sync := true) -> void:
	var q := _quats.duplicate()
	if not q.has("sword"):
		q["sword"] = Quaternion.IDENTITY
	app.pose_view.show_quats(q, _grip)
	if sync:
		_sync_sliders()
	else:
		var e := _euler(_joint)
		for i in 3:
			_axis_rows[i].value.text = "%+d°" % roundi(e[i])
	_check()


## Contrôles de cohérence (comme la validation ⚠ de Règles vitales).
func _check() -> void:
	var m := app.pose_view.mannequin
	var w := []
	if not m.left_reachable:
		w.append("Main gauche trop loin de la poignée : rapprocher la main droite du buste.")
	var lifted := m.lifted_foot()
	if lifted != "":
		w.append("Pied %s décollé du sol : voulu (équilibre sur une jambe) ?" % ("gauche" if lifted == "L" else "droit"))
	else:
		var r := m.weight_on_right()
		if r <= 0.02 or r >= 0.98:
			w.append("Centre de gravité hors des appuis : la posture tomberait.")
	if m.sword_tip().y < 0.02:
		w.append("Pointe du sabre sous le parquet.")
	_warnings.text = "\n".join(w) if not w.is_empty() else "Aucune incohérence détectée."
	_warnings.add_theme_color_override("font_color", UiKit.WARN if not w.is_empty() else UiKit.OK)


func _export() -> void:
	var pose := Mannequin.quats_to_pose(_quats, _grip)
	var date := Time.get_date_string_from_system()
	var entry := {"pose": pose, "pose_source": "Calibrée dans l'éditeur de pose le %s : à faire valider en cours." % date}
	var all := {}
	if FileAccess.file_exists(EXPORT_PATH):
		var old = JSON.parse_string(FileAccess.get_file_as_string(EXPORT_PATH))
		if typeof(old) == TYPE_DICTIONARY:
			all = old
	all[posture.id] = entry
	var f := FileAccess.open(EXPORT_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(all, "\t"))
		f.close()
	DisplayServer.clipboard_set(JSON.stringify({posture.id: entry}, "\t"))
	# Visible tout de suite dans l'appli (pour cette session).
	posture.pose = pose
	app.toast("Pose copiée dans le presse-papiers et ajoutée à %s. Sur l'ordinateur : python3 tools/apply_poses.py <fichier>." % ProjectSettings.globalize_path(EXPORT_PATH), 8.0)
