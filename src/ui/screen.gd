class_name Screen
extends VBoxContainer
## Base des écrans du panneau gauche. `app` est l'application principale
## (affichage du détail à droite, navigation, messages).

var app: App
## false = l'écran occupe toute la largeur (pas de panneau de détail).
var uses_detail := true
## true = la scène 3D s'affiche au-dessus du détail.
var uses_3d := false


func _init() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL


## Titre d'écran : mot coréen au pinceau (décor) + titre français
## + source éventuelle sur une seule ligne (texte complet dans le détail).
func add_header(title: String, source := "", ko := "") -> void:
	add_child(UiKit.title_block(title, ko, 28))
	if source != "":
		var l := UiKit.label("Source : " + source, 15, UiKit.MUTED)
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.tooltip_text = source
		add_child(l)
