extends SceneTree
## Captures d'écran de chaque écran (pour la doc et la vérification visuelle).
## Nécessite un affichage (ex. xvfb-run) :
##   xvfb-run -s "-screen 0 1920x1200x24" godot --path . --resolution 1920x1200 -s tools/screenshots.gd -- docs/screenshots
## Ajouter « portrait » après le dossier pour une capture 1200x1920.

var _out := "user://screenshots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	_shoot.call_deferred(main, args.has("portrait"), args.has("pratiquantes"))


func _shoot(app: Control, portrait: bool, only_looks := false) -> void:
	# Chargés à l'exécution : dépendent des autoloads.
	var Items = load("res://src/ui/items.gd")
	var db = root.get_node("ContentDB")
	var suffix := "_portrait" if portrait else ""
	if only_looks:
		await _shoot_looks(app, db, suffix, true)
		quit()
		return
	for id in ["home", "vocab", "numbers", "grades"]:
		app.show_screen(id)
		await _frames(4)
		if id == "vocab":
			app.show_detail(Items.from_vocab(db.vocab_item("cmd_charyeot")))
		if id == "numbers":
			app.show_detail(Items.from_number(db.number(3)))
		await _frames(4)
		_save("%s%s" % [id, suffix])
	# Onglet Réviser : chaque mode, réglage puis un exercice en cours.
	app.train_mode = "cards"
	app.show_screen("train")
	await _frames(3)
	var train = app._screen
	_save("cards" + suffix)
	var screen = train.current
	screen._today = load("res://src/srs/sm2.gd").today()
	screen._begin(screen._build(), true)
	await _frames(3)
	_save("card_front" + suffix)
	screen._reveal()
	await _frames(4)
	_save("card_back" + suffix)

	train.show_mode("quiz")
	await _frames(3)
	_save("quiz_setup" + suffix)
	var quiz = train.current
	quiz._begin(load("res://src/quiz/quiz_factory.gd").build_quiz(quiz._pool, "ko2fr", 10, quiz._rng, 0))
	await _frames(3)
	_save("quiz_question" + suffix)
	quiz._on_chosen((quiz._questions[0].answer + 1) % 4)
	await _frames(4)
	_save("quiz_answer" + suffix)

	train.show_mode("listen")
	await _frames(3)
	var listen = train.current
	listen._content = "vocab"
	listen._begin()
	await _frames(3)
	_save("listen_recall" + suffix)
	listen._on_chosen((listen._q.answer + 1) % 4)
	await _frames(3)
	_save("listen_answer" + suffix)

	train.show_mode("count")
	await _frames(3)
	_save("count_setup" + suffix)
	var count = train.current
	count._dir = "read"
	count._begin()
	await _frames(6)
	_save("count_read" + suffix)
	count._finish()
	count._dir = "hear"
	count._begin()
	await _frames(6)
	_save("count_hear" + suffix)
	count._running = false

	# Postures : posture choisie (transition rapide), fantôme, éditeur.
	app.show_screen("postures")
	await _frames(3)
	var post = app._screen
	app.pose_view.speed = 100.0
	post.select(db.posture("daedo_se"))
	await _frames(6)
	_save("postures" + suffix)
	app.show_fiche(true)
	await _frames(4)
	_save("postures_fiche" + suffix)
	app.show_fiche(false)
	await _frames(2)
	post._ghost_opt.select(2)
	post._on_ghost(2)
	app.pose_view.set_view("profil", false)
	await _frames(4)
	_save("postures_ghost" + suffix)
	app.pose_view.set_view("trois_quarts", false)
	post._open_editor()
	await _frames(6)
	_save("pose_editor" + suffix)

	# Coupes : mouvement joué jusqu'au bout, trace de la lame visible.
	app.show_screen("postures")
	await _frames(3)
	post = app._screen
	app.pose_view.speed = 1.0
	post._kind = "begi"
	post._show_list()
	for cut in [["jeongmyeon_begi", "profil", "coupes"], ["saseon_begi", "face", "coupes_saseon"]]:
		post.select_cut(db.cut(cut[0]))
		app.pose_view.set_view(cut[1], false)
		for i in 240:
			app.pose_view._process(1.0 / 60.0)
		await _frames(4)
		_save(cut[2] + suffix)
	app.pose_view.set_view("trois_quarts", false)

	await _shoot_looks(app, db, suffix, false)
	app.show_screen("postures")
	await _frames(3)
	post = app._screen

	# Manuels de 1790 : postures (fiche d'une gravure), séquence, schéma d'ensemble.
	post._kind = "manuels"
	post._manual_view = "postures"
	post._show_list()
	var form: Dictionary = db.manual_form("ssangsudo")
	app.show_detail(load("res://src/ui/items.gd").from_manual_posture(form, form.postures[4]))
	await _frames(4)
	_save("manuels" + suffix)
	post._manual_view = "sequence"
	post._show_list()
	app.show_detail(load("res://src/ui/items.gd").from_manual_step(form, form.sequence[10]))
	await _frames(4)
	_save("manuels_sequence" + suffix)
	post._manual_view = "postures"
	post._show_list()
	await _frames(4)
	_save("manuels_schema" + suffix)
	post._kind = "se"
	post._show_list()

	# Quiz « quelle posture ? »
	app.train_mode = "quiz"
	app.show_screen("train")
	await _frames(3)
	var tq = app._screen.current
	tq._content = "postures"
	tq._show_setup()
	tq._begin(load("res://src/quiz/quiz_factory.gd").build_quiz(tq._pool, "pose2name", 10, tq._rng, 0))
	await _frames(8)
	_save("quiz_posture" + suffix)
	tq._content = "coupes"
	tq._show_setup()
	tq._begin(load("res://src/quiz/quiz_factory.gd").build_quiz(tq._pool, "cut2name", 10, tq._rng, 0))
	for i in 150:
		app.pose_view._process(1.0 / 60.0)
	await _frames(4)
	_save("quiz_coupe" + suffix)
	tq._content = "manuels"
	tq._show_setup()
	tq._begin(load("res://src/quiz/quiz_factory.gd").build_quiz(tq._pool, "grav2name", 10, tq._rng, 0))
	await _frames(4)
	_save("quiz_gravure" + suffix)

	app.open_settings()
	await _frames(4)
	_save("settings" + suffix)
	for sc in root.find_children("*", "ScrollContainer", true, false):
		if sc.is_visible_in_tree() and sc.get_parent() is PanelContainer:
			sc.scroll_vertical = 100000
	await _frames(4)
	_save("settings_credits" + suffix)
	quit()


## Pratiquantes réalistes (Réglages → Combattant 3D) : garde, puis une coupe.
func _shoot_looks(app: Control, db: Node, suffix: String, all_cuts: bool) -> void:
	var settings = root.get_node("Settings")
	for look in ["eleve", "confirmee", "maitresse", "combattante"]:
		settings.set_value("combattant", look)
		app.show_screen("postures")
		await _frames(3)
		var post = app._screen
		app.pose_view.speed = 100.0
		post.select(db.posture("daedo_se"))
		await _frames(6)
		_save("pratiquante_" + look + suffix)
		if look == "combattante" or all_cuts:
			app.pose_view.speed = 1.0
			post._kind = "begi"
			post._show_list()
			post.select_cut(db.cut("jeongmyeon_begi"))
			app.pose_view.set_view("profil", false)
			for i in 100:
				app.pose_view._process(1.0 / 60.0)
			await _frames(4)
			_save("pratiquante_coupe_" + look + suffix)
			app.pose_view.set_view("trois_quarts", false)
	settings.set_value("combattant", "mannequin")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
	print("capture : ", name, _overflow_report())


## Pour chaque zone défilante visible : de combien son contenu dépasse (px logiques).
func _overflow_report() -> String:
	var parts: Array[String] = []
	_collect_overflow(root, parts)
	return "" if parts.is_empty() else "  | débord : " + ", ".join(parts)


func _collect_overflow(n: Node, parts: Array[String]) -> void:
	if n is CanvasItem and not n.is_visible_in_tree():
		return
	if n is ScrollContainer and n.get_child_count() > 0:
		var content := n.get_child(0) as Control
		if content:
			var over := int(content.get_combined_minimum_size().y - n.size.y)
			if over > 0:
				parts.append("%s +%d" % [n.get_parent().name, over])
	for c in n.get_children():
		_collect_overflow(c, parts)
