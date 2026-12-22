## Card Vault "Collection" screen (§16.4, KAN-139): one tab per deck, a 4×13 grid of its Monster
## cards. Owned cards show in full (gold frame = in use); the rest are dimmed with their price, or
## "Achievement" for earn-only Aces. Click an unowned card to buy it (with a confirm), an owned one
## to switch its look on or off. "Use whole deck", "Base art" and the card back sit under the grid.
## The rules are in Vault (core); this panel only shows them and saves the profile after a change.
class_name CollectionPanel
extends ColorRect

const CARD := Vector2(62, 87)
const DECK_NAMES := {"frostbite": "Frostbite", "ember": "Ember", "spectral": "Spectral"}

var game: Node
var cfg: GameConfig
var profile: Dictionary
var deck := ""
var gold_label: Label
var gate_label: Label
var grid: VBoxContainer
var back_button: Button
var tabs := {}

static func open(game_in: Node) -> CollectionPanel:
	var p := CollectionPanel.new()
	p.game = game_in
	p.cfg = game_in.cfg
	p.name = "Collection"
	game_in.add_child(p)
	Modal.register(p)
	return p

func _ready() -> void:
	profile = Profile.load_profile()
	color = Color(0.05, 0.02, 0.02, 0.92)
	size = Vector2(1280, 720)
	z_index = 50
	var panel := PanelContainer.new()
	panel.position = Vector2(150, 16)
	panel.custom_minimum_size = Vector2(980, 0)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	v.add_child(head)
	_label(head, "CARD VAULT", 40, Color("ffd35a"))
	gold_label = _label(head, "", 24, Color("ffd35a"))
	gold_label.name = "VaultGold"
	gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	v.add_child(tab_row)
	for d in Vault.deck_ids(cfg):
		var tb := Button.new()
		tb.name = "Tab_" + d
		tb.custom_minimum_size = Vector2(170, 40)
		tb.pressed.connect(show_deck.bind(d))
		tab_row.add_child(tb)
		tabs[d] = tb
	gate_label = _label(tab_row, "", 18, UITheme.TAN)
	gate_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid = VBoxContainer.new()
	grid.add_theme_constant_override("separation", 2)
	v.add_child(grid)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var all := _button(row, "Use whole deck", func(): Vault.equip_deck(profile.vault, deck); _changed())
	all.name = "UseDeck"
	var base := _button(row, "Base art", _use_base)
	base.name = "UseBase"
	back_button = _button(row, "", _toggle_back)
	back_button.name = "BackButton"
	var close := _button(row, "Close", queue_free)
	close.name = "Close"
	# KAN-173: the title under the Vault was built before any purchase: its Vault gold and its fan of
	# Monster cards were stale until you left it. Closing the Vault (button or Esc) rebuilds it.
	tree_exiting.connect(func():
		if is_instance_valid(game) and not game.is_queued_for_deletion() and game.current != null and game.current.get("seed_edit") != null:
			game.show_title.call_deferred())
	_label(v, "Click a card to buy it, or to switch an owned look on or off. Looks never change the rules.", 16, UITheme.TAN)
	show_deck(Vault.deck_ids(cfg)[0])

func show_deck(d: String) -> void:
	deck = d
	_refresh()

func _refresh() -> void:
	var v: Dictionary = profile.vault
	gold_label.text = "%d gold banked" % int(v.gold)
	for d in tabs:
		var owned := Vault.owned_cards(v, d)
		tabs[d].text = "%s  %d/52" % [DECK_NAMES.get(d, d), owned]
		tabs[d].modulate = Color.WHITE if d == deck else Color(0.75, 0.75, 0.75)
	var g = cfg.get_value("vault.gates." + deck)
	gate_label.text = "" if Vault.is_open(cfg, v, deck) else \
		"Locked: own %d %s cards to open (%d/%d)" % [int(g.count), DECK_NAMES.get(str(g.deck), str(g.deck)), Vault.owned_cards(v, str(g.deck)), int(g.count)]
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	for si in 4:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		grid.add_child(row)
		for r in range(2, 15):
			row.add_child(_cell(Card.new(r, si)))
	var has_back := Vault.owns(v, deck, Vault.BACK)
	back_button.disabled = not has_back
	back_button.text = ("Card back: %s" % ("this deck" if str(v.back) == deck else "base")) if has_back else "Back: Achievement"

func _cell(c: Card) -> Control:
	var v: Dictionary = profile.vault
	var code := c.code()
	var owned := Vault.owns(v, deck, code)
	var in_use := Vault.look(v, code) == deck
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_border_width_all(3 if in_use else 0)
	sb.border_color = Color("ffd35a")
	frame.add_theme_stylebox_override("panel", sb)
	cell.add_child(frame)
	var art := TextureRect.new()
	art.name = "Card_" + code
	art.texture = Art.vault_card(deck, c, true)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = CARD
	art.mouse_filter = Control.MOUSE_FILTER_STOP
	art.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	art.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			click(code))
	frame.add_child(art)
	var price := Vault.price(cfg, deck, code)
	var text := ""
	var col := UITheme.TAN
	if owned:
		text = "in use" if in_use else "owned"
		col = Color("8fd18f")
	elif price < 0:
		text = "Achieve"
	else:
		text = "%d" % price
		var why := Vault.buy_block(cfg, v, deck, code)
		col = Color("ffd35a") if why == "" else UITheme.TAN
	if not owned:
		art.modulate = Color(0.35, 0.35, 0.4, 0.95)
	art.tooltip_text = _tooltip(c, owned, price)
	var l := _label(cell, text, 15, col)
	l.name = "Price_" + code
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return cell

func _tooltip(c: Card, owned: bool, price: int) -> String:
	var nm := "%s %s (%s)" % [c.label(), Companions.get_def(cfg, c.code()).name, DECK_NAMES.get(deck, deck)]
	if owned:
		return nm + "\nClick to switch this look on or off."
	if price < 0:
		return nm + "\nEarned from an achievement."
	match Vault.buy_block(cfg, profile.vault, deck, c.code()):
		"locked":
			return nm + "\n%d gold · this deck is locked" % price
		"gold":
			return nm + "\n%d gold · you have %d" % [price, int(profile.vault.gold)]
	return nm + "\n%d gold · click to buy" % price

## A click on a card: buy it (after a confirm), or switch an owned look on or off.
func click(code: String) -> void:
	var v: Dictionary = profile.vault
	if Vault.owns(v, deck, code):
		Vault.equip(v, code, "" if Vault.look(v, code) == deck else deck)
		_changed()
		return
	if Vault.buy_block(cfg, v, deck, code) != "":
		return
	var c := Card.from_code(code)
	ConfirmBox.open(self, "Buy the %s %s for %d gold?" % [DECK_NAMES.get(deck, deck), c.label(), Vault.price(cfg, deck, code)], "Buy",
		func(): buy(code))

## Buys and puts the new look in use at once.
func buy(code: String) -> void:
	if Vault.buy(cfg, profile.vault, deck, code) == "":
		Vault.equip(profile.vault, code, deck)
		_changed()

func _use_base() -> void:
	for code in profile.vault.equipped.keys():
		if profile.vault.equipped[code] == deck:
			profile.vault.equipped.erase(code)
	_changed()

func _toggle_back() -> void:
	Vault.set_back(profile.vault, "" if str(profile.vault.back) == deck else deck)
	_changed()

func _changed() -> void:
	Profile.save_profile(profile)
	Art.use_vault(profile.vault)
	_refresh()

func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 40)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _label(parent: Control, text: String, font_px: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", c)
	parent.add_child(l)
	return l
