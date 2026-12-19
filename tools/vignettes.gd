extends SceneTree
## Vignettes du choix « Combattant 3D » (Réglages) : un portrait par apparence,
## rendu avec le moteur de l'appli, écrit dans assets/pratiquantes/vignette_<id>.png.
##
## Usage : godot --path . --rendering-driver opengl3 -s tools/vignettes.gd
##         (affichage requis : xvfb-run sur un serveur)

const SIZE := 256


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var MQ = load("res://src/scene3d/mannequin.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#2a2420")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d8cbb8")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.3
	key.rotation_degrees = Vector3(-30, 150, 0)
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.4
	fill.rotation_degrees = Vector3(-10, -140, 0)
	vp.add_child(fill)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	for id in MQ.SKINS:
		var m = MQ.new(false, id)
		vp.add_child(m)
		await process_frame
		var head: Vector3 = m.joint("head").global_position + Vector3(0, 0.06, 0)
		cam.look_at_from_position(head + Vector3(0.38, 0.0, -1.1), head - Vector3(0, 0.16, 0))
		for i in 6:
			await process_frame
		var img := vp.get_texture().get_image()
		img.save_png("res://assets/pratiquantes/vignette_%s.png" % id)
		print("vignette : ", id)
		vp.remove_child(m)
		m.free()
	quit()
