class_name Dojang
extends Node3D
## Dojang stylisé : parquet, murs, bannière générique (aucun logo de fédération),
## éclairage. Textures générées en code : aucun fichier image à embarquer.

const FLOOR_SIZE := 9.0
const WALL_Z := 3.2


func _ready() -> void:
	_floor()
	_walls()
	_banner()
	_lights()


func _floor() -> void:
	var mi := MeshInstance3D.new()
	var m := PlaneMesh.new()
	m.size = Vector2(FLOOR_SIZE, FLOOR_SIZE)
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(_parquet_image())
	mat.uv1_scale = Vector3(4, 4, 1)
	mat.roughness = 0.7
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mi.material_override = mat
	add_child(mi)


## Lames de parquet décalées, teintes légèrement variées (graine fixe).
static func _parquet_image() -> Image:
	var w := 256
	var img := Image.create(w, w, true, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var plank_h := 32
	var base := Color("#5e432b")
	for row in w / plank_h:
		var offset := rng.randi_range(0, w)
		var x := -offset
		while x < w:
			var plank_w := rng.randi_range(90, 170)
			var tint := base.lightened(rng.randf_range(-0.08, 0.10))
			for px in range(maxi(x, 0), mini(x + plank_w, w)):
				for py in range(row * plank_h, (row + 1) * plank_h):
					var grain := 0.03 * sin(px * 0.21 + py * 1.7 + row)
					var c := tint.lightened(grain)
					if py == row * plank_h or px == x or px == x + plank_w - 1:
						c = tint.darkened(0.35)
					img.set_pixel(px, py, c)
			x += plank_w
	img.generate_mipmaps()
	return img


func _walls() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#8f8574")
	mat.roughness = 1.0
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color("#5a3e27")
	for spec in [
		[Vector3(0, 1.6, WALL_Z), Vector3(FLOOR_SIZE, 3.2, 0.1)],  # fond
		[Vector3(-FLOOR_SIZE / 2.0, 1.6, 0), Vector3(0.1, 3.2, FLOOR_SIZE)],  # gauche
	]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = spec[1]
		mi.mesh = b
		mi.position = spec[0]
		mi.material_override = mat
		add_child(mi)
	# Plinthe en bois le long du mur du fond.
	var p := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(FLOOR_SIZE, 0.14, 0.04)
	p.mesh = pb
	p.position = Vector3(0, 0.07, WALL_Z - 0.07)
	p.material_override = trim
	add_child(p)


## Bannière générique (aucun logo de fédération) : papier clair, liseré,
## trait de pinceau vertical et sceau rouge abstrait en bas.
func _banner() -> void:
	var w := 160
	var h := 320
	var img := UiKit.hanji_image(w, 5, Color("#e9dfc8"))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(w, h, Image.INTERPOLATE_NEAREST)
	var navy := Color("#1d2433")
	for y in h:
		for x in w:
			if x < 6 or x >= w - 6 or y < 6 or y >= h - 6:
				img.set_pixel(x, y, navy)
	# Trait de pinceau, tourné à la verticale, en encre.
	var stroke := UiKit.brush_stroke_image(220, 60, 23)
	stroke.rotate_90(CLOCKWISE)
	var ink := Color("#14110e")
	for y in stroke.get_height():
		for x in stroke.get_width():
			var a := stroke.get_pixel(x, y).a
			if a > 0.0:
				var px := x + (w - stroke.get_width()) / 2
				var py := y + 30
				if px >= 0 and px < w and py < h:
					img.set_pixel(px, py, img.get_pixel(px, py).lerp(ink, a))
	# Sceau rouge (carré, motif abstrait).
	var red := Color("#b8322a")
	for y in range(h - 70, h - 30):
		for x in range(w / 2 - 20, w / 2 + 20):
			var inner := (x - (w / 2 - 20)) % 13 == 6 or (y - (h - 70)) % 13 == 6
			img.set_pixel(x, y, Color("#f1e3cc") if inner and x > w / 2 - 16 and x < w / 2 + 16 and y > h - 66 and y < h - 34 else red)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 1.8)
	mi.mesh = q
	mi.position = Vector3(0, 1.75, WALL_Z - 0.06)
	mi.rotation = Vector3(0, PI, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 1.0
	mi.material_override = mat
	add_child(mi)
	_rack()


## Râtelier mural avec deux mokgeom posés à l'horizontale.
func _rack() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#4a3220")
	var blade := StandardMaterial3D.new()
	blade.albedo_color = Color("#9a6b3f")
	var hilt := StandardMaterial3D.new()
	hilt.albedo_color = Color("#2a1e17")
	var x0 := -2.2
	for dx in [-0.45, 0.45]:
		_box_at(Vector3(0.06, 0.62, 0.08), Vector3(x0 + dx, 1.42, WALL_Z - 0.09), wood)
	for i in 2:
		var y := 1.25 + i * 0.26
		_box_at(Vector3(0.82, 0.026, 0.03), Vector3(x0 + 0.08, y, WALL_Z - 0.17), blade)
		_box_at(Vector3(0.26, 0.034, 0.036), Vector3(x0 - 0.45, y, WALL_Z - 0.17), hilt)


func _box_at(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	add_child(mi)


func _lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 8.0
	add_child(sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-1.5, 2.4, -2.0)
	fill.light_energy = 0.6
	fill.omni_range = 7.0
	add_child(fill)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#0f0d0b")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#8c8f99")
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
