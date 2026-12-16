extends Screen
## Vocabulaire du dojang, filtrable par catégorie.

var _list: VBoxContainer
var _cat := ""  # "" = toutes


func _ready() -> void:
	add_header("Vocabulaire du dojang", "", "용어")

	var chips := UiKit.flow()
	var group := ButtonGroup.new()
	var all := UiKit.small_chip("Tout", group)
	all.button_pressed = true
	all.pressed.connect(_filter.bind(""))
	chips.add_child(all)
	for cat in ContentDB.vocab_categories():
		var c := UiKit.small_chip(ContentDB.category_label(cat), group)
		c.pressed.connect(_filter.bind(cat))
		chips.add_child(c)
	add_child(chips)

	_list = UiKit.vbox(8)
	add_child(UiKit.scroller(_list))
	_fill()


func _filter(cat: String) -> void:
	_cat = cat
	_fill()


func _fill() -> void:
	UiKit.clear(_list)
	for v in ContentDB.vocab:
		if _cat != "" and v.cat != _cat:
			continue
		_list.add_child(_row(v))


func _row(v: Dictionary) -> Button:
	var h := UiKit.hbox(14)
	var g := ContentDB.grade(v.grade_min)
	h.add_child(UiKit.swatch(Color(g.get("couleur_hex", "#888888")), 10, 36))
	var ko := UiKit.label(v.hangeul if v.hangeul != "" else "—", 26, UiKit.TEXT, true)
	ko.custom_minimum_size.x = 140
	ko.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(ko)
	var txt := UiKit.vbox(0)
	txt.size_flags_horizontal = SIZE_EXPAND_FILL
	txt.size_flags_vertical = SIZE_SHRINK_CENTER
	txt.add_child(UiKit.label(v.roman, 18, UiKit.GOLD))
	var fr := UiKit.label(v.fr, 20, UiKit.TEXT)
	fr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fr.clip_text = true
	txt.add_child(fr)
	h.add_child(txt)
	if not v.verified:
		h.add_child(UiKit.badge_unverified())
	var b := UiKit.row_button(h, 72)
	b.pressed.connect(func(): app.show_detail(Items.from_vocab(v)))
	return b
