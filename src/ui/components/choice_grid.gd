class_name ChoiceGrid
extends GridContainer
## Grille de réponses (2 colonnes, grandes cibles tactiles).
## Après réponse : bonne réponse en vert, mauvais choix en rouge, le reste estompé.

signal chosen(index: int)

const GOOD := Color("#2c6b58")
const BAD := Color("#7a2a24")

var _buttons: Array[Button] = []


func _init() -> void:
	columns = 2
	add_theme_constant_override("h_separation", 12)
	add_theme_constant_override("v_separation", 12)
	size_flags_horizontal = SIZE_EXPAND_FILL


## korean = true : texte en hangeul, affiché plus grand.
func set_choices(texts: Array, korean: bool) -> void:
	UiKit.clear(self)
	_buttons.clear()
	for i in texts.size():
		var b := UiKit.button(str(texts[i]), 34 if korean else 22, 96)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if korean:
			b.add_theme_font_override("font", UiKit.bold_font())
		b.pressed.connect(_on_pressed.bind(i))
		add_child(b)
		_buttons.append(b)


func reveal(answer: int, picked: int) -> void:
	for i in _buttons.size():
		var b := _buttons[i]
		b.disabled = true
		var bg := UiKit.PANEL
		var fg := UiKit.MUTED.darkened(0.2)
		if i == answer:
			bg = GOOD
			fg = UiKit.TEXT
		elif i == picked:
			bg = BAD
			fg = UiKit.TEXT
		b.add_theme_stylebox_override("disabled", UiKit.box(bg, 14, bg.lightened(0.15)))
		b.add_theme_color_override("font_disabled_color", fg)


func _on_pressed(i: int) -> void:
	chosen.emit(i)
