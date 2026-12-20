## In-game How to Play (KAN-032): a hand of pixel rule cards in the deck style. Every number is read
## from the live config, so the rules shown always match the rules played.
## Open with RulesBook.open(parent, cfg). Left/Right (or the side cards / arrows) turn pages, Esc closes.
class_name RulesBook
extends Control

const SCALE := 3.0
const CARD_SIZE := Vector2(144, 216)
const TITLE_BOX := Rect2(8, 8, 128, 18)    # matches RULE_TITLE_BOX in tools/art/generate_art.py
const TEXT_BOX := Rect2(10, 30, 124, 157)  # matches RULE_TEXT_BOX
const INK := "5a2314"
const RED := "bf1929"
const BLUE := "3f3b93"

var cfg: GameConfig
var pages: Array = []  # [{title, suit, text}]
var index := 0
var _center: Control
var _side_l: Control
var _side_r: Control
var _counter: Label

static func open(parent: Node, cfg_in: GameConfig, start := 0) -> RulesBook:
	var book := RulesBook.new()
	book.cfg = cfg_in
	book.index = start
	book.z_index = 60
	Modal.register(book, book.close)
	parent.add_child(book)
	return book

func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	pages = build_pages(cfg)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.02, 0.02, 0.93)
	shade.size = size
	shade.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(shade)
	var hint := Label.new()
	hint.text = "HOW TO PLAY"
	hint.add_theme_font_size_override("font_size", 34)
	hint.add_theme_color_override("font_color", Color("ffd35a"))
	hint.position = Vector2(20, 12)
	add_child(hint)
	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 24)
	_counter.add_theme_color_override("font_color", UITheme.TAN)
	_counter.position = Vector2(20, 680)
	add_child(_counter)
	var keys := Label.new()
	keys.text = "<  >  turn pages  ·  Esc close"
	keys.add_theme_font_size_override("font_size", 22)
	keys.add_theme_color_override("font_color", UITheme.TAN)
	keys.position = Vector2(1010, 684)
	add_child(keys)
	var prev := _arrow("<", Vector2(330, 330), func(): turn(-1))
	var next := _arrow(">", Vector2(902, 330), func(): turn(1))
	add_child(prev)
	add_child(next)
	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.position = Vector2(1180, 8)
	close_btn.pressed.connect(close)
	add_child(close_btn)
	_render()

func turn(d: int) -> void:
	index = clampi(index + d, 0, pages.size() - 1)
	_render()

func close() -> void:
	queue_free()

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	match event.keycode:
		KEY_LEFT, KEY_A: turn(-1)
		KEY_RIGHT, KEY_D: turn(1)
		KEY_ESCAPE: close()
		_: return
	get_viewport().set_input_as_handled()

func _render() -> void:
	for n in [_center, _side_l, _side_r]:
		if n:
			n.queue_free()
	_center = _card(pages[index], SCALE)
	_center.position = Vector2(640 - CARD_SIZE.x * SCALE / 2, 36)
	_side_l = null
	_side_r = null
	if index > 0:
		_side_l = _side(pages[index - 1], Vector2(90, 150), -0.12, -1)
	if index < pages.size() - 1:
		_side_r = _side(pages[index + 1], Vector2(970, 150), 0.12, 1)
	add_child(_center)
	_counter.text = "Card %d / %d" % [index + 1, pages.size()]

func _side(page: Dictionary, pos: Vector2, rot: float, dir: int) -> Control:
	var c := _card(page, 1.5)
	c.position = pos
	c.rotation = rot
	c.modulate = Color(0.7, 0.65, 0.6)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			turn(dir))
	add_child(c)
	return c

func _card(page: Dictionary, k: float) -> Control:
	var root := Control.new()
	root.size = CARD_SIZE * k
	root.pivot_offset = root.size / 2
	var tex := TextureRect.new()
	tex.texture = Art.tex("res://Assets/Rules/rule-card-%s.png" % page.suit)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex.size = root.size
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tex)
	var title := Label.new()
	title.text = page.title
	title.add_theme_font_size_override("font_size", int(13 * k))
	title.add_theme_color_override("font_color", UITheme.CREAM)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.position = TITLE_BOX.position * k
	title.size = TITLE_BOX.size * k
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.scroll_active = false
	body.fit_content = false
	body.position = TEXT_BOX.position * k
	body.size = TEXT_BOX.size * k
	body.add_theme_font_size_override("normal_font_size", int(7.4 * k))
	body.add_theme_color_override("default_color", Color(INK))
	body.add_theme_constant_override("line_separation", roundi(-0.6 * k))  # int() made the 1.5x previews 0, so their text overran the box
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := int(9 * k)
	body.text = str(page.text).replace("{icon}", str(icon))
	root.add_child(body)
	return root

func _arrow(text: String, pos: Vector2, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 40)
	b.custom_minimum_size = Vector2(48, 64)
	b.position = pos
	b.pressed.connect(action)
	return b

# ---- content --------------------------------------------------------------------------------------

static func _c(color: String, text: String) -> String:
	return "[color=#%s]%s[/color]" % [color, text]

static func _b(text: String) -> String:
	return _c(RED, text)

static func _die(face: int) -> String:
	return "[img={icon}x{icon}]res://Assets/dice/faces_128px/white_%d.png[/img]" % face

static func _trait(t: String) -> String:
	return "[img={icon}x{icon}]res://Assets/Monsters/traits/trait-%s.png[/img]" % t

## The rule pages, with every number taken from cfg (public so tests can check them).
## Which number of dice is better for which targets, worked out from the catch rules and config
## (KAN-048: the old fixed text said "2 dice for 6-8", but 2 dice win for every target from 6 up).
static func dice_tip(cfg: GameConfig) -> String:
	var one := []
	var two := []
	for v in range(2, 11):
		var ctx := CatchRules.context(cfg, v)
		var p1 := CatchRules.success_probability(1, ctx)
		var p2 := CatchRules.success_probability(2, ctx)
		(one if p1 >= p2 else two).append(v)
	var span := func(a: Array) -> String:
		if a.is_empty():
			return ""
		var top := "10 and J Q K" if a[-1] == 10 else str(a[-1])
		return str(a[0]) if a.size() == 1 and a[0] != 10 else "%d-%s" % [a[0], top] if a[0] != a[-1] else top
	var parts := []
	if not one.is_empty():
		parts.append("1 die is best for %s" % span.call(one))
	if not two.is_empty():
		parts.append("2 dice for %s" % span.call(two))
	return ", ".join(parts) + "."

static func build_pages(cfg: GameConfig) -> Array:
	var hand := cfg.num("player.hand_size")
	var attempts := cfg.num("player.catch_attempts")
	var act_attempts := ""  # Acts that override the catch attempts, e.g. " (2 in Act 1)"
	for a in cfg.act_count():
		var n := int(cfg.act(a).get("catch_attempts", -1))
		if n >= 0 and n != attempts:
			act_attempts += " (%d in Act %d)" % [n, a + 1]
	var hp := cfg.num("player.max_health")
	var gold_x := cfg.num("rewards.point_gold_multiplier")
	var crit_faces: Array = cfg.balance("catch.one_die_critical_faces")
	var crit := " or ".join(crit_faces.map(func(f): return str(int(f))))
	var fix_max := cfg.num("card_play.fix_max_rank")
	var nudge_min := cfg.num("card_play.sharpen_nudge_min_value")
	var guard_div := cfg.num("card_play.guard_divisor")
	var mend_base := cfg.num("card_play.mend_base")
	var mend_div := cfg.num("card_play.mend_divisor")
	var fierce := cfg.num("traits.fierce_bonus_damage")
	var armor := cfg.num("traits.armored_catches")
	var dmg: Dictionary = cfg.balance("cards.monster_damage")
	var rest_pct := roundi(float(cfg.balance("rest.heal_fraction")) * 100)
	var face_val := int(cfg.balance("cards.numeric_value.K"))
	var ace_val := int(cfg.balance("cards.numeric_value.A"))
	var pages := []
	pages.append({"title": "THE GOAL", "suit": "spades", "text":
		"Catch Monsters with dice and cards.\n\n" +
		"Cross " + _b("3 Acts") + ". Each Act is a map of paths that ends in a " + _b("Boss") + ". Catch the " + _b("Joker") + " at the end of Act 3 to win.\n\n" +
		"Every Monster card has a " + _b("number") + " (what you need to roll) and a " + _b("suit") + " (its trait).\n\n" +
		"Caught Monsters score " + _b("points") + ". Points become gold (x%d) after each fight.\n\n" % gold_x +
		"You have " + _b("%d health" % hp) + ". At 0 the run is over."})
	pages.append({"title": "YOUR TURN", "suit": "clubs", "text":
		"1. Monsters show their attack.\n" +
		"2. Draw up to " + _b("%d cards" % hand) + ".\n" +
		"3. You get " + _b("%d catch attempts" % attempts) + act_attempts + ":\n" +
		"   - click a Monster\n   - roll 1 or 2 dice\n   - play cards to bend the dice\n   - " + _b("CATCH!") + "\n" +
		"4. " + _b("End Turn") + ": every Monster still standing hits you. Block soaks damage first.\n" +
		"5. Your hand is discarded and new Monsters step up.\n\n" +
		"Catch them all to win the fight.\n" +
		_c(BLUE, "Keys: 1 / 2 roll · Space catch · E end turn · Tab target · Esc menu")})
	pages.append({"title": "CATCHING", "suit": "hearts", "text":
		"A catch works if:\n\n" +
		_b("EXACT") + " - the dice add up to the Monster's number. J Q K count as %d.\n\n" % face_val +
		_b("CRITICAL") + " - one die shows " + crit + "  " + _die(int(crit_faces[0])) + "\n\n" +
		_b("CRITICAL") + " - two dice show doubles  " + _die(3) + _die(3) + "\n\n" +
		_b("Aces") + " can only be caught with a Critical.\n\n" +
		"Tip: " + dice_tip(cfg) + " The odds are shown before you roll."})
	pages.append({"title": "YOUR CARDS", "suit": "diamonds", "text":
		"Each card is played once, as " + _b("one") + " of:\n\n" +
		_b("FIX") + " (2-%d): set a die to the card's number. An " % fix_max + _b("Ace") + " sets any face.\n" +
		(_b("SHIFT") + " (2-%d): or move a die up or down by the card's number (it stays 1-6).\n" % fix_max if CardPlay.can_shift(Card.from_code("2C"), cfg) else "") +
		"A card that would catch the target glows.\n\n" +
		"or its " + _b("suit power") + ":\n" +
		_c(BLUE, "♠ Sharpen") + ": reroll a die. %d+: may nudge a die by 1 instead.\n" % nudge_min +
		_c(BLUE, "♣ Guard") + ": block = value / %d\n" % guard_div +
		_c(RED, "♥ Mend") + ": heal %d + value / %d\n" % [mend_base, mend_div] +
		_c(RED, "♦ Loot") + ": gold = value\n\n" +
		"J Q K are worth %d, A is %d. Cursed cards can't be played." % [face_val, ace_val]})
	pages.append({"title": "MONSTERS", "suit": "spades", "text":
		"A Monster's suit is its trait:\n\n" +
		_trait("fierce") + " " + _c(BLUE, "♠ Fierce") + ": +%d damage\n" % fierce +
		_trait("armored") + " " + _c(BLUE, "♣ Armored") + ": catch it %d times\n" % armor +
		_trait("regenerate") + " " + _c(RED, "♥ Regenerate") + ": while it stands, your last catch escapes (one per turn)\n" +
		_trait("treasure") + " " + _c(RED, "♦ Treasure") + ": gold equal to its value\n\n" +
		"Act 1 has only Fierce and Treasure. " + _b("Elites") + " are J, Q or K with a second trait.\n\n" +
		"Attack: 2-5 hit for %d, 6-9 for %d, 10-K for %d, A for %d." % [int(dmg["2"]), int(dmg["6"]), int(dmg["10"]), int(dmg["A"])]})
	pages.append({"title": "THE MAP", "suit": "clubs", "text":
		_b("FIGHT") + ": gold, then pick a card.\n" +
		_b("ELITE") + ": tougher. Adds a Relic.\n" +
		_b("REST") + ": heal %d%% or upgrade a card.\n" % rest_pct +
		_b("SHOP") + ": cards, Relics, healing, card removal and upgrades.\n" +
		_b("TREASURE") + ": a Relic, gold or a rare card.\n" +
		_b("BOSS") + ": ends the Act. Pick 1 of 3 Relics, heal to full.\n\n" +
		_b("Upgrade") + " = +1 rank, or change a card's suit.\n\n" +
		_b("Relics") + " are lasting bonuses. Rare ones turn up from Act 2, and you never get two of the same kind. Hover them to read them."})
	var boss_text := ""
	for i in cfg.act_count():
		var d := Bosses.get_def(cfg, Bosses.for_act(cfg, i))
		boss_text += _b("%s" % d.name) + " (Act %d, catch %dx): %s\n\n" % [i + 1, int(d.catch_health), d.get("text", "")]
	pages.append({"title": "BOSSES", "suit": "hearts", "text":
		boss_text + "A Boss fights you alone, one on one. Every try at it costs you health, hit or miss."})
	# §13 companions, from data/companions.json (the 2-6 band; higher ranks are stronger).
	var comp := ""
	for i in Card.SUIT_LETTERS.size():
		var d := Companions.get_def(cfg, "2" + Card.SUIT_LETTERS[i])
		var forms: Dictionary = cfg.get_value("companions.suits.%s.forms" % Card.SUIT_LETTERS[i], {})
		var chain := " → ".join(PackedStringArray(["low", "mid", "high"].map(func(b): return str(forms.get(b, d.family)))))
		comp += _c(BLUE if i < 2 else RED, "%s %s" % [Card.SUIT_SYMBOLS[i], chain]) + ": " + d.text + "\n"
	pages.append({"title": "COMPANIONS", "suit": "diamonds", "text":
		"After a fight you may " + _b("keep one caught Monster") + " as a companion. Team of " +
		_b(str(Companions.slots(cfg))) + "; when it is full, one leaves.\n\n" +
		"Its " + _b("suit") + " gives the ability:\n" + comp + "\n" +
		"Ranks 7-10 and J-A " + _b("evolve") + " into stronger forms. Each fight won gives XP: every %d XP is " % Companions.xp_per_level(cfg) +
		_b("+1 rank") + ". You can also " + _b("train") + " one at a Rest.\n" +
		"An " + _b("Ace") + " keeps growing: every %d XP is a " % Companions.xp_per_star(cfg) + _b("Mastery star") +
		" (up to %d), each a small boost." % Companions.max_stars(cfg)})
	# §14 progression between runs, from data/meta.json.
	var tx: Dictionary = cfg.get_value("meta.trainer.xp", {})
	var ch_names := Meta.challenge_levels(cfg).map(func(c): return str(c.name))
	pages.append({"title": "PROGRESSION", "suit": "spades", "text":
		"Every run, won or lost, earns " + _b("Trainer XP") + ": %d per fight, +%d per Elite, +%d per boss, +%d per evolution, +%d for a victory.\n\n" % [
			int(tx.get("encounter", 0)), int(tx.get("elite", 0)), int(tx.get("boss", 0)), int(tx.get("evolution", 0)), int(tx.get("victory", 0))] +
		_b("Trainer levels") + " unlock perks for later runs: a " + _b("starter companion") + " (a family you have kept), gold, health and a Relic.\n\n" +
		"The " + _b("Bestiary") + " (title screen) records every Monster you catch. " + _b("Milestones") + " give bonus Trainer XP.\n\n" +
		"Win to unlock " + _b("Challenge levels") + " (%s): harder runs that pay more XP." % ", ".join(PackedStringArray(ch_names))})
	return pages
