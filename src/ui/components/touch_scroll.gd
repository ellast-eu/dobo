class_name TouchScroll
extends ScrollContainer
## Défilement vertical au doigt, y compris en partant d'un bouton.
##
## Par défaut dans Godot, un bouton capte le toucher : on ne peut faire défiler
## une liste de boutons qu'avec l'ascenseur. Ici le geste est intercepté avant
## les boutons (_input) :
## - tant que le doigt bouge de moins de DRAG_THRESHOLD, rien ne change :
##   un simple toucher reste un clic ;
## - au-delà, et si le geste est plutôt vertical, la liste suit le doigt,
##   l'appui en cours sur le bouton est annulé (pas de clic au relâcher),
##   puis la liste continue sur sa lancée (inertie).
## Les gestes horizontaux (curseurs) ne sont pas interceptés.

const DRAG_THRESHOLD := 14.0  # px avant de considérer un glisser
const FRICTION := 5.0  # décélération de l'inertie (par seconde)
const MIN_FLING := 40.0  # px/s en dessous desquels l'inertie s'arrête
const MAX_FLING := 3500.0  # px/s : plafond, pour qu'un geste brusque ne parte pas trop loin
const OFFSCREEN := Vector2(-100000, -100000)

var _touch := -1  # index du doigt suivi
var _start := Vector2.ZERO
var _dragging := false
var _velocity := 0.0
var _last_time := 0


func _init() -> void:
	# Désactive le glisser natif (il ne marche que hors des boutons) : on le remplace.
	scroll_deadzone = 100000


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _touch == -1 and get_global_rect().has_point(event.position):
				_touch = event.index
				_start = event.position
				_dragging = false
				_velocity = 0.0
		elif event.index == _touch:
			_touch = -1
			if _dragging:
				_dragging = false
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _touch:
		if not _dragging:
			var d: Vector2 = event.position - _start
			if d.length() < DRAG_THRESHOLD or absf(d.y) < absf(d.x):
				return
			_dragging = true
			_cancel_pending_press()
		_scroll_by(-event.relative.y)
		var now := Time.get_ticks_msec()
		var dt := maxf((now - _last_time) / 1000.0, 0.008)
		_velocity = clampf(lerpf(_velocity, -event.relative.y / dt, 0.5), -MAX_FLING, MAX_FLING)
		_last_time = now
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging and event.position != OFFSCREEN:
		# Mouvements souris émulés depuis le toucher : ne pas les laisser aux boutons.
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# Inertie : seulement doigt levé, après un glisser.
	if _touch != -1 or absf(_velocity) < MIN_FLING:
		return
	_scroll_by(_velocity * delta)
	_velocity *= exp(-FRICTION * delta)


func _scroll_by(dy: float) -> void:
	var bar := get_v_scroll_bar()
	var before := scroll_vertical
	scroll_vertical = clampi(roundi(scroll_vertical + dy), 0, maxi(0, roundi(bar.max_value - bar.page)))
	if scroll_vertical == before and absf(dy) > 0.0:
		_velocity = 0.0  # butée atteinte


## Le bouton touché a reçu l'appui : on simule un déplacement du pointeur hors
## de lui, pour qu'au relâcher il ne déclenche pas de clic.
func _cancel_pending_press() -> void:
	var m := InputEventMouseMotion.new()
	m.position = OFFSCREEN
	m.global_position = OFFSCREEN
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(m)
