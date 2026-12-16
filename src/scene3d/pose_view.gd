class_name PoseView
extends SubViewportContainer
## Scène 3D d'une posture : dojang, mannequin, fantôme, repères, caméra orbitale.
## Contrôles : un doigt = orbite ; deux doigts = zoom (pincement) ;
## molette ou geste de pincement du pavé tactile = zoom ; vues prédéfinies.

signal transition_finished
## Coupes : étape `i` atteinte (index dans la suite d'étapes), puis fin de la suite.
signal step_reached(i: int)
signal sequence_finished

const BASE_DURATION := 1.0  # durée d'une transition à vitesse 1×
const TARGET := Vector3(0, 0.95, 0)
const VIEWS := {
	"face": Vector3(0, 10, 3.1),  # (lacet °, tangage °, distance m)
	"profil": Vector3(90, 10, 3.1),
	"dessus": Vector3(0, 82, 3.6),
	"trois_quarts": Vector3(35, 18, 3.1),
}
const LOOP_HOLD := 0.9  # pause en fin de coupe avant de rejouer (boucle)
const TRAIL_MAX := 160
const TRAIL_INNER := 0.55  # le ruban couvre la lame de 55 % de sa longueur à la pointe
const MIN_DIST := 1.6
const MAX_DIST := 6.0

var speed := 1.0
var guides_visible := true
var mannequin: Mannequin
var ghost: Mannequin

var _vp: SubViewport
var _cam: Camera3D
var _yaw := 35.0
var _pitch := 18.0
var _dist := 3.1
var _view_tween: Tween
var _touches := {}  # index -> position
var _pinch_start := 0.0
var _pinch_dist := 0.0

var _from := {}
var _to := {}
var _from_root := Vector2.ZERO
var _to_root := Vector2.ZERO
var _to_grip := "two_hands"
var _t := 1.0
var _dur := BASE_DURATION
var _easing := "smooth"  # smooth | in | out

# Suite d'étapes en cours (coupe animée).
var _seq: Array = []
var _seq_i := -1  # étape visée par le segment en cours
var _loop := false
var _hold := 0.0
var _trail_from := 1  # index de l'armé : la trace commence après lui
var _trail: MeshInstance3D
var _trail_pts: Array[PackedVector3Array] = []

var _guides: Node3D
var _foot_marks := {}
var _com_mark: MeshInstance3D
var _support_line: MeshInstance3D
var _blade_label: Label3D
var _stats: Label


func _init() -> void:
	stretch = true
	mouse_filter = MOUSE_FILTER_STOP
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(200, 260)

	_vp = SubViewport.new()
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_vp.own_world_3d = true
	add_child(_vp)

	_vp.add_child(Dojang.new())
	var look := str(Settings.get_value("combattant"))
	mannequin = Mannequin.new(false, look)
	_vp.add_child(mannequin)
	ghost = Mannequin.new(true, look)
	ghost.visible = false
	_vp.add_child(ghost)

	_cam = Camera3D.new()
	_cam.fov = 45
	_cam.near = 0.05
	_cam.far = 40
	_vp.add_child(_cam)

	_build_guides()
	_stats = UiKit.label("", 17, UiKit.TEXT)
	_stats.position = Vector2(12, 8)
	_stats.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_stats.add_theme_constant_override("shadow_offset_x", 1)
	_stats.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_stats)


func _ready() -> void:
	mannequin.set_belt_color(Color(ContentDB.grade(ContentDB.current_grade_id()).get("couleur_hex", "#ffffff")))
	Settings.changed.connect(_on_setting_changed)
	_update_camera()
	_update_guides()


# --- API ------------------------------------------------------------------

## Change d'apparence (Réglages → Combattant) en gardant la pose en cours.
func set_look(id: String) -> void:
	if id == mannequin.skin and id == ghost.skin:
		return
	var q := mannequin.get_quats()
	var hips := mannequin.joint("hips").position
	var grip := "two_hands" if mannequin.left_ik else "right_hand"
	var ghost_pose: Variant = null
	if ghost.visible:
		ghost_pose = Mannequin.quats_to_pose(ghost.get_quats(), "two_hands" if ghost.left_ik else "right_hand",
			Vector2(ghost.joint("hips").position.x, ghost.joint("hips").position.z))
	for old in [mannequin, ghost]:
		_vp.remove_child(old)
		old.queue_free()
	mannequin = Mannequin.new(false, id)
	_vp.add_child(mannequin)
	ghost = Mannequin.new(true, id)
	ghost.visible = false
	_vp.add_child(ghost)
	mannequin.set_belt_color(Color(ContentDB.grade(ContentDB.current_grade_id()).get("couleur_hex", "#ffffff")))
	mannequin.apply_quats(q, Vector2(hips.x, hips.z), grip)
	if ghost_pose != null:
		set_ghost_pose(ghost_pose)
	_update_guides()


func _on_setting_changed(key: String) -> void:
	if key == "combattant":
		set_look(str(Settings.get_value("combattant")))
	elif key == "current_grade":
		mannequin.set_belt_color(Color(ContentDB.grade(ContentDB.current_grade_id()).get("couleur_hex", "#ffffff")))

## Affiche une pose (Dictionary de postures.json, ou null = repos), avec transition.
func show_pose(pose: Variant, animate := true) -> void:
	stop_sequence()
	_clear_trail()  # la trace appartient à une coupe, pas à une posture
	_blend_to(pose, BASE_DURATION, "smooth", animate)


## Joue une coupe : `steps` = étapes de data/coupes.json ({nom, pose, duree, passage}).
## La première étape est rejointe en douceur, puis chaque étape dans sa durée.
## `loop` : rejoue indéfiniment (quiz). La trace de la lame est dessinée.
func play_sequence(steps: Array, loop := false) -> void:
	stop_sequence()
	if steps.is_empty():
		return
	_seq = steps
	_loop = loop
	_seq_i = 0
	_trail_from = steps.size()
	for i in range(1, steps.size()):
		if not bool(steps[i].get("passage", false)):
			_trail_from = i  # première étape visible après le départ (l'armé)
			break
	_clear_trail()
	_blend_to(steps[0].pose, 0.6, "smooth", true)


## Rejoint une étape d'une coupe (sans animer la suite).
func show_step(steps: Array, i: int) -> void:
	stop_sequence()
	_clear_trail()
	if i >= 0 and i < steps.size():
		_blend_to(steps[i].pose, 0.6, "smooth", true)


func stop_sequence() -> void:
	_seq = []
	_seq_i = -1
	_hold = 0.0


func is_playing() -> bool:
	return not _seq.is_empty()


func _blend_to(pose: Variant, duration: float, easing: String, animate: bool) -> void:
	_dur = maxf(duration, 0.01)
	_easing = easing
	var p: Dictionary = pose if pose is Dictionary else {}
	_from = mannequin.get_quats()
	_from_root = Vector2(mannequin.joint("hips").position.x, mannequin.joint("hips").position.z)
	_to = Mannequin.pose_to_quats(p)
	var root: Array = p.get("root", {}).get("pos", [0, 0, 0])
	_to_root = Vector2(float(root[0]), float(root[2]))
	_to_grip = str(p.get("grip", "two_hands" if not p.is_empty() else "right_hand"))
	_t = 0.0 if animate else 1.0
	_apply_blend(1.0 if not animate else 0.0)
	if not animate:
		transition_finished.emit()


## Pose instantanée à partir de rotations (éditeur de pose).
func show_quats(q: Dictionary, grip: String, root_xz := Vector2.ZERO) -> void:
	_clear_trail()
	_t = 1.0
	mannequin.apply_quats(q, root_xz, grip)
	_update_guides()


func set_ghost_pose(pose: Variant) -> void:
	if pose == null:
		ghost.visible = false
		return
	ghost.visible = true
	ghost.apply_pose(pose)


func set_guides(on: bool) -> void:
	guides_visible = on
	_guides.visible = on
	_stats.visible = on


func set_view(id: String, animate := true) -> void:
	var v: Vector3 = VIEWS.get(id, VIEWS.trois_quarts)
	if _view_tween:
		_view_tween.kill()
	if not animate or not is_inside_tree():
		_yaw = v.x
		_pitch = v.y
		_dist = v.z
		_update_camera()
		return
	# Chemin angulaire le plus court.
	var target_yaw := _yaw + wrapf(v.x - _yaw, -180.0, 180.0)
	_view_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_view_tween.tween_property(self, "_yaw", target_yaw, 0.6)
	_view_tween.tween_property(self, "_pitch", v.y, 0.6)
	_view_tween.tween_property(self, "_dist", v.z, 0.6)
	_view_tween.tween_method(func(_x): _update_camera(), 0.0, 1.0, 0.6)


func is_animating() -> bool:
	return _t < 1.0 or is_playing()


# --- Boucle -----------------------------------------------------------------

func _process(delta: float) -> void:
	if _hold > 0.0:
		_hold -= delta * speed
		if _hold <= 0.0:
			_hold = 0.0
			if is_playing():
				play_sequence(_seq, _loop)
		return
	if _t >= 1.0:
		return
	var nt := _t + delta * speed / _dur
	# Temps restant après la fin de l'étape : reporté sur la suivante, sinon une
	# coupe découpée en nombreux pas ralentit d'une fraction d'image par pas.
	var leftover := (nt - 1.0) * _dur / maxf(speed, 0.001) if nt > 1.0 else 0.0
	_t = minf(1.0, nt)
	_apply_blend(_ease_by(_t, _easing))
	if is_playing() and _seq_i > _trail_from:  # trace la coupe, pas la montée à l'armé
		_add_trail_point()
	if _t >= 1.0:
		transition_finished.emit()
		if is_playing():
			_next_step()
			if leftover > 0.0 and (_t < 1.0 or _hold > 0.0):
				_process(leftover)


func _next_step() -> void:
	step_reached.emit(_seq_i)
	var i := _seq_i + 1
	if i >= _seq.size():
		sequence_finished.emit()
		if _loop:
			_hold = LOOP_HOLD
		else:
			stop_sequence()
		return
	_seq_i = i
	# Un geste = étapes de passage encadrées par deux étapes visibles :
	# accélère au départ, vitesse continue entre passages, décélère à l'arrivée.
	var to_pass := bool(_seq[i].get("passage", false))
	var from_pass := bool(_seq[i - 1].get("passage", false))
	var easing := "smooth"
	if to_pass and from_pass:
		easing = "linear"
	elif to_pass:
		easing = "in"
	elif from_pass:
		easing = "out"
	_blend_to(_seq[i].pose, float(_seq[i].get("duree", BASE_DURATION)), easing, true)


func _apply_blend(k: float) -> void:
	var q := {}
	for n in Mannequin.JOINTS:
		var a: Quaternion = _from.get(n, Quaternion.IDENTITY)
		var b: Quaternion = _to.get(n, Quaternion.IDENTITY)
		q[n] = a.slerp(b, k)
	mannequin.apply_quats(q, _from_root.lerp(_to_root, k), _to_grip)
	_update_guides()


static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


static func _ease_by(x: float, mode: String) -> float:
	match mode:
		"in":
			return x * x
		"out":
			return 1.0 - (1.0 - x) * (1.0 - x)
		"linear":
			return x
	return _ease(x)


# --- Caméra -----------------------------------------------------------------

func _update_camera() -> void:
	if not is_instance_valid(_cam) or not _cam.is_inside_tree():
		return
	var y := deg_to_rad(_yaw)
	var p := deg_to_rad(clampf(_pitch, -10.0, 85.0))
	var offset := Vector3(sin(y) * cos(p), sin(p), -cos(y) * cos(p)) * _dist
	_cam.position = TARGET + offset
	_cam.look_at(TARGET, Vector3.UP if absf(_pitch) < 84.0 else Vector3(sin(y), 0, -cos(y)) * -1.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 2:
				_pinch_start = _touch_spread()
				_pinch_dist = _dist
		else:
			_touches.erase(event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_yaw += event.relative.x * 0.35
			_pitch = clampf(_pitch + event.relative.y * 0.25, -10.0, 85.0)
		elif _touches.size() == 2 and _pinch_start > 1.0:
			_dist = clampf(_pinch_dist * _pinch_start / maxf(_touch_spread(), 1.0), MIN_DIST, MAX_DIST)
		_update_camera()
		accept_event()
	elif event is InputEventMagnifyGesture:
		_dist = clampf(_dist / event.factor, MIN_DIST, MAX_DIST)
		_update_camera()
		accept_event()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = clampf(_dist * 0.9, MIN_DIST, MAX_DIST)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = clampf(_dist * 1.1, MIN_DIST, MAX_DIST)
		_update_camera()


func _touch_spread() -> float:
	var pts: Array = _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1]) if pts.size() >= 2 else 0.0


# --- Repères ----------------------------------------------------------------

func _build_guides() -> void:
	_guides = Node3D.new()
	_vp.add_child(_guides)
	for side in ["L", "R"]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.12, 0.004, 0.29)
		mi.mesh = b
		mi.material_override = _flat(Color("#d9a441", 0.75) if side == "R" else Color("#6fb6ff", 0.75))
		_guides.add_child(mi)
		_foot_marks[side] = mi
	_com_mark = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.05
	c.bottom_radius = 0.05
	c.height = 0.006
	c.radial_segments = 16
	_com_mark.mesh = c
	_com_mark.material_override = _flat(Color("#c8453a", 0.9))
	_guides.add_child(_com_mark)
	_support_line = MeshInstance3D.new()
	_support_line.mesh = ImmediateMesh.new()
	_support_line.material_override = _flat(Color(1, 1, 1, 0.6))
	_guides.add_child(_support_line)
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	var tm := _flat(Color("#e0a030", 0.62))
	tm.vertex_color_use_as_albedo = true
	_trail.material_override = tm
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guides.add_child(_trail)
	_blade_label = Label3D.new()
	_blade_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_blade_label.font_size = 40
	_blade_label.pixel_size = 0.0022
	_blade_label.outline_size = 10
	_blade_label.no_depth_test = true
	_blade_label.modulate = Color("#f0d28a")
	_guides.add_child(_blade_label)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _update_guides() -> void:
	if not is_inside_tree() or not guides_visible:
		return
	var contacts := {}
	for side in ["L", "R"]:
		var t := mannequin.foot_contact(side)
		contacts[side] = t.origin
		var mark: MeshInstance3D = _foot_marks[side]
		var fwd := -t.basis.z
		var yaw := atan2(-fwd.x, -fwd.z)
		mark.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(t.origin.x, 0.003, t.origin.z))
		mark.visible = t.origin.y < 0.05  # pied levé : pas d'empreinte
	var com := mannequin.center_of_mass()
	_com_mark.global_position = Vector3(com.x, 0.004, com.z)
	var im: ImmediateMesh = _support_line.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	im.surface_add_vertex(Vector3(contacts.L.x, 0.006, contacts.L.z))
	im.surface_add_vertex(Vector3(contacts.R.x, 0.006, contacts.R.z))
	im.surface_end()

	var elev := mannequin.blade_elevation()
	var mid := (mannequin.sword_tip() + mannequin.sword_base()) / 2.0
	_blade_label.global_position = mid + Vector3(0, 0.12, 0)
	_blade_label.text = "%+d°" % roundi(elev)

	var lifted := mannequin.lifted_foot()
	var weight_txt := ""
	if lifted != "":
		weight_txt = "Appui sur la jambe %s" % ("gauche" if lifted == "R" else "droite")
	else:
		var r := mannequin.weight_on_right()
		weight_txt = "Poids : droite %d %% · gauche %d %%" % [roundi(r * 100), roundi((1.0 - r) * 100)]
	var warn := "" if mannequin.left_reachable else "\nAttention : main gauche loin de la poignée"
	_stats.text = "Lame : %+d° / horizontale\n%s%s" % [roundi(elev), weight_txt, warn]


# --- Trace de la lame (coupes) ------------------------------------------------

func _clear_trail() -> void:
	_trail_pts.clear()
	if _trail:
		(_trail.mesh as ImmediateMesh).clear_surfaces()


## Ajoute la position actuelle de la lame au ruban (surface balayée).
func _add_trail_point() -> void:
	var tip := mannequin.sword_tip()
	var base := mannequin.sword_base()
	var inner := tip.lerp(base, TRAIL_INNER)
	if not _trail_pts.is_empty() and (_trail_pts[-1][0] as Vector3).distance_to(tip) < 0.015:
		return
	_trail_pts.append(PackedVector3Array([tip, inner]))
	if _trail_pts.size() > TRAIL_MAX:
		_trail_pts.remove_at(0)
	var im: ImmediateMesh = _trail.mesh
	im.clear_surfaces()
	if _trail_pts.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _trail_pts.size()
	for i in n:
		var a := 0.15 + 0.85 * float(i) / float(n - 1)  # plus marqué vers la fin du geste
		im.surface_set_color(Color(1, 1, 1, a))
		im.surface_add_vertex(_trail_pts[i][0])
		im.surface_set_color(Color(1, 1, 1, a * 0.35))
		im.surface_add_vertex(_trail_pts[i][1])
	im.surface_end()
