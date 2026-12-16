extends SceneTree
## Tests headless, sans dépendance externe.
## Lancement : godot --headless --path . -s tests/run_tests.gd
## Code retour 0 si tout passe, 1 sinon.

var _failed := 0
var _passed := 0


func _initialize() -> void:
	# Laisse les autoloads se charger avant de tester.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	@warning_ignore("redundant_await")
	test_content_loads()
	test_cross_references()
	test_grades()
	test_sm2()
	test_progress_store()
	test_decks()
	test_ui_scripts()
	test_audio_clips()
	test_quiz()
	test_retry_queue()
	test_records()
	await test_3d()
	await test_cuts()
	test_manuals()
	await test_pratiquantes()
	await test_touch_scroll()
	print("\n%d réussi(s), %d échec(s)" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("ÉCHEC : " + what)


func test_content_loads() -> void:
	var db = root.get_node("ContentDB")
	check(db.errors.is_empty(), "données chargées sans erreur : %s" % ", ".join(db.errors))
	check(db.grades.size() >= 1, "grades présents")
	check(db.vocab.size() >= 1, "vocabulaire présent")
	check(db.postures.size() >= 1, "postures présentes")
	check(db.numbers.size() >= 10, "au moins 1 à 10")
	check(db.numbers_upto(10).size() == 10, "numbers_upto(10) = 1 à 10")
	for n in db.numbers:
		check(int(n.value) <= 10 or not n.verified, "%d : au-delà de 10 = à vérifier" % int(n.value))
	for list in [db.grades, db.vocab, db.postures, db.numbers]:
		for e in list:
			check(typeof(e.get("verified")) == TYPE_BOOL, "champ verified sur %s" % str(e.get("id", e.get("value"))))


func test_cross_references() -> void:
	var db = root.get_node("ContentDB")
	for v in db.vocab:
		check(not db.grade(v.grade_min).is_empty(), "grade_min connu pour %s" % v.id)
	for p in db.postures:
		check(not db.grade(p.grade_min).is_empty(), "grade_min connu pour %s" % p.id)
	for g in db.grades:
		for ref in g.get("a_reviser_pour_suivant", []):
			check(not db.resolve_ref(ref).is_empty(), "référence %s résolue" % ref)
	check(db.resolve_ref("numbers:1-10").size() == 10, "numbers:1-10 -> 10 éléments")
	check(db.resolve_ref("inexistant").is_empty(), "référence inconnue -> vide")


func test_grades() -> void:
	var db = root.get_node("ContentDB")
	check(db.default_grade_id() == "blanche", "grade par défaut = blanche")
	check(db.next_grade("blanche").get("id") == "jaune", "blanche -> jaune")
	check(db.next_grade("noire_1dan").is_empty(), "pas de grade après 1er dan")
	var order := []
	for g in db.grades:
		order.append(g.id)
	check(order == ["blanche", "jaune", "orange", "verte", "bleue", "rouge_bleue", "marron", "rouge", "rouge_noire", "noire_1dan"],
		"progression des ceintures : %s" % [order])
	check(db.next_grade("bleue").get("id") == "rouge_bleue", "bleue -> rouge-bleu")
	check(db.next_grade("rouge").get("id") == "rouge_noire", "rouge -> rouge-noir")
	check(db.grade("rouge_bleue").has("couleur2_hex") and db.grade("rouge_noire").has("couleur2_hex"), "ceintures bicolores")
	check(db.level_label(db.grade("verte")).begins_with("Jung keup"), "verte : niveau intermédiaire")
	check(db.level_label(db.grade("noire_1dan")) == "Dan", "1er dan : niveau dan")
	var sw := UiKit.grade_swatch(db.grade("rouge_bleue"), 40, 20)
	check(sw is VBoxContainer and sw.get_child_count() == 2, "pastille bicolore en deux bandes")
	sw.free()
	for pid in ["jiha_se", "geumgye_se"]:
		check(db.posture(pid).grade_min == "blanche", "%s au programme de la blanche" % pid)
	check(db.is_at_or_below("blanche", "jaune"), "blanche <= jaune")
	check(not db.is_at_or_below("orange", "jaune"), "orange > jaune")
	check(not db.hangeul_verified("vocab.json"), "hangeul vocab signalé non validé")
	check(db.hangeul_verified("numbers.json"), "hangeul chiffres non signalé")


func test_sm2() -> void:
	var s := SM2.review({}, 4, 100)
	check(s.reps == 1 and s.interval == 1 and s.due == 101, "1re réussite -> 1 jour")
	s = SM2.review(s, 4, 101)
	check(s.reps == 2 and s.interval == 6 and s.due == 107, "2e réussite -> 6 jours")
	s = SM2.review(s, 4, 107)
	check(s.interval == 15, "3e réussite -> 6 × 2,5 = 15 jours (obtenu %d)" % s.interval)
	var ef_before: float = s.ef
	var fail := SM2.review(s, 1, 122)
	check(fail.reps == 0 and fail.interval == 1 and fail.lapses == 1, "échec -> remise à zéro")
	check(is_equal_approx(fail.ef, ef_before), "échec -> E-Factor inchangé")
	var hard := {}
	for i in 20:
		hard = SM2.review(hard, 3, i)
	check(hard.ef >= SM2.MIN_EF, "E-Factor jamais sous 1,3")
	check(SM2.review({}, 5, 0).ef > SM2.START_EF, "facile -> E-Factor augmente")


func test_progress_store() -> void:
	var ps = root.get_node("ProgressStore")
	var original: String = ps.path
	var test_path := "user://test_progress.json"
	ps.load_file(test_path)
	ps.reset()
	check(ps.is_new("x"), "carte inconnue = nouvelle")
	ps.record("x", 4, 10)
	check(not ps.is_new("x") and ps.is_due("x", 11) and not ps.is_due("x", 10), "échéance enregistrée")
	ps.load_file(test_path)
	check(int(ps.card("x").reps) == 1, "progression relue depuis le disque")
	DirAccess.remove_absolute(test_path)
	ps.load_file(original)


func test_decks() -> void:
	# Chargé à l'exécution : Decks dépend des autoloads, absents à la compilation de ce script.
	var Decks = load("res://src/srs/decks.gd")
	check(Decks != null and Decks.can_instantiate(), "decks.gd compile")
	if Decks == null or not Decks.can_instantiate():
		return
	var all: Array = Decks.build(Decks.VOCAB, Decks.KO2FR, "", true)
	var white: Array = Decks.build(Decks.VOCAB, Decks.KO2FR, "blanche", true)
	check(white.size() < all.size(), "filtre de grade réduit le paquet")
	var keys := {}
	for c in all:
		check(not keys.has(c.key), "clé unique %s" % c.key)
		keys[c.key] = true
		check(c.front != "" and c.back != "", "recto/verso non vides pour %s" % c.key)
	# Séance : jamais dans l'ordre 1, 2, 3… (sur 5 tirages, au moins un mélangé).
	var ps = root.get_node("ProgressStore")
	var keep: String = ps.path
	ps.load_file("user://test_session.json")
	ps.reset()
	var deck: Array = Decks.build(Decks.NATIVE, Decks.KO2FR, "", true)
	var in_order := true
	for t in 5:
		var sess: Array = Decks.session(deck, 100, 10)
		check(sess.size() == 10, "séance de 10 nouvelles fiches")
		var order := []
		for c in sess:
			order.append(c.key)
		var ref := []
		for c in deck.slice(0, 10):
			ref.append(c.key)
		if order != ref:
			in_order = false
	check(not in_order, "les fiches d'une séance sont mélangées")
	DirAccess.remove_absolute("user://test_session.json")
	ps.load_file(keep)
	var nums: Array = Decks.build(Decks.SINO, Decks.FR2KO, "", true)
	check(nums.size() == 10 and nums[2].back == "삼", "fiche 3 sino-coréen = 삼")


## Compile chaque script d'interface (attrape les erreurs de syntaxe/typage).
func test_ui_scripts() -> void:
	for dir in ["res://src/ui/", "res://src/ui/screens/", "res://src/ui/components/"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var s = load(dir + f)
				check(s != null and s.can_instantiate(), "compilation de %s" % f)


## Chaque texte coréen des données a un clip embarqué (sinon : relancer tools/generate_audio.py).
func test_audio_clips() -> void:
	var tts = root.get_node("Tts")
	var db = root.get_node("ContentDB")
	if tts.clip_count() == 0:
		check(false, "assets/audio/manifest.json absent ou vide")
		return
	var texts := []
	for v in db.vocab:
		texts.append(v.hangeul)
	for n in db.numbers:
		texts.append(n.native.hangeul)
		texts.append(n.sino.hangeul)
	for p in db.postures:
		texts.append(p.hangeul)
	for t in texts:
		if t != "":
			check(tts.has_clip(t), "clip audio pour « %s »" % t)
	for t in tts.manifest.clips:
		for variant in tts.manifest.clips[t]:
			var path: String = tts.manifest.clips[t][variant]
			check(ResourceLoader.exists(path), "fichier %s" % path)


func test_quiz() -> void:
	var QF = load("res://src/quiz/quiz_factory.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var pool: Array = QF.vocab_pool("")
	check(pool.size() >= 8, "pool vocabulaire suffisant")
	for mode in [QF.KO2FR, QF.FR2KO, QF.AUDIO2FR]:
		var qs: Array = QF.build_quiz(pool, mode, 10, rng, 100)
		check(qs.size() == 10, "10 questions en mode %s" % mode)
		for q in qs:
			var choices: Array = q.choices
			check(choices.size() == QF.N_CHOICES, "4 choix (%s)" % q.entry.srs_base)
			var uniq := {}
			for c in choices:
				uniq[c] = true
			check(uniq.size() == choices.size(), "choix distincts (%s)" % q.entry.srs_base)
			var expected: String = q.entry.ko if mode == QF.FR2KO else q.entry.fr
			check(q.answer >= 0 and choices[q.answer] == expected, "bonne réponse présente (%s)" % q.entry.srs_base)
	var nums: Array = QF.number_pool(["native"])
	var q3: Dictionary = QF.make_question(nums[2], nums, QF.KO2FR, rng)
	check(q3.prompt == "셋" and q3.choices[q3.answer] == "3", "셋 -> 3")
	check(q3.srs_key == "num_native:3:ko2fr", "clé SRS alignée sur les fiches")
	var both: Array = QF.number_pool(["native", "sino"])
	var q2: Dictionary = QF.make_question(both[0], both, QF.KO2FR, rng)
	check(q2.choices.count("1") == 1, "pas de doublon de chiffre entre systèmes")


func test_retry_queue() -> void:
	var RQ = load("res://src/quiz/retry_queue.gd")
	var q = RQ.new(["a", "b", "c", "d", "e"])
	check(q.current() == "a", "commence par le premier")
	q.answered("a", false)
	check(q.current() == "b", "après une erreur, on passe au suivant")
	var order := []
	while not q.is_done():
		var x = q.current()
		order.append(x)
		q.answered(x, true)
	check(order == ["b", "c", "d", "a", "e"], "l'élément raté revient 3 questions plus loin (%s)" % str(order))
	check(q.first_try_score() == 4 and q.first_try["a"] == false, "score au premier essai : 4/5")
	var q2 = RQ.new(["x", "y"])
	q2.answered("x", false)
	check(q2.current() == "y", "file courte : l'erreur passe en fin de file")
	q2.answered("y", true)
	check(q2.current() == "x", "puis revient")
	q2.answered("x", false)
	check(q2.current() == "x" and q2.remaining() == 1, "seul restant : reposé jusqu'à être trouvé")
	q2.answered("x", true)
	check(q2.is_done(), "séance finie quand tout est trouvé")


func test_records() -> void:
	var ps = root.get_node("ProgressStore")
	var original: String = ps.path
	var test_path := "user://test_records.json"
	ps.load_file(test_path)
	ps.reset()
	check(ps.submit_score("compte", 7), "premier score = record")
	check(not ps.submit_score("compte", 5), "score inférieur ignoré")
	ps.load_file(test_path)
	check(ps.best("compte") == 7, "record relu depuis le disque")
	DirAccess.remove_absolute(test_path)
	ps.load_file(original)


func test_3d() -> void:
	var M = load("res://src/scene3d/mannequin.gd")
	var db = root.get_node("ContentDB")
	var m = M.new()
	root.add_child(m)
	await process_frame
	# Repos : pieds au sol, bassin à hauteur nominale.
	check(absf(m.foot_contact("L").origin.y) < 0.01, "repos : pied gauche au sol")
	check(not m.left_ik, "repos : sabre tenu de la main droite seule")
	var known := {}
	for j in M.JOINTS:
		known[j] = true
	for p in db.postures:
		if p.pose == null:
			continue
		check(p.pose.get("skeleton") == M.SKELETON, "%s : squelette %s" % [p.id, M.SKELETON])
		for b in p.pose.get("bones", {}):
			check(known.has(b), "%s : pivot connu « %s »" % [p.id, b])
		m.apply_pose(p.pose)
		var low := minf(m.foot_contact("L").origin.y, m.foot_contact("R").origin.y)
		check(absf(low) < 0.02, "%s : au moins un pied au sol (%.3f)" % [p.id, low])
		check(m.left_reachable, "%s : main gauche atteint la poignée" % p.id)
		check(m.sword_tip().y > 0.0, "%s : pointe au-dessus du sol" % p.id)
		check(not p.verified, "%s : pose estimée => verified:false" % p.id)
		# Aller-retour données -> rotations -> données (à 1° près).
		var back: Dictionary = M.quats_to_pose(M.pose_to_quats(p.pose), str(p.pose.grip))
		for b in p.pose.bones:
			if b in ["upper_arm.L", "forearm.L", "hand.L"]:
				continue
			var a1: Quaternion = M.pose_to_quats({"bones": {b: p.pose.bones[b]}})[b]
			var a2: Quaternion = M.pose_to_quats({"bones": {b: back.bones.get(b, [0, 0, 0])}})[b]
			check(a1.angle_to(a2) < deg_to_rad(1.5), "%s/%s : aller-retour" % [p.id, b])
	var gm: Dictionary = db.posture("geumgye_se")
	m.apply_pose(gm.pose)
	check(m.lifted_foot() == "R", "geumgye_se : pied droit levé")
	var bm: Dictionary = db.posture("beom_se")
	m.apply_pose(bm.pose)
	check(m.weight_on_right() < 0.4, "beom_se : poids sur la jambe arrière")
	m.queue_free()

	# Transition : arrive exactement sur la pose cible.
	var PV = load("res://src/scene3d/pose_view.gd")
	var v = PV.new()
	root.add_child(v)
	await process_frame
	v.speed = 1.0
	v.show_pose(db.posture("kima_se").pose, true)
	check(v.is_animating(), "transition en cours")
	for i in 10:
		v._process(0.2)
	check(not v.is_animating(), "transition terminée après 1 s à 1×")
	var target: Dictionary = M.pose_to_quats(db.posture("kima_se").pose)
	var thigh: Quaternion = v.mannequin.joint("thigh.R").quaternion
	check(thigh.angle_to(target["thigh.R"]) < 0.01, "pose cible atteinte")
	v.speed = 0.25
	v.show_pose(db.posture("jayeon_se").pose, true)
	for i in 10:
		v._process(0.2)
	check(v.is_animating(), "à 0,25× la transition dure plus de 2 s")
	v.queue_free()


func test_cuts() -> void:
	var db = root.get_node("ContentDB")
	var M = load("res://src/scene3d/mannequin.gd")
	check(db.cuts.size() >= 5, "coupes chargées (%d)" % db.cuts.size())
	var c0: Dictionary = db.cut("jeongmyeon_begi")
	check(c0.get("grade_min") == "blanche", "jeong-myeon begi au programme de la blanche")
	check(c0.get("hangeul") == db.vocab_item("coupe_jeongmyeon").hangeul, "nom coréen repris du vocabulaire")
	check(db.cut_for_vocab("coupe_saseon").get("id") == "saseon_begi", "coupe retrouvée depuis le vocabulaire")
	var m = M.new()
	root.add_child(m)
	await process_frame
	for c in db.cuts:
		check(not c.verified, "%s : mouvement estimé => verified:false" % c.id)
		for st in c.etapes:
			m.apply_pose(st.pose)
			check(m.left_reachable, "%s/%s : main gauche sur la poignée" % [c.id, st.nom])
			check(m.sword_tip().y > 0.05, "%s/%s : pointe au-dessus du sol" % [c.id, st.nom])
			check(absf(minf(m.foot_contact("L").origin.y, m.foot_contact("R").origin.y)) < 0.02, "%s/%s : pieds au sol" % [c.id, st.nom])
	# Fin de jeong-myeon begi : environ 15° sous l'horizontale (source).
	m.apply_pose(c0.etapes[-1].pose)
	check(absf(m.blade_elevation() + 15.0) < 4.0, "jeong-myeon begi : fin à ~-15° (%.0f°)" % m.blade_elevation())
	m.queue_free()

	var Items_ = load("res://src/ui/items.gd")
	var it: Dictionary = Items_.from_cut(db.cut("naeryeo_begi"))
	check(it.flags.size() >= 2, "réserves affichées sur la fiche d'une coupe déduite de son nom")

	var QF = load("res://src/quiz/quiz_factory.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pool: Array = QF.cut_pool()
	var qs: Array = QF.build_quiz(pool, QF.CUT2NAME, 10, rng, 100)
	check(qs.size() == pool.size(), "quiz coupes : une question par coupe")
	check(qs[0].choices.size() == QF.N_CHOICES and qs[0].speak == "", "quiz coupes : 4 choix, rien à écouter avant")
	check(not QF.should_record(qs[0].srs_key, 100), "quiz coupes : pas de note SRS")

	# Aucune lame ne traverse le corps pendant le geste (lecture image par image à 60 i/s).
	var PVc = load("res://src/scene3d/pose_view.gd")
	var vc = PVc.new()
	root.add_child(vc)
	await process_frame
	vc.set_process(false)
	for c in db.cuts:
		vc.play_sequence(c.etapes)
		var hit := ""
		var low := INF
		var f := 0
		while vc.is_playing() and f < 600:
			vc._process(1.0 / 60.0)
			if vc._seq_i >= 1 and hit == "":
				hit = blade_hits_body(vc.mannequin)
				if hit != "":
					hit += " (image %d, étape %s)" % [f, c.etapes[vc._seq_i].nom]
			low = minf(low, vc.mannequin.sword_tip().y)
			f += 1
		check(hit == "", "%s : la lame ne traverse pas le corps %s" % [c.id, hit])
		check(low > 0.05, "%s : la pointe ne touche pas le sol (%.2f m)" % [c.id, low])
	vc.queue_free()

	# Lecture : passe par toutes les étapes, finit sur la dernière, trace la lame.
	var PV = load("res://src/scene3d/pose_view.gd")
	var v = PV.new()
	root.add_child(v)
	await process_frame
	var reached := []
	v.step_reached.connect(func(i): reached.append(i))
	var finished := [false]
	v.sequence_finished.connect(func(): finished[0] = true)
	v.play_sequence(c0.etapes)
	for i in 200:
		v._process(1.0 / 30.0)
	check(finished[0] and not v.is_playing(), "coupe jouée jusqu'au bout")
	check(reached == range(c0.etapes.size()), "toutes les étapes atteintes dans l'ordre %s" % str(reached))
	check(v._trail_pts.size() >= 3, "trace de la lame enregistrée (%d points)" % v._trail_pts.size())
	var last: Dictionary = M.pose_to_quats(c0.etapes[-1].pose)
	check(v.mannequin.joint("upper_arm.R").quaternion.angle_to(last["upper_arm.R"]) < 0.02, "pose finale atteinte")
	v.play_sequence(c0.etapes, true)
	for i in 300:
		v._process(1.0 / 30.0)
	check(v.is_playing(), "en boucle, la coupe se rejoue")
	v.show_pose(null)
	check(not v.is_playing(), "afficher une posture arrête la coupe")
	v.queue_free()


func test_manuals() -> void:
	var db = root.get_node("ContentDB")
	check(db.manual_books().size() == 4, "4 manuels de Joseon")
	var f: Dictionary = db.manual_form("ssangsudo")
	check(f.postures.size() == 15, "ssangsudo : 15 postures")
	check(f.sequence.size() == 30, "ssangsudo : 30 temps")
	var hanja := ""
	for st in f.sequence:
		hanja += st.hanja
	check(hanja.begins_with("負劒正立") and hanja.ends_with("藏劒賈勇勢畢"), "texte de 1790 complet, du début à la fin")
	var counted := 0
	for p in f.postures:
		var tex = load(p.gravure)
		check(tex is Texture2D and tex.get_height() > 100, "gravure de %s chargée" % p.hanja)
		check(hanja.contains(p.hanja), "%s présent dans le texte" % p.hanja)
		counted += hanja.count(p.hanja)
	# 36 temps nommés (les scans écrivent bien 向前擊賊勢 au 26e temps ; la
	# transcription de la version coréenne omet le 賊).
	check(counted == 36, "36 postures nommées dans la séquence (%d)" % counted)
	check(load(f.schema) is Texture2D, "schéma d'ensemble chargé")
	check(not db.manual_link("jocheon_se").is_empty(), "jo-cheon se relié à 朝天勢")
	var Items_ = load("res://src/ui/items.gd")
	var it: Dictionary = Items_.from_posture(db.posture("jocheon_se"))
	check(it.sections.size() == 1 and it.sections[0].big == "朝天勢", "fiche de jo-cheon se : nom de 1790")
	var ip: Dictionary = Items_.from_manual_posture(f, f.postures[4])
	check(ip.image == f.postures[4].gravure and ip.sections.size() == 2, "fiche d'une posture ancienne : gravure et texte")
	var QF = load("res://src/quiz/quiz_factory.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var pool: Array = QF.manual_pool(QF.GRAV2NAME)
	var qs: Array = QF.build_quiz(pool, QF.GRAV2NAME, 10, rng, 100)
	check(qs.size() == 10 and qs[0].choices.size() == 4, "quiz gravure → nom : 10 questions, 4 choix")
	check(qs[0].choices[qs[0].answer].begins_with(qs[0].entry.ko), "la bonne réponse porte le nom en hanja")
	check(not QF.should_record(qs[0].srs_key, 100), "quiz des manuels : pas de note SRS")


## Partie du corps traversée par la lame ("" si aucune). Volumes simplifiés du
## mannequin (boîtes du tronc, sphère de la tête, capsules des jambes), réduits
## de 1 cm pour ignorer les frôlements.
func test_pratiquantes() -> void:
	var M = load("res://src/scene3d/mannequin.gd")
	var db = root.get_node("ContentDB")
	var settings = root.get_node("Settings")
	check(settings.DEFAULTS.combattant == "mannequin", "apparence par défaut : le mannequin")
	check(M.SKINS.has("mannequin") and M.SKINS.size() == 5, "5 apparences proposées")
	for id in M.SKINS:
		check(M.skin_thumbnail(id) != null, "%s : vignette présente" % id)
	for id in M.SKINS:
		if id == "mannequin":
			continue
		check(ResourceLoader.exists("res://assets/pratiquantes/%s.glb" % id), "%s : modèle présent" % id)
		var m = M.new(false, id)
		root.add_child(m)
		await process_frame
		check(m.skin == id and m._skel != null, "%s : squelette chargé" % id)
		check(m._bone.size() == M.JOINTS.size() - 1, "%s : un os par pivot (sabre excepté)" % id)
		check(m.upper_arm > 0.22 and m.upper_arm < 0.36 and m.forearm > 0.18 and m.forearm < 0.32,
			"%s : bras plausibles (%.2f / %.2f)" % [id, m.upper_arm, m.forearm])
		check(m.thigh > 0.33 and m.thigh < 0.5 and m.shin > 0.33 and m.shin < 0.5, "%s : jambes plausibles" % id)
		check(absf(m.foot_contact("L").origin.y) < 0.01, "%s : repos, pied au sol" % id)
		var hand_bone: int = m._bone["hand.R"]
		var unreachable := []
		for p in db.postures:
			if p.pose == null:
				continue
			m.apply_pose(p.pose)
			if not m.left_reachable:
				unreachable.append(p.id)
			var low := minf(m.foot_contact("L").origin.y, m.foot_contact("R").origin.y)
			check(absf(low) < 0.02, "%s/%s : un pied au sol" % [id, p.id])
		for c in db.cuts:
			for st in c.etapes:
				m.apply_pose(st.pose)
				if not m.left_reachable:
					unreachable.append(c.id + "/" + st.nom)
		check(unreachable.is_empty(), "%s : main gauche sur la poignée partout %s" % [id, unreachable])
		# Les os suivent les pivots : le poignet du modèle est sur le poignet du pivot.
		m.apply_pose(db.posture("jocheon_se").pose)
		var wrist: Vector3 = m._skel.global_transform * m._skel.get_bone_global_pose(hand_bone).origin
		check(wrist.distance_to(m.joint("hand.R").global_position) < 0.005, "%s : os du poignet calé sur le pivot" % id)
		m.queue_free()
	# Revenir à une posture efface la trace de la coupe précédente.
	var pv = load("res://src/scene3d/pose_view.gd").new()
	root.add_child(pv)
	await process_frame
	pv.play_sequence(db.cut("jeongmyeon_begi").etapes)
	for i in 240:
		pv._process(1.0 / 60.0)
	check(not pv._trail_pts.is_empty(), "coupe jouée : trace dessinée")
	pv.show_pose(db.posture("kima_se").pose)
	check(pv._trail_pts.is_empty(), "posture affichée : plus de trace de coupe")
	pv.queue_free()
	# Changer d'apparence garde la pose affichée.
	var PV = load("res://src/scene3d/pose_view.gd")
	var v = PV.new()
	root.add_child(v)
	await process_frame
	v.show_pose(db.posture("kima_se").pose, false)
	v.set_look("combattante")
	var target: Dictionary = M.pose_to_quats(db.posture("kima_se").pose)
	check(v.mannequin.skin == "combattante", "apparence changée")
	check(v.mannequin.joint("thigh.R").quaternion.angle_to(target["thigh.R"]) < 0.01, "pose conservée après changement")
	v.set_look("mannequin")
	check(v.mannequin.skin == "mannequin" and v.mannequin._skel == null, "retour au mannequin")
	v.queue_free()


func blade_hits_body(m) -> String:
	var boxes := {
		"bassin": ["hips", Vector3(0, -0.02, 0), Vector3(0.30, 0.16, 0.18)],
		"ventre": ["spine", Vector3(0, 0.09, 0), Vector3(0.27, 0.20, 0.16)],
		"buste": ["chest", Vector3(0, 0.09, 0), Vector3(0.36, 0.22, 0.19)],
	}
	var base: Vector3 = m.sword_base()
	var tip: Vector3 = m.sword_tip()
	for k in 9:
		var pt := base.lerp(tip, k / 8.0)
		for part in boxes:
			var b: Array = boxes[part]
			var local: Vector3 = m.joint(b[0]).global_transform.affine_inverse() * pt - b[1]
			var half: Vector3 = b[2] / 2.0 - Vector3.ONE * 0.01
			if absf(local.x) < half.x and absf(local.y) < half.y and absf(local.z) < half.z:
				return part
		var head: Vector3 = m.joint("head").global_transform * Vector3(0, 0.11, -0.01)
		if pt.distance_to(head) < 0.095:
			return "tête"
		for side in ["L", "R"]:
			for seg in [["thigh", "shin", 0.065], ["shin", "foot", 0.048]]:
				var a: Vector3 = m.joint("%s.%s" % [seg[0], side]).global_position
				var e: Vector3 = m.joint("%s.%s" % [seg[1], side]).global_position
				var q := Geometry3D.get_closest_point_to_segment(pt, a, e)
				if pt.distance_to(q) < seg[2]:
					return "%s %s" % ["cuisse" if seg[0] == "thigh" else "jambe", "gauche" if side == "L" else "droite"]
	return ""


## Toucher simulé comme sur Android : chaque événement tactile est précédé de
## son équivalent souris émulé (comportement de Input avec emulate_mouse_from_touch).
## Coordonnées locales (push_input(…, true)) : en headless la fenêtre fait 64×64.
func _touch_event(pressed: bool, pos: Vector2) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = pressed
	mb.position = pos
	mb.global_position = pos
	mb.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(mb, true)
	var st := InputEventScreenTouch.new()
	st.index = 0
	st.pressed = pressed
	st.position = pos
	root.push_input(st, true)


func _touch_drag(pos: Vector2, rel: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	mm.relative = rel
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(mm, true)
	var sd := InputEventScreenDrag.new()
	sd.index = 0
	sd.position = pos
	sd.relative = rel
	root.push_input(sd, true)


func test_touch_scroll() -> void:
	var TS = load("res://src/ui/components/touch_scroll.gd")
	var sc = TS.new()
	sc.position = Vector2.ZERO
	sc.size = Vector2(300, 300)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 300
	sc.add_child(box)
	var clicks := {"n": 0}
	for i in 30:
		var b := Button.new()
		b.text = "Bouton %d" % i
		b.custom_minimum_size = Vector2(300, 80)
		b.pressed.connect(func(): clicks.n += 1)
		box.add_child(b)
	root.add_child(sc)
	for i in 3:
		await process_frame

	# 1. Simple toucher sur un bouton : un clic, pas de défilement.
	_touch_event(true, Vector2(150, 40))
	_touch_event(false, Vector2(150, 40))
	await process_frame
	check(clicks.n == 1, "toucher simple = clic (%d)" % clicks.n)
	check(sc.scroll_vertical == 0, "toucher simple : pas de défilement")

	# 2. Glisser vers le haut en partant d'un bouton : défile, sans clic.
	var pos := Vector2(150, 250)
	_touch_event(true, pos)
	for i in 8:
		pos += Vector2(0, -25)
		_touch_drag(pos, Vector2(0, -25))
	_touch_event(false, pos)
	# Mesure au relâcher : le doigt a parcouru 200 px, la liste suit (moins le
	# seuil de 14 px), sans double défilement (natif + TouchScroll).
	var at_release: int = sc.scroll_vertical
	check(at_release >= 160 and at_release <= 205, "glisser depuis un bouton fait défiler de la distance du doigt (%d px)" % at_release)
	await process_frame
	await process_frame
	check(sc.scroll_vertical > at_release, "inertie après un glisser rapide")
	check(clicks.n == 1, "glisser ne déclenche pas de clic (%d)" % clicks.n)

	# 3. Après le glisser, un nouveau toucher marche toujours.
	sc._velocity = 0.0
	_touch_event(true, Vector2(150, 40))
	_touch_event(false, Vector2(150, 40))
	await process_frame
	check(clicks.n == 2, "toucher après glisser = clic (%d)" % clicks.n)

	# 4. Geste horizontal (curseur) : pas intercepté.
	var before: int = sc.scroll_vertical
	pos = Vector2(40, 150)
	_touch_event(true, pos)
	for i in 6:
		pos += Vector2(30, 2)
		_touch_drag(pos, Vector2(30, 2))
	_touch_event(false, pos)
	await process_frame
	check(sc.scroll_vertical == before, "geste horizontal ignoré")
	sc.queue_free()
