## Minimal functional screens for map / reward / shop / rest / treasure / victory / defeat, so a full
## run is playable while the real screens are built (KAN-020, KAN-021, KAN-022 replace these).
class_name PlaceholderScreen
extends RefCounted

static func build(game: Node, run: Run) -> Control:
	var root := Control.new()
	var panel := PanelContainer.new()
	panel.position = Vector2(340, 80)
	panel.custom_minimum_size = Vector2(600, 0)
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var p := run.player
	_label(v, "%s  ·  Act %d" % [run.screen.to_upper(), run.act_index + 1], 44, Color("ffd35a"))
	_label(v, "Health %d/%d · Gold %d · Deck %d · Relics %d" % [p.health, p.max_health, p.gold, p.deck.size(), p.relics.size()], 24)
	var done := func(): game.show_current()
	match run.screen:
		"map":
			for id in run.available_nodes():
				var n: Dictionary = run.map.node(id)
				_btn(v, "Floor %d: %s" % [n.row + 1, n.type.capitalize()], func(): run.enter_node(id); done.call())
		"reward":
			_label(v, "+%d gold%s" % [run.reward.gold, ("  ·  relic: " + Relics.get_def(run.cfg, run.reward.relic).name) if run.reward.relic != "" else ""], 26)
			for code in run.reward.card_choices:
				_btn(v, "Take " + Card.from_code(code).label(), func(): run.take_reward(code); done.call())
			_btn(v, "Skip", func(): run.take_reward(""); done.call())
		"shop":
			for i in run.shop.cards.size():
				var it: Dictionary = run.shop.cards[i]
				_btn(v, "%s – %d gold%s" % [Card.from_code(it.code).label(), it.price, " (sold)" if it.sold else ""], func(): run.shop_buy("card", i); done.call())
			for i in run.shop.relics.size():
				var it: Dictionary = run.shop.relics[i]
				_btn(v, "%s – %d gold%s" % [Relics.get_def(run.cfg, it.id).name, it.price, " (sold)" if it.sold else ""], func(): run.shop_buy("relic", i); done.call())
			_btn(v, "Heal %d – %d gold" % [run.cfg.num("shop.heal_amount"), run.cfg.num("shop.heal_price")], func(): run.shop_buy("heal", 0); done.call())
			_btn(v, "Leave", func(): run.leave_node(); done.call())
		"rest":
			_btn(v, "Heal %d" % Services.rest_heal_amount(run.cfg, p), func(): run.rest("heal"); done.call())
			for c in p.deck:
				if c.can_rank_up():
					_btn(v, "Upgrade %s → +1 rank" % c.label(), func(): run.rest("upgrade", c.uid, "rank"); done.call())
		"treasure":
			_label(v, "You found: " + str(run.treasure), 24)
			_btn(v, "Continue", func(): run.leave_node(); done.call())
		"victory", "defeat":
			for k in run.summary():
				_label(v, "%s: %s" % [k.capitalize(), str(run.summary()[k])], 24)
			_btn(v, "New Run", func(): game.new_run(randi() % 1000000))
	return root

static func _label(parent: Control, text: String, size := 26, color := Color("f6dcaf")) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)

static func _btn(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
