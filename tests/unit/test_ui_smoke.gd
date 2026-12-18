extends TestCase
## Drives the real UI (Game root + screens) headless through a run: map → combat → reward → map.

func test_game_flow() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	tree.root.add_child(game)
	assert_true(game.run != null, "run created")
	assert_eq(game.run.screen, "map")
	game.run.enter_node(game.run.available_nodes()[0])
	game.show_current()
	var screen = game.current
	assert_true(screen.combat != null, "combat screen shown")
	var c: Combat = screen.combat
	for turn in 30:
		if c.is_over():
			break
		while c.attempts_left > 0 and not c.is_over() and not c.lineup.is_empty():
			screen._handle(c.select_target(c.lineup[0].id))
			screen._handle(c.roll(1))
			screen.rolling = false
			screen.selected_card_uid = c.piles.hand[0].uid if not c.piles.hand.is_empty() else -1
			screen._refresh()
			c.dice = [6]
			screen._handle(c.confirm())
		if not c.is_over():
			screen._handle(c.end_turn())
	assert_true(c.is_over())
	game.run.finish_combat()
	game.show_current()
	assert_eq(game.run.screen, "reward")
	game.run.take_reward("")
	game.show_current()
	assert_eq(game.run.screen, "map")
	game.queue_free()

func test_every_placeholder_screen_builds() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for where in ["shop", "rest", "treasure", "reward", "boss", "victory", "defeat"]:
		var game = load("res://scenes/main.tscn").instantiate()
		game.skip_title = true
		tree.root.add_child(game)
		DebugJump.go(game, game.run, where)
		game.show_current()
		assert_true(game.current != null, where)
		game.queue_free()

func test_map_screen_buttons_match_reachability() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	tree.root.add_child(game)
	var screen = game.current
	assert_eq(screen.buttons.size(), game.run.map.nodes.size(), "a button per node")
	var avail: Array = game.run.available_nodes()
	for id in screen.buttons:
		assert_eq(screen.buttons[id].disabled, not avail.has(id), "node %d" % id)
	screen._enter(avail[0])
	assert_eq(game.run.screen, "combat")
	game.queue_free()

func _game_at(where: String):
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	DebugJump.go(game, game.run, where)
	game.show_current()
	return game

func test_shop_screen_buys_and_upgrades() -> void:
	var game = _game_at("shop")
	var run: Run = game.run
	run.player.gold = 500
	var s = game.current
	s._refresh()
	s._act(run.shop_buy("card", 0))
	assert_eq(run.player.deck.size(), 6)
	var c: Card = run.player.deck[0]
	var before := c.rank
	s._upgrade_choice(c, func(card, mode, suit): return run.shop_buy("upgrade", card.uid, mode, suit))
	# the overlay's first action button is "+1 rank"
	var shade: ColorRect = s.get_child(s.get_child_count() - 1)
	var btn: Button = shade.get_child(0).get_child(2)
	btn.pressed.emit()
	assert_eq(c.rank, before + 1)
	s._ok(run.leave_node())
	assert_eq(run.screen, "map")
	game.queue_free()

func test_rest_and_reward_screens() -> void:
	var game = _game_at("rest")
	game.run.player.health = 10
	game.current._ok(game.run.rest("heal"))
	assert_eq(game.run.player.health, 10 + int(game.run.player.max_health * 0.3))
	assert_eq(game.run.screen, "map")
	game.queue_free()
	game = _game_at("reward")
	var code: String = game.run.reward.card_choices[0]
	game.current._ok(game.run.take_reward(code))
	assert_eq(game.run.player.deck.size(), 6)
	assert_eq(game.run.screen, "map")
	game.queue_free()

## KAN-104: a Boss reward shows its relics; Take adds one, and the card pick waits for it.
func test_boss_relic_choice_on_reward_screen() -> void:
	var game = _game_at("reward")
	var run: Run = game.run
	run.reward.relic_choices = ["whetstone", "iron_hide", "steady_hand"]
	game.show_current()
	var s = game.current
	assert_eq(run.take_reward(""), "choose a relic first")
	for id in run.reward.relic_choices:
		assert_true(s.find_child("RelicChoice_" + id, true, false) != null, id)
	# KAN-107: the border shows the rarity – common green, uncommon blue, rare purple.
	var want := {"whetstone": Color("7ed957"), "iron_hide": Color("5aa9ff"), "steady_hand": Color("c77dff")}
	for id in want:
		var box: StyleBoxFlat = s.find_child("RelicChoice_" + id, true, false).get_theme_stylebox("panel")
		assert_eq(box.border_color, want[id], id)
	assert_false(s.find_children("*", "Button", true, false).any(func(x): return x.text == "Continue"), "the draft waits for the relic")
	var take: Button = s.find_child("RelicChoice_iron_hide", true, false).find_children("*", "Button", true, false)[0]
	take.pressed.emit()
	assert_true(run.player.has_relic("iron_hide"))
	assert_false(run.player.has_relic("whetstone"))
	assert_true(game.current.find_child("RelicChoice_whetstone", true, false) == null, "the offer closes")
	assert_true(game.current.find_children("*", "Button", true, false).any(func(x): return x.text == "Continue"), "then the draft")
	assert_eq(run.take_reward(""), "")
	game.queue_free()

## KAN-065: a Rest upgrade ends the Rest; the map must follow (it used to leave an empty screen).
func test_rest_upgrade_through_the_ui_moves_on_to_the_map() -> void:
	var game = _game_at("rest")
	var card: Card = game.run.player.deck[0]
	var old_rank := card.rank
	_live_buttons(game.current, "UPGRADE\n\n+1 rank, or change suit,\non one card")[0].pressed.emit()
	game.current._upgrade_choice(card, func(c, mode, suit): return game.run.rest("upgrade", c.uid, mode, suit))
	var plus: Array = _live_buttons(game.current, "+1 rank  →  " + Card.new(old_rank + 1, card.suit).label())
	assert_eq(plus.size(), 1, "the +1 rank button")
	plus[0].pressed.emit()
	assert_eq(card.rank, old_rank + 1)
	assert_eq(game.run.screen, "map")
	assert_eq(game.current.get_script().resource_path, "res://scripts/ui/map_screen.gd", "the map is on screen")
	game.queue_free()

## KAN-065: a failed shop action still refreshes in place (the shop stays open).
func test_shop_refresh_stays_on_the_shop() -> void:
	var game = _game_at("shop")
	var shop = game.current
	shop._act(game.run.shop_buy("heal", 0))
	assert_eq(game.current, shop, "same shop screen")
	assert_eq(game.run.screen, "shop")
	game.queue_free()

func test_title_screen_starts_runs() -> void:
	SaveGame.clear()  # with a save, New Run asks first (KAN-045)
	var game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	assert_true(game.run == null, "no run until the player starts one")
	game.current.seed_edit.text = "1234"
	game.current.start_seeded()
	assert_eq(game.run.seed_value, 1234)
	assert_eq(game.run.screen, "map")
	game.show_title()
	assert_true(game.current.seed_edit != null, "back on the title")
	game.queue_free()

func test_summary_screen_new_run() -> void:
	var game = _game_at("defeat")
	assert_eq(game.run.screen, "defeat")
	var old = game.run
	game.new_run(77)
	assert_true(game.run != old)
	assert_eq(game.run.screen, "map")
	game.queue_free()

func _key(screen, code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	screen._unhandled_key_input(ev)

func test_combat_keyboard_and_need_text() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = s.combat
	var first: int = c.target_id
	_key(s, KEY_TAB)
	assert_ne(c.target_id, first, "Tab changes target")
	_key(s, KEY_2)
	assert_eq(c.dice.size(), 2, "2 rolls two dice")
	s.rolling = false
	var attempts := c.attempts_left
	_key(s, KEY_SPACE)
	assert_eq(c.attempts_left, attempts - 1, "Space catches")
	for m in c.lineup:
		assert_true(s.need_text(m).begins_with("need") or s.need_text(m).begins_with("Critical"))
	game.queue_free()

func test_need_text_for_joker_is_critical_only() -> void:
	var cfg := GameConfig.default_config()
	var run := Run.start(cfg, 5)
	run.act_index = 2
	run.current_node = run.map.rows[6][0]
	run.encounter_def = Bosses.encounter_def(cfg, run.rng, 2)
	run._start_combat()
	var g = load("res://scenes/main.tscn").instantiate()
	g.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(g)
	g.run = run
	g.show_current()
	var joker: Monster = run.combat.lineup.filter(func(m): return m.is_boss)[0]
	assert_true(g.current.need_text(joker).begins_with("Critical"), g.current.need_text(joker))
	g.queue_free()

## KAN-107 playtest: the Joker's RULE BREAK text ran into the boss caption ("Critical: 6 or doubles or
## 5 + heads", "⚔ 4 per try"). Every rule break × relic setup (Lucky Coin lengthens the caption, a
## second relic changes the seal) × catches left: the rule box overlaps nothing and stays on screen.
func test_rule_break_box_clear_of_boss_caption_and_seal() -> void:
	pending = true
	var cfg := GameConfig.default_config()
	var checked := 0
	for relics in [[], ["lucky_coin"], ["loaded_die", "lucky_coin"], ["hourglass", "whetstone", "lucky_coin"]]:
		var run := Run.start(cfg, 5)
		for id in relics:
			Relics.acquire(cfg, run.player, id)
		run.act_index = 2
		run.current_node = run.map.rows[6][0]
		run.encounter_def = Bosses.encounter_def(cfg, run.rng, 2)
		run._start_combat()
		var g = load("res://scenes/main.tscn").instantiate()
		g.skip_title = true
		g.autosave = false
		(Engine.get_main_loop() as SceneTree).root.add_child(g)
		g.run = run
		g.show_current()
		var s = g.current
		var c: Combat = run.combat
		var joker: Monster = c.lineup.filter(func(m): return m.is_boss)[0]
		var rules: Array = Bosses.get_def(cfg, "joker").rule_breaks
		for rb in rules:
			for left in range(1, 7):
				for k in c.base_mods:  # as Bosses._rule_break: reset, then this rule's mods
					c.mods[k] = c.base_mods[k] if not (c.base_mods[k] is Array) else c.base_mods[k].duplicate()
				for k in rb.mods:
					var v = rb.mods[k]
					c.mods[k] = int(c.mods[k]) + int(v) if (v is int or v is float) and c.mods.has(k) and not (c.mods[k] is bool) else v
				c.active_rule = rb
				joker.catches_needed = left
				s._refresh()
				await g.get_tree().process_frame
				await g.get_tree().process_frame
				var box: Rect2 = s.rule_panel.get_global_rect()
				var what := "%s / %s / %d left" % [rb.id, str(relics), left]
				assert_true(s.rule_panel.visible, what)
				assert_true(Rect2(0, 0, 1280, 720).encloses(box), "on screen: %s %s" % [what, box])
				assert_true(box.end.y <= 372.0, "above the dice tray: %s %s" % [what, box])
				for ctl in s.lineup_box.find_children("*", "Control", true, false):
					if ctl.is_visible_in_tree() and not ctl.is_queued_for_deletion() and ctl.get_global_rect().has_area():
						assert_false(box.intersects(ctl.get_global_rect()), "rule box %s overlaps %s %s (%s)" % [box, ctl.get_class(), ctl.get_global_rect(), what])
				var seal = s.get_node_or_null("SealPanel")
				if seal:
					assert_false(box.intersects(seal.get_global_rect()), "overlaps the seal: %s" % what)
				checked += 1
		g.queue_free()
		await (Engine.get_main_loop() as SceneTree).process_frame
	assert_eq(checked, 4 * 6 * 6)
	done()

## KAN-107: the Joker seals a card and a relic (two cards without relics): the seal box shows both,
## on screen, left of the ? / Menu buttons and above the dice tray.
func test_joker_seal_box_shows_both_seals() -> void:
	pending = true
	var cfg := GameConfig.default_config()
	for relics in [["loaded_die", "hourglass"], []]:
		var run := Run.start(cfg, 5)
		for id in relics:
			Relics.acquire(cfg, run.player, id)
		run.act_index = 2
		run.current_node = run.map.rows[6][0]
		run.encounter_def = Bosses.encounter_def(cfg, run.rng, 2)
		run._start_combat()
		var g = load("res://scenes/main.tscn").instantiate()
		g.skip_title = true
		g.autosave = false
		(Engine.get_main_loop() as SceneTree).root.add_child(g)
		g.run = run
		g.show_current()
		await g.get_tree().process_frame
		await g.get_tree().process_frame
		var s = g.current
		assert_eq(run.combat.seals.size(), 2, str(relics))
		var panel: Control = s.get_node("SealPanel")
		var labels: Array = panel.find_children("*", "Label", true, false).map(func(l): return l.text)
		for seal in run.combat.seals:
			assert_true(labels.has(str(seal.label)), "%s shown in %s" % [seal.label, labels])
		assert_eq(panel.find_children("RedX", "", true, false).size(), 2, "both crossed out")
		var r: Rect2 = panel.get_global_rect()
		assert_true(r.end.x <= 1128.0 and r.end.y <= 372.0 and r.position.y >= 0.0, "on screen, clear of the tray: %s" % r)
		g.queue_free()
		await (Engine.get_main_loop() as SceneTree).process_frame
	done()

## KAN-109 playtest: a cursed card (skull overlay) didn't say what it was. Cursed and sealed hand
## cards carry a CURSED / SEALED tag inside the card and a tooltip that explains it.
func test_cursed_and_sealed_cards_are_tagged_and_explained() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = game.run.combat
	var hand: Array = c.piles.hand
	assert_true(hand.size() >= 3, "three cards in hand")
	hand[0].cursed = true
	var seal := {"kind": "suit", "id": hand[1].suit, "label": "x"}
	c.seals = [seal]
	c.seal = seal
	hand[2].cursed = true  # may also be of the sealed suit: both tags then
	s._refresh()
	var views := {}
	for v in s.hand_box.get_children():
		if not v.is_queued_for_deletion():
			views[v.payload.uid] = v
	var tags = func(v): return v.get_children().filter(func(ch): return ch.name.begins_with("Tag")).map(func(ch): return ch.get_child(0).text)
	var v0 = views[hand[0].uid]
	if not c.card_sealed(hand[0]):
		assert_eq(tags.call(v0), ["CURSED"])
	assert_true(v0.tooltip_text.begins_with("CURSED by") or v0.tooltip_text.contains("CURSED by"), v0.tooltip_text)
	var v1 = views[hand[1].uid]
	assert_true(tags.call(v1).has("SEALED"), str(tags.call(v1)))
	assert_true(v1.tooltip_text.contains("SEALED by"), v1.tooltip_text)
	var v2 = views[hand[2].uid]
	assert_true(tags.call(v2).has("CURSED"))
	assert_eq(tags.call(v2).has("SEALED"), c.card_sealed(hand[2]), "both tags when cursed and sealed")
	for v in views.values():
		var card_r := Rect2(Vector2.ZERO, v.custom_minimum_size)
		for ch in v.get_children():
			if ch.name.begins_with("Tag"):
				assert_true(card_r.encloses(Rect2(ch.position, ch.size)), "tag inside the card: %s in %s" % [Rect2(ch.position, ch.size), card_r])
				assert_eq(ch.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip still reachable")
	var clean := hand.filter(func(x): return not x.cursed and not c.card_sealed(x))
	for x in clean:
		assert_eq(tags.call(views[x.uid]), [], "no tag on a playable card")
	game.queue_free()

## KAN-111 playtest: an A♠ with Whetstone offered 9+ plays; in two columns they grew up over End Turn
## and the dice. Every card kind × every roll × targets × relic setups × hand sizes, with a nudging
## companion and the Loaded Die: the options stay on screen, below the dice tray and the End Turn
## column, right of the hand, and never over a visible nudge / Loaded Die button.
func test_card_options_never_cover_dice_buttons_or_hand() -> void:
	pending = true
	var game = _game_with_team(["8S"], "combat")
	var s = game.current
	var c: Combat = game.run.combat
	var cfg: GameConfig = game.run.cfg
	s._handle(c.select_target(c.lineup[0].id))
	c.roll(2)
	s.rolling = false
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var screen := Rect2(0, 0, 1280, 720)
	var tray := Rect2(s.PLAY_X + 10, 372, 700, 168)
	var column: Array = [s.btn_roll1, s.btn_roll2, s.btn_catch, s.btn_end].map(func(b): return b.get_global_rect())
	var fillers := ["5D", "9H", "7C", "2D"]
	var cards := ["AS", "2S", "3S", "5S", "KS", "9H", "4D", "7C"]
	var checked := 0
	var most := 0
	for relic_set in [[], ["whetstone", "lucky_coin", "loaded_die"]]:
		for r in relic_set:
			Relics.acquire(cfg, game.run.player, r)
		Relics.apply_to_combat(cfg, c)
		c.relic_uses["loaded_die"] = 1 if relic_set.has("loaded_die") else 0
		game.run.player.health = game.run.player.max_health  # longest label: "Mend +N HP (full health)"
		for hand_n in [1, 4]:
			for code in cards:
				for need in [6, 2]:
					c.target().value_override = need
					for nd in [1, 2]:
						for a in range(1, 7):
							for b in range(1, 7):
								if nd == 1 and b > 1:
									continue
								c.dice = [a] if nd == 1 else [a, b]
								var card := Card.from_code(code)
								c.piles.hand.clear()
								for i in hand_n - 1:
									c.piles.hand.append(Card.from_code(fillers[i]))
								c.piles.hand.append(card)
								s.selected_card_uid = card.uid
								s.pending_play = {}
								s._refresh()
								var n: int = s.options_box.get_child_count()
								most = maxi(most, n)
								var box := Rect2(s.options_box.position, s.options_box.size)
								var what := "%s dice %s need %d hand %d relics %s: %d options %s" % [code, str(c.dice), need, hand_n, str(relic_set), n, box]
								assert_true(n > 0, what)
								assert_true(screen.encloses(box), "on screen: " + what)
								assert_false(box.intersects(tray), "over the dice tray: " + what)
								for r in column:
									assert_false(box.intersects(r), "over Roll/Catch/End Turn %s: %s" % [r, what])
								var hand_right: float = s.hand_box.position.x + hand_n * 96.0 + (hand_n - 1) * float(s.hand_box.get_theme_constant("separation"))
								assert_true(box.position.x >= hand_right, "over the hand (right edge %d): %s" % [hand_right, what])
								for ctl in [s.nudge_box, s.btn_relic]:
									if ctl.visible:
										assert_false(box.intersects(Rect2(ctl.position, ctl.get_combined_minimum_size().max(ctl.size))), "over a visible %s: %s" % [ctl.name, what])
								checked += 1
	assert_eq(most, 11, "the worst case (A♠, Whetstone, two dice) was covered")
	# Real layout once more for the worst case with a full hand: rects after the containers sort.
	c.target().value_override = 6
	c.dice = [1, 2]
	var ace := Card.from_code("AS")
	c.piles.hand.clear()
	for i in 3:
		c.piles.hand.append(Card.from_code(fillers[i]))
	c.piles.hand.append(ace)
	s.selected_card_uid = ace.uid
	s._refresh()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var box: Rect2 = s.options_box.get_global_rect()
	for v in s.hand_box.get_children():
		if not v.is_queued_for_deletion():
			assert_false(box.intersects(v.get_global_rect()), "over hand card %s vs %s" % [v.get_global_rect(), box])
	for dv in s.dice_views:
		if dv.visible:
			assert_false(box.intersects(dv.get_global_rect()), "over a die")
	assert_true(checked > 2000, "%d layouts" % checked)
	game.queue_free()
	done()

## KAN-113 playtest: catching every Monster on the board while more wait in the encounter deck left an
## empty board and no word on what to do. The board says how many arrive next turn, End Turn glows,
## and ending the turn brings them in.
func test_board_cleared_with_monsters_waiting() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = game.run.combat
	assert_false(c.encounter_deck.is_empty(), "this fight has Monsters waiting")
	var waiting := c.encounter_deck.size()
	assert_eq(s.board_waiting(), 0, "board not empty yet")
	assert_true(s.btn_end.get_node_or_null("Glow") == null, "no glow while Monsters are on the board")
	while not c.lineup.is_empty():  # catch everything on the board
		var m: Monster = c.lineup[0]
		s._handle(c.select_target(m.id))
		c.roll(1)
		c.dice = [6]
		s._handle(c.confirm())
		c.attempts_left = 3
	s.rolling = false
	s._refresh()
	assert_false(c.is_over(), "not won: Monsters still waiting")
	assert_eq(s.board_waiting(), waiting)
	var is_note := func(x): return x is Label and x.text.begins_with("Board cleared!") and Modal._alive(x)
	var notes: Array = s.lineup_box.get_children().filter(is_note)
	assert_eq(notes.size(), 1, "a note where the Monsters were")
	assert_true(notes[0].text.contains("%d more Monster" % waiting), notes[0].text)
	assert_true(s.lbl_hint.text.contains("End Turn"), s.lbl_hint.text)
	assert_eq(s.lbl_target.text, "Board cleared!")
	assert_true(s.btn_end.get_node_or_null("Glow") != null, "End Turn glows")
	s._handle(c.end_turn())
	s._refresh()
	assert_false(c.lineup.is_empty(), "they came in")
	assert_eq(s.board_waiting(), 0)
	assert_true(s.btn_end.get_node_or_null("Glow") == null, "glow off again")
	assert_eq(s.lineup_box.get_children().filter(is_note).size(), 0)
	game.queue_free()

## KAN-114 playtest: the Joker's caption wrapped to five lines and ran under the dice tray. Every
## boss × relic setup (Lucky Coin lengthens it) × rule break × catches left × turn (the strike grows
## to two digits): the lineup stays above the tray, on screen, clear of the rule and seal boxes.
func test_boss_caption_above_tray_all_combinations() -> void:
	pending = true
	VFXSettings.set_all(false)  # KAN-124: measures the settled layout, not the Boss's entrance animation
	var cfg := GameConfig.default_config()
	var checked := 0
	for act in 3:
		for relics in [[], ["lucky_coin", "loaded_die"]]:
			var run := Run.start(cfg, 5)
			for id in relics:
				Relics.acquire(cfg, run.player, id)
			run.act_index = act
			run.current_node = run.map.rows[6][0]
			run.encounter_def = Bosses.encounter_def(cfg, run.rng, act)
			run._start_combat()
			var g = load("res://scenes/main.tscn").instantiate()
			g.skip_title = true
			g.autosave = false
			(Engine.get_main_loop() as SceneTree).root.add_child(g)
			g.run = run
			g.show_current()
			var s = g.current
			var c: Combat = run.combat
			var boss: Monster = c.lineup.filter(func(m): return m.is_boss)[0]
			var rules: Array = Bosses.get_def(cfg, boss.boss_id).get("rule_breaks", [{}])
			for rb in rules:
				for k in c.base_mods:
					c.mods[k] = c.base_mods[k] if not (c.base_mods[k] is Array) else c.base_mods[k].duplicate()
				if not rb.is_empty():
					for k in rb.mods:
						var v = rb.mods[k]
						c.mods[k] = int(c.mods[k]) + int(v) if (v is int or v is float) and c.mods.has(k) and not (c.mods[k] is bool) else v
					c.active_rule = rb
				for left in [6, 3, 1]:
					for turn in [1, 3, 5]:
						boss.catches_needed = left
						c.turn = turn
						s._refresh()
						await g.get_tree().process_frame
						await g.get_tree().process_frame
						var what := "%s %s rule %s, %d left, turn %d" % [boss.boss_id, str(relics), str(rb.get("id", "-")), left, turn]
						var others: Array = [s.rule_panel.get_global_rect() if s.rule_panel.visible else Rect2()]
						var seal = s.get_node_or_null("SealPanel")
						if seal:
							others.append(seal.get_global_rect())
						for ctl in s.lineup_box.find_children("*", "Control", true, false):
							if not Modal._alive(ctl) or not ctl.is_visible_in_tree():
								continue
							var r: Rect2 = ctl.get_global_rect()
							if not r.has_area():
								continue
							assert_true(r.end.y <= 370.0, "%s: %s %s reaches y %d (tray at 372)" % [what, ctl.get_class(), (ctl.text if ctl is Label else ""), r.end.y])
							assert_true(Rect2(0, 0, 1280, 720).encloses(r), "%s: off screen %s" % [what, r])
							for o in others:
								assert_false(o.has_area() and o.intersects(r), "%s: %s overlaps a side box" % [what, (ctl.text if ctl is Label else ctl.get_class())])
						checked += 1
			g.queue_free()
			await (Engine.get_main_loop() as SceneTree).process_frame
	assert_true(checked >= 2 * (1 + 1 + 6) * 9, "%d layouts" % checked)
	VFXSettings.set_all(true)
	done()

func test_juice_effects_spawn_and_clean_up() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = s.combat
	var m: Monster = c.lineup[0]
	var before: int = s.fx_layer.get_child_count()
	s._fly_to_score(m.id)
	s._flash(Color.RED)
	assert_eq(s.fx_layer.get_child_count(), before + 2, "ghost card + flash added")
	assert_eq(s._seen_hand.size(), c.piles.hand.size(), "hand cards registered for deal-in")
	c.select_target(c.lineup[0].id)
	s._render_controls()
	assert_true(s.btn_roll1.tooltip_text.contains("%"), "odds tooltip")
	game.queue_free()

## KAN-102: Catch on a one-die 5 with the Lucky Coin tosses the coin, waits for it to land, plays a
## pass or fail sound (not the plain critical / miss one), then shows the result.
func test_lucky_coin_flip_animation() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = s.combat
	c.mods.one_die_coin_critical_faces = [5]
	var m: Monster = null
	for x in c.lineup:
		if m == null and (x.is_ace() or x.value(game.cfg) != 5):
			m = x
	s._handle(c.select_target(m.id))
	s._handle(c.roll(1))
	s.rolling = false
	c.dice = [5]
	s._render_dice()
	assert_true(s.lbl_preview.text.contains("COIN FLIP (50%)"), s.lbl_preview.text)
	s._render_controls()
	assert_eq(s.btn_catch.text, "FLIP COIN!", "KAN-107: the button says it flips the coin")
	game.audio.history.clear()
	s._confirm()
	assert_true(s.rolling, "input waits while the coin is in the air")
	assert_true(s.fx_layer.find_child("LuckyCoin", false, false) != null, "coin sprite")
	assert_eq(game.audio.history, ["coin_flip"] as Array[String])
	await game.get_tree().create_timer(s.COIN_AIR + s.COIN_HOLD + 0.2).timeout
	assert_false(s.rolling)
	var landed: String = game.audio.history[1]
	assert_true(landed == "coin_heads" or landed == "coin_tails", str(game.audio.history))
	assert_false(game.audio.history.has("critical") or game.audio.history.has("curse"), "the coin's sound replaces them")
	for f in ["heads", "tails", "edge"]:
		assert_true(Art.coin(f) != null, f)
	game.queue_free()

func test_audio_events_and_settings() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = s.combat
	game.audio.history.clear()
	s._handle(c.select_target(c.lineup[0].id))
	s._handle(c.roll(1))
	s.rolling = false
	c.dice = [6]
	s._handle(c.confirm())
	assert_true(game.audio.history.has("roll"), "roll sound")
	assert_true(game.audio.history.has("critical"), "critical sound")
	var panel = SettingsPanel.open(game)
	var slider: HSlider = panel.find_child("music", true, false)
	slider.value = 0.25
	assert_near(float(Settings.get_value("music")), 0.25, 0.001)
	Settings.save_settings("user://test_settings.cfg")
	Settings.set_value("music", 0.9)
	Settings.load_settings("user://test_settings.cfg")
	assert_near(float(Settings.get_value("music")), 0.25, 0.001, "settings persist")
	Settings.load_settings()
	assert_true(game.settings_button.get_index() > game.current.get_index(), "settings button stays above screens")
	assert_true(game.help_button.get_index() > game.current.get_index(), "? button stays above screens")
	game.queue_free()

func test_palettes_post_fx_and_card_motion() -> void:
	var game = _game_at("map")
	assert_eq(game.palette_index, 1, "Act 1 palette on the map")
	game.run._begin_act(2)
	game.show_current()
	assert_eq(game.palette_index, 3, "Act 3 palette")
	game.show_title()
	assert_eq(game.palette_index, 0, "title palette")
	Settings.set_value("crt", false)
	game.apply_post_fx()
	assert_false(game.crt.visible, "CRT can be turned off")
	Settings.set_value("crt", true)
	game.apply_post_fx()
	assert_true(game.crt.visible)
	var cv := CardView.new().setup(Art.card(Card.from_code("5S")), 1.0, null)
	game.add_child(cv)
	cv._process(0.5)
	assert_ne(cv.content().rotation, 0.0, "idle sway")
	Settings.set_value("card_motion", false)
	cv._process(0.5)
	assert_eq(cv.content().rotation, 0.0, "sway off")
	Settings.load_settings()
	game.queue_free()

func test_rules_book_pages_follow_config() -> void:
	var cfg := GameConfig.default_config().duplicate_config()
	var pages := RulesBook.build_pages(cfg)
	assert_eq(pages.size(), 9)
	for p in pages:
		assert_true(p.title != "" and p.suit in ["spades", "clubs", "hearts", "diamonds"], p.title)
		assert_true(ResourceLoader.exists("res://Assets/Rules/rule-card-%s.png" % p.suit))
	assert_true(pages[1].text.contains("3 cards"), "default hand size shown")
	assert_true(pages[1].text.contains("(2 in Act 1)"), "Act 1 attempts override shown")
	cfg.set_value("balance.player.hand_size", 4)
	cfg.set_value("balance.player.catch_attempts", 2)
	pages = RulesBook.build_pages(cfg)
	assert_true(pages[1].text.contains("4 cards"), "hand size from config")
	assert_true(pages[1].text.contains("2 catch attempts"), "attempts from config")
	assert_true(pages[6].text.contains("The Joker"), "bosses listed from data")

func test_rules_book_opens_turns_and_closes() -> void:
	var game = _game_at("map")
	game.help_button.pressed.emit()
	var book = game.get_child(game.get_child_count() - 1)
	assert_true(book is RulesBook, "? opens the rules")
	assert_eq(book.index, 0)
	book.turn(1)
	book.turn(1)
	assert_eq(book.index, 2)
	book.turn(-5)
	assert_eq(book.index, 0, "clamped at first page")
	book.turn(99)
	assert_eq(book.index, book.pages.size() - 1, "clamped at last page")
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	book._unhandled_key_input(ev)
	assert_true(book.is_queued_for_deletion(), "Esc closes")
	game.queue_free()

## KAN-034: the game autosaves after actions; the title offers Continue, which resumes mid-combat.
func test_autosave_and_continue() -> void:
	SaveGame.clear()
	var tree := Engine.get_main_loop() as SceneTree
	var game = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game)
	assert_true(game.current.continue_button == null, "no Continue without a save")
	game.new_run(4321)
	game._process(0.0)
	assert_true(SaveGame.exists(), "a new run is saved")
	var run: Run = game.run
	run.enter_node(run.available_nodes()[0])
	game.show_current()  # combat screen starts the combat
	run.combat.select_target(run.combat.lineup[1].id)
	run.combat.roll(2)
	game._process(0.0)
	var fp := run.fingerprint()
	var dice: Array = run.combat.dice.duplicate()
	game.queue_free()
	var game2 = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game2)
	assert_true(game2.current.continue_button != null, "title offers Continue")
	game2.current._continue()
	assert_eq(game2.run.fingerprint(), fp, "same run restored")
	assert_eq(game2.run.screen, "combat")
	assert_eq(game2.run.combat.dice, dice, "mid-roll dice restored")
	assert_true(game2.current.get("lbl_attempts") != null, "combat screen shown without restarting the fight")
	while not game2.run.combat.is_over():
		game2.run.combat.end_turn()
	game2.run.finish_combat()
	Bots.play_run(game2.run, "simple")
	game2._process(0.0)
	assert_false(SaveGame.exists(), "the save is removed when the run ends")
	game2.queue_free()

func test_debug_starts_do_not_autosave() -> void:
	var game = _game_at("map")
	assert_true(game.autosave, "tests/plain starts autosave")
	game.autosave = false
	SaveGame.clear()
	game.run.enter_node(game.run.available_nodes()[0])
	game._process(0.0)
	assert_false(SaveGame.exists())
	game.queue_free()

## KAN-036: finished runs go into the history; the title shows the record and Past runs replays a seed.
func test_run_history_and_title_record() -> void:
	RunHistory.clear()
	SaveGame.clear()
	var tree := Engine.get_main_loop() as SceneTree
	var game = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game)
	assert_true(game.current.record_label == null, "no record before any run ends")
	game.new_run(606)
	Bots.play_run(game.run, "simple")
	assert_true(game.run.is_over())
	game._process(0.0)
	game._process(0.0)
	var list := RunHistory.runs()
	assert_eq(list.size(), 1, "recorded once")
	assert_eq(int(list[0].seed), 606)
	assert_eq(str(list[0].result), game.run.screen)
	game.show_title()
	assert_true(game.current.record_label != null)
	assert_true(game.current.record_label.text.contains("Runs 1"))
	var panel: Control = HistoryPanel.open(game)
	var rows: Node = panel.find_child("Rows", true, false)
	assert_eq(rows.get_child_count(), 1)
	var play: Button = rows.get_child(0).get_child(1)
	play.emit_signal("pressed")
	assert_eq(game.run.seed_value, 606, "Play seed starts that seed")
	assert_eq(game.run.screen, "map")
	game.queue_free()

# ---- KAN-038: clicked buttons must not keep keyboard focus ----------------------------------------------

func _push_key(code: int) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	root.push_input(ev)
	var up: InputEventKey = ev.duplicate()
	up.pressed = false
	root.push_input(up)

func test_space_catches_even_after_clicking_end_turn() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = game.run.combat
	assert_eq(s.btn_end.focus_mode, Control.FOCUS_NONE, "buttons are mouse-only")
	s.btn_end.grab_focus()  # what a mouse click used to do
	s._handle(c.select_target(c.lineup[0].id))
	s._handle(c.roll(2))
	s.rolling = false
	var turn := c.turn
	var attempts := c.attempts_left
	_push_key(KEY_SPACE)
	assert_eq(c.turn, turn, "Space does not end the turn")
	assert_eq(c.attempts_left, attempts - 1, "Space catches")
	game.queue_free()

func test_space_does_not_reopen_rules_and_arrows_turn_pages() -> void:
	var game = _game_at("map")
	game.help_button.grab_focus()
	var book: RulesBook = game.open_rules()
	_push_key(KEY_RIGHT)
	assert_eq(book.index, 1, "→ turns the page")
	book.close()
	var n: int = game.get_child_count()
	_push_key(KEY_SPACE)
	assert_eq(game.get_child_count(), n, "Space does not press ? again")
	game.queue_free()

func test_every_button_is_mouse_only() -> void:
	var game = _game_at("shop")
	SettingsPanel.open(game)
	var bad: Array = game.find_children("*", "BaseButton", true, false).filter(func(b): return b.focus_mode != Control.FOCUS_NONE)
	assert_eq(bad.size(), 0, "buttons created later are covered too")
	game.queue_free()

# ---- KAN-039: overlays block the fight's shortcuts; Esc closes them ------------------------------------

func test_shortcuts_do_not_reach_the_fight_behind_overlays() -> void:
	var game = _game_at("combat")
	var c: Combat = game.run.combat
	var turn := c.turn
	SettingsPanel.open(game)
	_push_key(KEY_E)
	_push_key(KEY_1)
	assert_eq(c.turn, turn, "E behind Settings does nothing")
	assert_false(c.has_roll(), "1 behind Settings does nothing")
	_push_key(KEY_ESCAPE)
	assert_false(Modal.any_open(game.get_tree()), "Esc closes Settings")
	game.open_rules()
	_push_key(KEY_E)
	assert_eq(c.turn, turn, "E behind the rules book does nothing")
	_push_key(KEY_ESCAPE)
	assert_false(Modal.any_open(game.get_tree()), "Esc closes the rules book")
	_push_key(KEY_E)
	assert_eq(c.turn, turn + 1, "with no overlay, E ends the turn again")
	game.queue_free()

func test_esc_closes_each_overlay_topmost_first() -> void:
	var game = _game_at("rest")
	var tree: SceneTree = game.get_tree()
	var deck: Control = DeckView.open(game.current, game.run)
	game.current._upgrade_choice(game.run.player.deck[0], func(_c, _m, _s): return "")
	HistoryPanel.open(game)
	assert_true(Modal.any_open(tree))
	_push_key(KEY_ESCAPE)  # history
	_push_key(KEY_ESCAPE)  # upgrade dialog
	assert_false(deck.is_queued_for_deletion(), "deck view still open after two Esc")
	_push_key(KEY_ESCAPE)  # deck view
	assert_true(deck.is_queued_for_deletion())
	assert_false(Modal.any_open(tree), "all closed")
	assert_eq(game.run.screen, "rest", "Esc never touched the run")
	game.queue_free()

func test_esc_closing_settings_saves_them() -> void:
	var game = _game_at("map")
	SettingsPanel.open(game)
	Settings.set_value("card_motion", false)
	_push_key(KEY_ESCAPE)
	Settings.load_settings()
	assert_false(bool(Settings.get_value("card_motion")), "saved on Esc like on Close")
	Settings.set_value("card_motion", true)
	Settings.save_settings()
	game.queue_free()

## KAN-040: the whole Settings panel, Close included, fits on the 1280x720 screen.
func test_settings_panel_fits_on_screen() -> void:
	pending = true
	var game = _game_at("map")
	var shade: Control = SettingsPanel.open(game)
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var panel: Control = shade.find_child("Panel", true, false)
	var r := panel.get_global_rect()
	assert_true(Rect2(0, 0, 1280, 720).encloses(r), "panel %s inside the screen" % r)
	var close: Button = shade.find_child("Close", true, false)
	assert_true(Rect2(0, 0, 1280, 720).encloses(close.get_global_rect()), "Close fully visible")
	game.queue_free()
	done()

## KAN-042: the tip box never covers the Loaded Die button or a full (4-card) hand.
func test_tip_box_clear_of_relic_button_and_hand() -> void:
	pending = true
	Settings.set_value("hints", true)
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	Relics.acquire(game.run.cfg, game.run.player, "loaded_die")
	Relics.acquire(game.run.cfg, game.run.player, "deep_pockets")
	game.run.enter_node(game.run.available_nodes()[0])
	game.show_current()
	Settings.set_value("hints", true)  # game._ready reloaded the settings file
	game.current._refresh()
	for i in 3:
		await game.get_tree().process_frame
	var s = game.current
	assert_true(s.hint_panel.visible, "tip shown (hint %s)" % str(s.hint))
	assert_true(s.btn_relic.visible, "relic button shown")
	var tip: Rect2 = s.hint_panel.get_global_rect()
	assert_false(tip.intersects(s.btn_relic.get_global_rect()), "tip %s vs relic %s" % [tip, s.btn_relic.get_global_rect()])
	assert_eq(game.run.combat.piles.hand.size(), 4)
	for v in s.hand_box.get_children():
		assert_false(tip.intersects(v.get_global_rect()), "tip clear of hand card %s" % v.get_global_rect())
	assert_true(Rect2(0, 0, 1280, 720).encloses(tip), "tip on screen")
	game.queue_free()
	done()

## KAN-043: every lineup (3 to 7 wide, boss fights too) stays left of the ? / Settings buttons.
## KAN-083: Act 3 is 6 wide; [2, false, 1] adds Crowded Wilds' extra Monster (7).
func test_lineup_clear_of_global_buttons() -> void:
	pending = true
	# [2, false, 2]: Act 3's first fight is a landing-zone fight (lineup 5, KAN-091), so +2 makes it 7 wide.
	for setup in [[0, false], [1, false], [2, false], [2, true], [2, false, 2]]:
		var game = load("res://scenes/main.tscn").instantiate()
		game.skip_title = true
		game.autosave = false
		(Engine.get_main_loop() as SceneTree).root.add_child(game)
		var r: Run = game.run
		if setup.size() > 2:
			r.cfg = r.cfg.duplicate_config()
			r.cfg.set_value("balance.acts.2.lineup_size", int(r.cfg.act(2).lineup_size) + int(setup[2]))
		if setup[0] > 0:
			r._begin_act(setup[0])
		if setup[1]:
			r.current_node = r.map.rows[6][0]
			r.enter_node(r.map.boss_id())
		else:
			r.enter_node(r.available_nodes()[0])
		game.show_current()
		for i in 3:
			await game.get_tree().process_frame
		var s = game.current
		var left: float = minf(game.help_button.get_global_rect().position.x, game.settings_button.get_global_rect().position.x)
		if setup.size() > 2:
			assert_eq(s.lineup_box.get_child_count(), 7, "a 7-wide lineup is shown")
		for slot in s.lineup_box.get_children():
			var rr: Rect2 = slot.get_global_rect()
			assert_true(rr.end.x <= left, "act %d boss %s: slot ends at %d, buttons start at %d" % [setup[0] + 1, setup[1], rr.end.x, left])
			assert_true(rr.end.y <= 372, "slot fits above the dice tray")
		game.queue_free()
	done()

## KAN-044: every screen is laid out for 1280x720, so other window shapes letterbox (dark bars)
## instead of expanding the viewport into bare grey space.
func test_window_letterboxes_instead_of_expanding() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "keep")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	var clear: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
	assert_true(clear.get_luminance() < 0.05, "letterbox bars are near-black, not grey")

## KAN-045: New Run / Seeded Run / Play seed ask before replacing a saved run.
func test_new_run_asks_before_replacing_a_save() -> void:
	SaveGame.clear()
	var tree := Engine.get_main_loop() as SceneTree
	var a = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(a)
	a.new_run(111)
	a._process(0.0)  # autosave
	assert_true(SaveGame.exists())
	var saved: String = FileAccess.get_file_as_string(SaveGame.path)
	a.queue_free()
	var game = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game)
	_find_btn(game.current, "New Run").pressed.emit()
	assert_true(game.run == null, "no new run yet: a question first")
	assert_true(Modal.any_open(tree))
	_push_key(KEY_ESCAPE)
	assert_false(Modal.any_open(tree), "Esc cancels")
	assert_true(game.run == null and FileAccess.get_file_as_string(SaveGame.path) == saved, "save untouched")
	game.current.seed_edit.text = "4242"
	game.current.start_seeded()
	var box: Control = game.get_children().filter(func(n): return n.is_in_group(Modal.GROUP) and not n.is_queued_for_deletion())[-1]
	(box.find_child("No", true, false) as Button).pressed.emit()
	assert_true(game.run == null, "Keep my run cancels")
	game.current.start_seeded()
	box = game.get_children().filter(func(n): return n.is_in_group(Modal.GROUP) and not n.is_queued_for_deletion())[-1]
	(box.find_child("Yes", true, false) as Button).pressed.emit()
	assert_eq(game.run.seed_value, 4242, "Start new run starts it")
	game.queue_free()

func test_new_run_without_a_save_starts_at_once() -> void:
	SaveGame.clear()
	var game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	assert_eq(game.confirm_new_run(5), null)
	assert_eq(game.run.seed_value, 5)
	game.queue_free()

func _find_btn(root: Node, text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.text == text and not b.is_queued_for_deletion():
			return b
	return null

# ---- KAN-046: in-run pause menu -----------------------------------------------------------------------------

func test_esc_opens_pause_menu_during_a_run_only() -> void:
	var game = _game_at("map")
	var tree: SceneTree = game.get_tree()
	assert_eq(game.settings_button.text, "Menu", "top-right button is Menu during a run")
	_push_key(KEY_ESCAPE)
	assert_true(game.find_child("PauseMenu", false, false) != null, "Esc opens the pause menu")
	_push_key(KEY_ESCAPE)
	assert_false(Modal.any_open(tree), "Esc again resumes")
	game.show_title()
	assert_eq(game.settings_button.text, "Settings", "Settings on the title")
	_push_key(KEY_ESCAPE)
	assert_false(Modal.any_open(tree), "no pause menu on the title")
	game.queue_free()

func test_esc_in_combat_cancels_selection_before_pausing() -> void:
	var game = _game_at("combat")
	var s = game.current
	var tree: SceneTree = game.get_tree()
	s.selected_card_uid = game.run.combat.piles.hand[0].uid
	s._refresh()
	_push_key(KEY_ESCAPE)
	assert_eq(s.selected_card_uid, -1, "first Esc cancels the card")
	assert_false(Modal.any_open(tree), "and does not pause")
	_push_key(KEY_ESCAPE)
	assert_true(Modal.any_open(tree), "second Esc pauses")
	var turn: int = game.run.combat.turn
	_push_key(KEY_E)
	assert_eq(game.run.combat.turn, turn, "the fight is paused behind the menu")
	game.queue_free()

func test_pause_menu_main_menu_keeps_the_run_for_continue() -> void:
	SaveGame.clear()
	var tree := Engine.get_main_loop() as SceneTree
	var game = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game)
	game.new_run(9090)
	game.run.enter_node(game.run.available_nodes()[0])
	game.show_current()
	game._process(0.0)
	var fp: String = game.run.fingerprint()
	game.settings_button.pressed.emit()
	var menu: Control = game.find_child("PauseMenu", false, false)
	(menu.find_child("MainMenu", true, false) as Button).pressed.emit()
	assert_true(game.current.get("seed_edit") != null, "back on the title")
	assert_true(game.current.continue_button != null, "Continue offered")
	game.current._continue()
	assert_eq(game.run.fingerprint(), fp, "the same run resumes")
	assert_eq(game.run.screen, "combat")
	game.queue_free()

# ---- KAN-048: text & small UX fixes ----------------------------------------------------------------------------

func test_dice_tip_matches_the_odds() -> void:
	var cfg := GameConfig.default_config()
	var tip := RulesBook.dice_tip(cfg)
	assert_eq(tip, "1 die is best for 2-5, 2 dice for 6-10 and J Q K.")
	for v in range(2, 11):
		var ctx := CatchRules.context(cfg, v)
		var better_one := CatchRules.success_probability(1, ctx) >= CatchRules.success_probability(2, ctx)
		assert_eq(better_one, v <= 5, "target %d" % v)
	assert_true(RulesBook.build_pages(cfg)[2].text.contains(tip), "shown on the CATCHING card")

func test_treasure_is_called_treasure_everywhere() -> void:
	var game = _game_at("map")
	var labels: Array = game.current.find_children("*", "Button", true, false).map(func(b): return b.text)
	assert_false(labels.has("LOOT"), "no LOOT node label")
	var pages := RulesBook.build_pages(game.cfg)
	assert_false(pages[5].text.contains("LOOT"), "map rule card says TREASURE")
	assert_true(pages[5].text.contains("TREASURE"))
	game.queue_free()

func test_seed_field_enter_and_empty_feedback() -> void:
	SaveGame.clear()
	var game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	var t = game.current
	t.start_seeded()
	assert_true(game.run == null)
	assert_eq(t.seed_edit.placeholder_text, "type a seed first", "empty seed explains itself")
	t.seed_edit.text = "31337"
	t.seed_edit.text_submitted.emit("31337")
	assert_eq(game.run.seed_value, 31337, "Enter starts the seeded run")
	game.queue_free()

## KAN-054: a seed too long for a 64-bit number is hashed (no engine error), and a long seed is kept
## in the 32-bit form that survives the save, so the summary and Past runs show the seed that replays.
func test_long_typed_seeds() -> void:
	SaveGame.clear()
	var game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	var t = game.current
	t.seed_edit.text = "99999999999999999999"
	t.start_seeded()
	assert_eq(game.run.seed_value, Rng.hash_string("99999999999999999999") & Rng.MASK32)
	game.queue_free()
	SaveGame.clear()
	game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	game.current.seed_edit.text = "12345678901234567"
	game.current.start_seeded()
	assert_eq(game.run.seed_value, 12345678901234567 & Rng.MASK32)
	assert_eq(game.run.summary().seed, game.run.seed_value)
	game.queue_free()

func test_mend_at_full_health_says_so() -> void:
	var game = _game_at("combat")
	var s = game.current
	var heart := Card.from_code("5H")
	var opts: Array = s._card_options(heart)
	var mend: Dictionary = opts.filter(func(o): return o.play.type == "mend")[0]
	assert_true(mend.label.contains("(full health)"), mend.label)
	assert_true(mend.enabled, "still playable (the rules allow it)")
	game.run.player.health -= 5
	mend = s._card_options(heart).filter(func(o): return o.play.type == "mend")[0]
	assert_false(mend.label.contains("full"), "normal label when hurt")
	game.queue_free()

## KAN-049: a double-click on End Turn (or E twice) ends one turn, not two.
func test_end_turn_double_click_ends_one_turn() -> void:
	pending = true
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = game.run.combat
	var turn := c.turn
	s.btn_end.pressed.emit()
	s.btn_end.pressed.emit()
	_push_key(KEY_E)
	assert_eq(c.turn, turn + 1, "one turn ended")
	assert_true(s.btn_end.disabled, "End Turn greyed out while the Monsters attack")
	await game.get_tree().create_timer(s.END_TURN_LOCK + 0.1).timeout
	if not c.is_over():
		assert_false(s.btn_end.disabled, "and back after the lockout")
		_push_key(KEY_E)
		assert_eq(c.turn, turn + 2, "E works again")
	game.queue_free()
	done()

# ---- KAN-050: a fight that ends behind an overlay ---------------------------------------------------------------

func _lose_fight(game) -> void:
	game.run.player.health = 1
	var guard := 0
	while not game.run.combat.is_over() and guard < 30:
		guard += 1
		game.current._handle(game.run.combat.end_turn())

func test_fight_end_waits_for_the_pause_menu() -> void:
	pending = true
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	game.new_run(4242)
	game.run.enter_node(game.run.available_nodes()[0])
	game.show_current()
	await game.get_tree().process_frame
	var fight = game.current
	_lose_fight(game)
	assert_eq(game.run.screen, "defeat", "the result is in the run at once")
	PauseMenu.open(game)
	await game.get_tree().create_timer(1.6).timeout
	assert_eq(game.current, fight, "the fight stays on screen while paused")
	assert_true(Modal.any_open(game.get_tree()))
	_push_key(KEY_ESCAPE)
	await game.get_tree().create_timer(0.1).timeout
	assert_true(game.current != fight and game.current.get_script().resource_path.ends_with("summary_screen.gd"), "defeat screen after Resume")
	game.queue_free()
	done()

func test_leaving_during_the_wait_keeps_the_result() -> void:
	pending = true
	SaveGame.clear()
	RunHistory.clear()
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	game.new_run(4242)
	game.run.enter_node(game.run.available_nodes()[0])
	game.show_current()
	await game.get_tree().process_frame
	_lose_fight(game)
	game._process(0.0)
	assert_eq(RunHistory.best().runs, 1, "the lost run reaches Past runs straight away")
	assert_false(SaveGame.exists(), "and no save of a finished run is left behind")
	game.show_title()  # pause → Main Menu during the 1.1 s wait
	await game.get_tree().create_timer(1.4).timeout
	assert_true(game.current.get("seed_edit") != null, "still on the title: the old timer does nothing")
	assert_true(game.current.continue_button == null, "no Continue for a lost run")
	game.queue_free()
	RunHistory.clear()
	done()

## KAN-051: the Combat tips setting takes effect mid-fight straight away.
func test_tips_setting_applies_mid_fight() -> void:
	var game = _game_at("combat")
	Settings.set_value("hints", true)
	Settings.set_value("hint_wins", 0)
	var s = game.current
	s._refresh()
	assert_true(s.hint_frame.visible, "tip showing")
	var panel = SettingsPanel.open(game)
	var cb := panel.find_child("hints", true, false) as CheckBox
	cb.button_pressed = false
	assert_false(s.hint_frame.visible or s.hint_panel.visible, "unticking hides the tip at once")
	cb.button_pressed = true
	assert_true(s.hint_frame.visible, "ticking brings it back")
	_push_key(KEY_ESCAPE)
	game.queue_free()

# ---- KAN-052: polish & hygiene ----------------------------------------------------------------------------------

func test_past_runs_keep_my_run_returns_to_the_panel() -> void:
	SaveGame.clear()
	RunHistory.clear()
	var tree := Engine.get_main_loop() as SceneTree
	var a = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(a)
	a.new_run(4040)
	a._process(0.0)  # a saved run
	a.queue_free()
	RunHistory.record({"result": "defeat", "seed": 77, "act": 1, "total_points": 3})
	var game = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(game)
	var panel := HistoryPanel.open(game)
	_find_btn(panel, "Play seed 77").pressed.emit()
	var confirm: Node = _find_btn(game, "Keep my run")
	assert_true(confirm != null, "asks first (a run is saved)")
	confirm.pressed.emit()
	assert_false(panel.is_queued_for_deletion(), "Keep my run: back on Past runs")
	assert_true(game.run == null)
	_find_btn(panel, "Play seed 77").pressed.emit()
	_find_btn(game, "Start new run").pressed.emit()
	assert_eq(game.run.seed_value, 77)
	assert_true(panel.is_queued_for_deletion(), "starting the run closes Past runs")
	assert_false(Modal.any_open(tree), "nothing left over the new run")
	game.queue_free()
	SaveGame.clear()
	RunHistory.clear()

func test_focus_hook_connected_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var a = _game_at("map")
	var b = _game_at("map")
	var n := tree.node_added.get_connections().filter(func(c): return c.callable.get_method() == "_no_button_focus").size()
	assert_eq(n, 1, "one shared connection, no 'already connected' error")
	a.queue_free()
	b.queue_free()

## KAN-056: the Monster tooltip's catch rule follows relics and Joker rule breaks, like the need text.
func test_monster_tooltip_catch_rule_follows_mods() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = game.run.combat
	var m: Monster = null
	for x in c.lineup:
		if not x.is_ace() and m == null:
			m = x
	var v := m.value(game.cfg)
	assert_eq(s.catch_rule_text(m), "Catch: total %d, or a Critical (6 on one die / doubles)" % v, "plain rules")
	c.mods.one_die_coin_critical_faces = [5]  # Lucky Coin (KAN-102: a coin flip)
	assert_true(s.catch_rule_text(m).contains("5 on one die + Lucky Coin heads"), s.catch_rule_text(m))
	assert_true(s._monster_tooltip(m).contains("Lucky Coin heads"), "the tooltip uses it")
	c.mods.one_die_coin_critical_faces = []
	c.mods.doubles_critical = false  # Joker: no doubles
	assert_false(s.catch_rule_text(m).contains("doubles"), s.catch_rule_text(m))
	c.mods.exact_tolerance = 1  # Joker: Gift
	assert_true(s.catch_rule_text(m).contains("total %d to %d" % [v - 1, v + 1]), s.catch_rule_text(m))
	c.mods.one_die_crit_needs_confirm = true  # Joker: 6 twice in a row
	assert_true(s.catch_rule_text(m).contains("(then a second 6)"), s.catch_rule_text(m))
	var ace := Monster.from_code("AH", game.cfg)
	c.mods = c.base_mods.duplicate(true)
	c.lineup.append(ace)
	assert_eq(s.catch_rule_text(ace), "Catch: Critical only (6 on one die / doubles)")
	game.queue_free()

# ---- companions (KAN-060, §13) ---------------------------------------------------------------------

func _game_with_team(team: Array, where: String):
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	for code in team:
		game.run.player.companions.append(code)
	DebugJump.go(game, game.run, where)
	game.show_current()
	return game

## Buttons with this text that aren't on their way out (screens rebuild by freeing their children).
func _live_buttons(node: Node, text: String) -> Array:
	return node.find_children("*", "Button", true, false).filter(func(b): return b.text == text and Modal._alive(b))

func test_reward_screen_keeps_a_companion() -> void:
	var game = _game_with_team([], "reward")
	var offer: Array = game.run.reward.companion_choices
	assert_false(offer.is_empty(), "the first fight's catches are offered")
	var keeps := _live_buttons(game.current, "Keep")
	assert_eq(keeps.size(), offer.size())
	keeps[0].pressed.emit()
	assert_eq(game.run.player.companions, [offer[0]] as Array[String])
	assert_eq(game.run.screen, "reward", "the card pick is still open")
	assert_eq(_live_buttons(game.current, "Keep").size(), 0, "only one per reward")
	game.current._ok(game.run.take_reward(""))
	assert_eq(game.run.screen, "map")
	var team_labels: Array = game.current.find_children("*", "Label", true, false).filter(func(l): return l.text.begins_with("Team:"))
	assert_eq(team_labels.size(), 1, "map side panel shows the team")
	game.queue_free()

func test_full_team_asks_who_leaves() -> void:
	var game = _game_with_team(["2D", "3D"], "reward")
	var offer: Array = game.run.reward.companion_choices
	game.current._keep(offer[0])
	assert_eq(game.run.player.companions, ["2D", "3D"] as Array[String], "nothing changes until one is released")
	var release := _live_buttons(game.current, "Release")
	assert_eq(release.size(), 2)
	release[1].pressed.emit()
	assert_eq(game.run.player.companions, ["2D", offer[0]] as Array[String])
	assert_eq(_live_buttons(game.current, "Release").size(), 0, "dialog closed")
	game.queue_free()

func test_prowler_buttons_nudge_and_fit() -> void:
	pending = true
	Settings.set_value("hints", true)
	var game = _game_with_team(["9S", "JC"], "combat")
	Settings.set_value("hints", true)
	for i in 3:
		await game.get_tree().process_frame
	var s = game.current
	var c: Combat = game.run.combat
	assert_true(s.nudge_box.visible, "a Prowler shows the nudge buttons")
	assert_true(s.btn_nudge_up.disabled, "no roll yet")
	assert_true(s.lbl_team.text.contains("9♠ Stalker (2 left)"), s.lbl_team.text)
	assert_true(s.lbl_team.tooltip_text.contains("Citadel"))
	s._handle(c.select_target(c.lineup[0].id))
	c.roll(2)
	c.dice = [3, 6]
	s._refresh()
	assert_false(s.btn_nudge_up.disabled)
	s.btn_nudge_up.pressed.emit()
	assert_eq(c.dice, [3, 6], "two dice: waits for a die click")
	s._on_die_clicked(0)
	assert_eq(c.dice, [4, 6])
	assert_eq(c.companion_uses[0], 1)
	var box: Rect2 = s.nudge_box.get_global_rect()
	assert_true(Rect2(0, 0, 1280, 720).encloses(box), "nudge buttons on screen: %s" % box)
	assert_false(box.intersects(s.btn_relic.get_global_rect()), "clear of the Loaded Die button")
	assert_false(box.intersects(s.hint_panel.get_global_rect()), "clear of the tip box")
	game.queue_free()
	done()

func test_no_prowler_no_buttons() -> void:
	var game = _game_with_team(["9C"], "combat")
	assert_false(game.current.nudge_box.visible)
	assert_true(game.current.lbl_team.visible)
	game.queue_free()

func test_summary_shows_the_team() -> void:
	var game = _game_with_team(["KS", "7H"], "map")
	game.run.screen = "victory"
	game.show_current()
	var texts: Array = game.current.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert_true(texts.has("K♠\nNightfang") and texts.has("7♥\nPetalslime"), str(texts))
	game.queue_free()

func test_rules_book_companions_page_follows_data() -> void:
	var page: Dictionary = RulesBook.build_pages(GameConfig.default_config())[7]
	assert_eq(page.title, "COMPANIONS")
	for n in ["Prowler", "Shellback", "Bloomslime", "Gemling"]:
		assert_true(page.text.contains(n), n)

# ---- Companion Bonds (KAN-064, §13.5) -----------------------------------------------------------------

func test_rest_train_choice_and_picker() -> void:
	var game = _game_with_team(["5S", "AH"], "rest")
	var train: Array = _live_buttons(game.current, "TRAIN\n\n+1 rank for\na companion")
	assert_eq(train.size(), 1, "Rest offers TRAIN with a team")
	assert_false(train[0].disabled)
	train[0].pressed.emit()
	assert_eq(_live_buttons(game.current, "→ ⭑1").size(), 1, "an Ace trains into a Mastery star (§13.7)")
	_live_buttons(game.current, "→ 6♠")[0].pressed.emit()
	assert_eq(game.run.player.companions[0], "6S")
	assert_eq(game.run.screen, "map")
	var team: Array = game.current.find_children("*", "Label", true, false).filter(func(l): return l.text.begins_with("Team:"))
	assert_true(team[0].text.contains("6♠ Prowler ○○○") and team[0].text.contains("A♥ Heartbloom ⭒⭒⭒ ○○○"), team[0].text)
	assert_true(team[0].tooltip_text.contains("Caught as 5♠"), team[0].tooltip_text)
	game.queue_free()

func test_rest_has_no_train_without_a_team_and_disables_it_for_aces() -> void:
	var game = _game_with_team([], "rest")
	assert_eq(_live_buttons(game.current, "TRAIN\n\n+1 rank for\na companion").size(), 0)
	game.queue_free()
	game = _game_with_team(["AS"], "rest")
	assert_false(_live_buttons(game.current, "TRAIN\n\n+1 rank for\na companion")[0].disabled, "an Ace can still gain stars")
	game.queue_free()
	game = _game_with_team(["AS"], "rest")
	game.run.player.companion_stars[0] = 3
	game.current._refresh()
	var t: Array = _live_buttons(game.current, "TRAIN\n\n+1 rank for\na companion")
	assert_true(t[0].disabled, "fully mastered")
	t[0].pressed.emit()
	game.current._pick_train()
	assert_true(_live_buttons(game.current, "Max")[0].disabled)
	game.queue_free()

func test_level_up_banner_shows_then_fades() -> void:
	pending = true
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	Companions.keep(game.run.cfg, game.run.player, "6S")
	game.run.player.companion_xp[0] = 2
	DebugJump.go(game, game.run, "reward")
	game.show_current()
	var s = game.current
	assert_eq(game.run.player.companions[0], "7S", "the fight's XP levelled it")
	assert_true(s.level_banner != null and is_instance_valid(s.level_banner), "banner shown")
	var texts: Array = s.level_banner.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert_true(texts.has("EVOLVED!"), str(texts))
	assert_eq(s.level_banner.mouse_filter, Control.MOUSE_FILTER_IGNORE, "never blocks clicks")
	await game.get_tree().create_timer(3.5).timeout
	assert_false(is_instance_valid(s.level_banner), "faded and freed")
	game.queue_free()
	done()

## KAN-066: keeping a companion right away must not wipe the banner; it stays on top, then fades.
func test_level_up_banner_survives_keeping_a_companion() -> void:
	pending = true
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	Companions.keep(game.run.cfg, game.run.player, "6S")
	game.run.player.companion_xp[0] = 2
	DebugJump.go(game, game.run, "reward")
	game.show_current()
	var s = game.current
	var banner: Control = s.level_banner
	assert_false(game.run.reward.companion_choices.is_empty(), "something to keep")
	_live_buttons(s, "Keep")[0].pressed.emit()
	await game.get_tree().process_frame
	assert_true(game.run.player.companions.size() == 2, "kept")
	assert_true(is_instance_valid(banner) and not banner.is_queued_for_deletion(), "banner survived the refresh")
	assert_eq(s.get_child(s.get_child_count() - 1), banner, "banner drawn on top of the rebuilt screen")
	await game.get_tree().create_timer(3.5).timeout
	assert_false(is_instance_valid(banner), "still fades and frees itself")
	game.queue_free()
	done()

## §13.8: the reward screen shows each companion's XP filling, then the end state.
func test_reward_shows_team_growth() -> void:
	pending = true
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	Companions.keep(game.run.cfg, game.run.player, "6S")
	Companions.keep(game.run.cfg, game.run.player, "AD")
	game.run.player.companion_xp.assign([2, 1])
	game.run.player.companion_stars.assign([0, 0])
	DebugJump.go(game, game.run, "reward")
	game.show_current()
	var s = game.current
	assert_eq(s.growth_rows.size(), 2)
	assert_eq(s.growth_rows[0].pips.text, "●●○", "starts from the old XP")
	await game.get_tree().create_timer(1.6).timeout
	assert_eq(s.growth_rows[0].name.text, "7♠ Stalker")
	assert_true(s.growth_rows[0].note.text.contains("+1 XP") and s.growth_rows[0].note.text.contains("EVOLVED into Stalker"), s.growth_rows[0].note.text)
	assert_eq(s.growth_rows[1].pips.text, "⭒⭒⭒ ●●○", "Ace fills toward a star")
	var keeps: Array = _live_buttons(s, "Keep")
	if not keeps.is_empty():
		keeps[0].pressed.emit()
	else:
		s._refresh()
	assert_eq(s.growth_rows[0].name.text, "7♠ Stalker", "a refresh shows the end state at once")
	game.queue_free()
	done()

func test_no_banner_without_level_ups() -> void:
	var game = _game_with_team([], "reward")
	assert_true(game.current.level_banner == null)
	game.queue_free()

## KAN-081: a Sharpen reroll with two dice needs no die click: the best die spins and rerolls.
func test_reroll_card_spins_without_a_die_click() -> void:
	pending = true
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	DebugJump.go(game, game.run, "combat")
	game.show_current()
	var s = game.current
	var c: Combat = s.combat
	var spade := Card.from_code("9S")
	c.piles.hand.append(spade)
	if c.target() == null:
		c.select_target(c.lineup[0].id)
	s._handle(c.roll(2))
	await _until_still(game, s)
	assert_false(s.rolling, "the first roll finished")
	var expected_die := c.best_reroll_die()
	s.selected_card_uid = spade.uid
	var opt: Dictionary = s._card_options(spade).filter(func(o): return o.play.type == "reroll")[0]
	s._choose_option(opt)
	assert_true(s.pending_play.is_empty(), "no die click is asked for")
	assert_false(c.piles.hand.has(spade), "the card was played")
	assert_true(s.rolling, "the die spins")
	var last: Array = game.run.actions.back()
	assert_eq(str(last[1]), "card", str(last))
	assert_eq(str(last.back().type), "reroll")
	assert_eq(int(last.back().die), expected_die, "rerolled the best die")
	await _until_still(game, s)
	assert_false(s.rolling, "the spin ends")
	game.queue_free()
	done()

## KAN-084: the roll buttons say which faces catch, and the target line marks the better roll.
func test_odds_text_explains_one_vs_two_dice() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = s.combat
	var low := Monster.from_code("3D", c.cfg, [])
	assert_eq(s._how_to_catch(low, 1), "Catches on: a 3, or a 6 (Critical)")
	assert_eq(s._how_to_catch(low, 2), "Catches on: a total of 3, or doubles (Critical)")
	var seven := Monster.from_code("7C", c.cfg, [])
	assert_eq(s._how_to_catch(seven, 1), "Catches on: a 6 (Critical)")
	c.select_target(c.lineup[0].id)
	s._refresh()
	assert_true(s.lbl_target.text.contains("(best)") or roundi(c.odds(c.lineup[0].id, 1) * 100) == roundi(c.odds(c.lineup[0].id, 2) * 100), s.lbl_target.text)
	game.queue_free()

## KAN-085: a card that makes a sure catch glows, and its first option plays it with no die click.
func test_catching_card_glows_and_catches_in_one_click() -> void:
	pending = true
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = s.combat
	var four := Card.from_code("4C")
	c.piles.hand.append(four)
	var sevens: Array = c.lineup.filter(func(m): return not m.is_boss and m.value(c.cfg) == 7)
	var t: Monster = sevens[0] if not sevens.is_empty() else null
	if t == null:
		t = Monster.from_code("7H", c.cfg, [])
		c.lineup.append(t)
	c.select_target(t.id)
	c.roll(2)
	c.dice = [1, 2]
	s.rolling = false
	s._refresh()
	var glowing: Array = s.hand_box.get_children().filter(func(v): return not v.is_queued_for_deletion() and v.glow).map(func(v): return v.payload)
	assert_true(glowing.has(four), "the 4 glows")
	assert_true(s.lbl_hint.text.contains("CATCH"), s.lbl_hint.text)
	await game.get_tree().process_frame
	var dice_right: float = s.dice_box.get_global_rect().end.x
	assert_true(dice_right <= s.btn_roll1.get_global_rect().position.x, "the dice stay left of the buttons (%d)" % dice_right)
	s.selected_card_uid = four.uid
	var opts: Array = s._card_options(four)
	assert_true(str(opts[0].label).begins_with("CATCH: +4 on the 1"), str(opts[0].label))
	assert_true(opts.any(func(o): return str(o.label) == "Shift +4"))
	var caught := c.caught.size()
	s._choose_option(opts[0])
	assert_true(c.preview().success, "one click makes it a catch")
	s._handle(c.confirm())
	assert_eq(c.caught.size(), caught + 1)
	game.queue_free()
	done()

## KAN-087: each companion on the keep offer shows its rating (Common / Good Value / Rare).
func test_companion_offer_shows_rating() -> void:
	var game = _game_at("reward")
	var s = game.current
	var ratings: Dictionary = game.run.cfg.get_value("companions.ratings")
	var labels := ratings.values().filter(func(r): return r is Dictionary).map(func(r): return str(r.label))
	for code in ["QS", "4D", "8C"]:
		var r: Dictionary = s._companion_rating(code)
		assert_false(r.is_empty(), code + " is rated")
		assert_true(labels.has(str(r.label)), str(r))
	game.run.reward["companion_choices"] = ["QS", "4D"]
	game.run.reward.erase("companion_kept")
	s._refresh()
	var texts := []
	var stack: Array = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label and not n.is_queued_for_deletion():
			texts.append(n.text)
		stack.append_array(n.get_children())
	assert_true(texts.has(str(s._companion_rating("QS").label)), "the Rare tag is on screen")
	game.queue_free()

## Waits (up to 3 s) for the combat screen's dice to stop spinning; fixed timers flake on slow machines.
func _until_still(game, s) -> void:
	for i in 60:
		if not s.rolling:
			return
		await game.get_tree().create_timer(0.05).timeout

## KAN-088: a low ♠ on two dice offers up to 7 plays; every button stays on screen.
func test_card_options_stay_on_screen() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = s.combat
	c.piles.hand.clear()
	for code in ["3S", "AS"]:
		c.piles.hand.append(Card.from_code(code))
	c.select_target(c.lineup[0].id)
	c.roll(2)
	c.dice = [2, 4]
	s.rolling = false
	s.selected_card_uid = c.piles.hand[0].uid
	s._refresh()
	assert_true(s.options_box.get_child_count() >= 4)
	var r: Rect2 = s.options_box.get_rect()
	assert_true(r.end.y <= 720 and r.end.x <= 1280, "options inside the screen: %s" % r)
	s.selected_card_uid = c.piles.hand[1].uid
	s.pending_play = {"_await": "face"}
	s._refresh()
	assert_eq(s.options_box.get_child_count(), 6, "old options are gone at once")
	r = s.options_box.get_rect()
	assert_true(r.end.y <= 720, "face picker inside the screen: %s" % r)
	game.queue_free()

## KAN-088: the shop's message sits beside the title, not below the last row.
func test_shop_message_on_screen() -> void:
	var game = _game_at("shop")
	game.run.player.gold = 0
	var s = game.current
	s._refresh()
	s._say(game.run.shop_buy("card", 0))
	assert_eq(s.msg.text, "Not Enough Gold")
	var r: Rect2 = s.msg.get_global_rect()
	assert_true(r.end.y <= 720 and r.position.y >= 0, str(r))
	game.queue_free()

## KAN-088: "×N" belongs to the need ("need 10 ×3"), the strike goes on its own line after it.
func test_boss_need_text_order() -> void:
	var game = _game_at("boss")
	var texts := []
	var stack: Array = [game.current]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label:
			texts.append(n.text)
		stack.append_array(n.get_children())
	assert_true(texts.has("need 10 ×3\n⚔ 4 per try"), str(texts.filter(func(t): return t.contains("per try"))))
	game.queue_free()

## KAN-088: when a boss strike ends the fight, the panel no longer shows incoming damage or roll help.
func test_no_incoming_damage_after_defeat() -> void:
	var game = _game_at("boss")
	var s = game.current
	var c: Combat = s.combat
	c.player.health = 3
	s._handle(c.select_target(c.lineup[0].id))
	c.roll(2)
	c.dice = [1, 2]
	s.rolling = false
	s._handle(c.confirm())
	assert_eq(c.phase, Combat.Phase.LOST)
	s._refresh()
	assert_eq(s.lbl_turn.text, "")
	assert_eq(s.lbl_hint.text, "")
	game.queue_free()

## KAN-089: during a Challenge run the rules book shows that run's numbers; on the title, the plain game's.
func test_rules_book_uses_challenge_numbers() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	game.new_run(5, Meta.normalize_setup(game.cfg, {"challenge": 3}))
	var book = game.open_rules()
	var all := "\n".join(book.pages.map(func(p): return str(p.text)))
	assert_true(all.contains("heal 20%"), "Short Rests shows 20%")
	assert_true(all.contains("%d health" % (game.cfg.num("player.max_health") - 5)), "Lean Rations shows max health − 5")
	book.close()
	game.show_title()
	assert_eq(game.rules_cfg(), game.cfg, "the title shows the plain rules")
	game.queue_free()

## KAN-090: the targeted Monster has a gold outline; the others don't.
func test_target_has_gold_outline() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = s.combat
	s._handle(c.select_target(c.lineup[1].id))
	var outlined := []
	var stack: Array = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CardView and n.payload is Monster and not n.is_queued_for_deletion():
			if n.outline: outlined.append(n.payload.id)
		stack.append_array(n.get_children())
	assert_eq(outlined, [c.lineup[1].id])
	game.queue_free()

## KAN-092: open card options never sit on top of the companion nudge / Loaded Die buttons.
func test_card_options_do_not_cover_nudge_or_relic() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	var r: Run = game.run
	Relics.acquire(r.cfg, r.player, "loaded_die")
	Companions.keep(r.cfg, r.player, "QS")
	r.enter_node(r.available_nodes()[0])
	game.show_current()
	var s = game.current
	var c: Combat = s.combat
	c.piles.hand.clear()
	for code in ["3S", "3H"]:
		c.piles.hand.append(Card.from_code(code))
	c.select_target(c.lineup[0].id)
	c.roll(2)
	c.dice = [1, 2]
	s.rolling = false
	s._refresh()
	assert_true(s.nudge_box.visible and s.btn_relic.visible, "shown with no card selected")
	s.selected_card_uid = c.piles.hand[0].uid
	s._refresh()
	var opts := Rect2(s.options_box.position, s.options_box.get_combined_minimum_size())
	for ctl in [s.nudge_box, s.btn_relic]:
		assert_false(ctl.visible and opts.intersects(ctl.get_rect()), "%s is not under the options" % ctl.name)
	s.selected_card_uid = -1
	s._refresh()
	assert_true(s.nudge_box.visible and s.btn_relic.visible, "back once the card is deselected")
	game.queue_free()

## KAN-093/094: every set has four mixes of one length, and Game picks a music key per screen.
func test_music_mixes_match_and_moods_follow_screens() -> void:
	for set_name in GameAudio.SETS:
		var lengths := []
		for m in GameAudio.MIXES:
			var s: AudioStream = load(GameAudio.MUSIC_DIR + set_name + "/" + m + ".ogg")
			assert_true(s != null, "%s/%s.ogg loads" % [set_name, m])
			lengths.append(s.get_length())
		for l in lengths:
			assert_near(l, lengths[0], 0.05, "%s mixes share one timeline" % set_name)
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	var r: Run = game.run
	assert_eq(game.music_mood(), "map:act1")
	r.enter_node(r.available_nodes()[0])
	game.show_current()
	assert_eq(game.music_mood(), "combat:act1")
	assert_eq(game.audio.mood, "combat:act1")
	assert_eq(game.audio.file_for("combat:act1"), game.audio.file_for("map:act1"), "Act 1 fights keep the intro song")
	assert_eq(game.audio.file_for("combat:act2"), game.audio.file_for("combat"), "later acts use the fight music")
	r.screen = "shop"
	assert_eq(game.music_mood(), "shop:act1")
	r.screen = "combat"
	r.combat.lineup[0].is_boss = true
	assert_eq(game.music_mood(), "boss:act1")
	game.show_title()
	assert_eq(game.audio.mood, "title")
	game.queue_free()

## KAN-094: data/music.json names a real file for every screen.
func test_music_config_files_exist() -> void:
	var screens := GameAudio.load_screens()
	for key in GameAudio.DEFAULT_SCREENS:
		assert_true(screens.has(key), "music.json covers %s" % key)
	for key in screens:
		assert_true(ResourceLoader.exists(GameAudio.MUSIC_DIR + screens[key] + ".ogg"), "%s -> %s exists" % [key, screens[key]])

## KAN-093/094: the crossfade moves gain from the old file to the new one, across sets too.
func test_music_crossfade() -> void:
	var a := GameAudio.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(a)
	a.screens = {"title": "velvet/main", "map": "velvet/main", "combat": "velvet/combat", "boss": "jackpot/boss"}
	a.mood = "title"
	a._groups.clear()
	a.play_music()
	assert_eq(a._groups.keys().size(), 2, "one player per set in use")
	assert_near(a.gain("velvet/main"), 1.0, 0.001)
	a.set_mood("combat")
	a._process(GameAudio.FADE / 2)
	assert_near(a.gain("velvet/main"), 0.5, 0.01)
	assert_near(a.gain("velvet/combat"), 0.5, 0.01)
	a._process(GameAudio.FADE)
	assert_near(a.gain("velvet/combat"), 1.0, 0.001)
	a.set_mood("boss")
	a._process(GameAudio.FADE * 2)
	assert_near(a.gain("velvet/combat"), 0.0, 0.001)
	assert_near(a.gain("jackpot/boss"), 1.0, 0.001)
	a.stop_all()
	a.free()

## KAN-096: hovering a "Your team" row on the reward screen explains the companion.
func test_reward_team_rows_have_ability_tooltips() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	Companions.keep(game.run.cfg, game.run.player, "2H")
	Companions.keep(game.run.cfg, game.run.player, "8S")
	DebugJump.go(game, game.run, "reward")
	game.show_current()
	var s = game.current
	for slot in 2:
		var row: Control = s.find_child("Team_%d" % slot, true, false)
		assert_true(row != null, "row %d" % slot)
		assert_eq(row.mouse_filter, Control.MOUSE_FILTER_STOP, "hoverable")
		var d := Companions.slot_def(game.run.cfg, game.run.player, slot)
		assert_true(row.tooltip_text.contains(d.text), row.tooltip_text)
	game.queue_free()

## KAN-097: when a free companion nudge turns the roll into a catch, that button (and then the die) glows gold.
func test_catching_nudge_glows() -> void:
	var game = _game_with_team(["8S"], "combat")
	var s = game.current
	var c: Combat = game.run.combat
	var m: Monster = c.lineup[0]
	m.card = Card.from_code("5H")
	s._handle(c.select_target(m.id))
	c.roll(2)
	c.dice = [3, 1]
	s._refresh()
	assert_false(Companions.catching_nudge(c, m).is_empty(), "3+1 → 3+2 catches a 5")
	assert_true(s.btn_nudge_up.get_node_or_null("Glow") != null, "+1 glows")
	assert_true(s.btn_nudge_down.get_node_or_null("Glow") == null, "−1 does not")
	assert_true(s.lbl_hint.text.contains("+1 makes it a CATCH"), s.lbl_hint.text)
	s.btn_nudge_up.pressed.emit()
	assert_true(s.dice_views[1].modulate.r > 1.5, "the die to nudge glows")
	s._on_die_clicked(1)
	assert_eq(c.dice, [3, 2])
	c.dice = [6, 6]
	s._refresh()
	assert_true(s.btn_nudge_up.get_node_or_null("Glow") == null, "no glow when the nudge would not catch")
	game.queue_free()

## KAN-107 playtest: the Loaded Die glows gold like a catching card (6 and 5 → 6 and 6).
func test_catching_loaded_die_glows() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = game.run.combat
	Relics.acquire(game.run.cfg, game.run.player, "loaded_die")
	c.relic_uses["loaded_die"] = 1
	var m: Monster = c.lineup[0]
	m.card = Card.from_code("5H")
	s._handle(c.select_target(m.id))
	c.roll(2)
	c.dice = [6, 5]
	s.rolling = false
	s._refresh()
	assert_true(s.btn_relic.get_node_or_null("Glow") != null, "Loaded Die glows")
	assert_true(s.lbl_hint.text.contains("Loaded Die makes it a CATCH"), s.lbl_hint.text)
	c.dice = [3, 1]
	s._refresh()
	assert_true(s.btn_relic.get_node_or_null("Glow") == null, "no glow when a 6 would not catch")
	game.queue_free()

## KAN-098: the companion hover says what levelling up is for (the next evolution and its new ability).
func test_companion_tooltip_explains_evolution() -> void:
	var cfg := GameConfig.default_config()
	var p := PlayerState.new()
	p.companions.assign(["10S", "4H", "JC", "AS"])
	p.companion_origin.assign(["10S", "4H", "9C", "AS"])
	p.companion_xp.assign([1, 0, 2, 1])
	p.companion_stars.assign([0, 0, 0, 0])
	var t0 := Companions.tooltip(cfg, p, 0)
	assert_true(t0.contains("Next level → EVOLVES at J♠ into Nightfang"), t0)
	assert_true(t0.contains(Companions.get_def(cfg, "JS").text), "shows the new ability: " + t0)
	var t1 := Companions.tooltip(cfg, p, 1)
	assert_true(t1.contains("3 more levels (9 XP) → EVOLVES at 7♥"), t1)
	var t2 := Companions.tooltip(cfg, p, 2)
	assert_true(t2.contains("3 more levels → A♣") and t2.contains("Mastery star"), t2)
	assert_true(t2.contains("Caught as 9♣"), t2)
	var t3 := Companions.tooltip(cfg, p, 3)
	assert_true(t3.contains("Mastery: XP 1/3 → star 1"), t3)
	assert_true(t0.contains("XP per win"), "explains where XP comes from")
	assert_eq(Companions.next_evolution(cfg, "QS"), {}, "top band: no evolution left")
	assert_eq(int(Companions.next_evolution(cfg, "6S").levels), 1)

## KAN-100: the Rest Train picker shows what each companion's rank-up changes.
func test_train_preview() -> void:
	var cfg := GameConfig.default_config()
	var p := PlayerState.new()
	p.companions.assign(["KC", "10S", "4H", "AS"])
	p.companion_origin.assign(p.companions.duplicate())
	p.companion_xp.assign([0, 0, 0, 0])
	p.companion_stars.assign([0, 0, 0, 1])
	assert_true(Companions.train_preview(cfg, p, 0).begins_with("Reaches A♣: unlocks Mastery stars"))
	assert_true(Companions.train_preview(cfg, p, 1).begins_with("EVOLVES into J♠ Nightfang"))
	assert_true(Companions.train_preview(cfg, p, 2).contains("evolves in 2 levels at 7♥"))
	assert_true(Companions.train_preview(cfg, p, 3).begins_with("⭑2 Mastery"))
	p.companion_stars[3] = Companions.max_stars(cfg)
	assert_eq(Companions.train_preview(cfg, p, 3), "", "fully mastered: nothing to preview")
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	Companions.keep(game.run.cfg, game.run.player, "10S")
	DebugJump.go(game, game.run, "rest")
	game.show_current()
	game.current._pick_train()
	var l: Label = game.current.find_child("TrainPreview_0", true, false)
	assert_true(l != null and l.text.contains("EVOLVES"), "shown in the picker")
	game.queue_free()

## KAN-100: a treasure find is centred in the play area.
func test_treasure_centred() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	# KAN-113: the game starts from a random seed and not every Act 1 map has a treasure (the test
	# failed now and then): use the first seed whose map has one.
	for seed in range(1, 200):
		game.new_run(seed)
		if range(game.run.map.nodes.size()).any(func(id): return game.run.map.node(id).type == "treasure"):
			break
	DebugJump.go(game, game.run, "treasure")
	game.run.treasure = {"kind": "gold", "gold": 45}
	game.show_current()
	var c: Control = game.current.find_child("TreasureCenter", true, false)
	assert_true(c != null)
	assert_near(c.position.x + c.size.x / 2.0, (290.0 + 1280.0) / 2.0, 1.0, "centred in the play area")
	game.queue_free()

## KAN-101: beating the final boss goes straight to the victory summary (no card pick), and the
## summary shows the run's highlights and what to do next.
func test_final_boss_goes_to_victory_with_highlights() -> void:
	var cfg := GameConfig.default_config()
	var r: Run
	for seed in range(1, 60):
		r = Run.start(cfg, seed)
		Bots.play_run(r, "strong", 5000)
		if r.screen == "victory":
			break
	assert_eq(r.screen, "victory")
	assert_false(r.actions.any(func(a): return a[0] == "reward" and r.actions.find(a) > r.actions.rfind(["finish_combat"])), "no card pick after the final boss")
	assert_true(r.reward.is_empty())
	var labels: Array = r.highlights().map(func(h): return h.label)
	for want in ["Favourite card", "Most caught", "Biggest catch", "Damage taken", "Turns played"]:
		assert_true(labels.has(want), want)
	var used: int = r.stats.relic_uses.values().reduce(func(a, b): return a + b, 0)
	assert_true(r.player.relics.is_empty() or used > 0, "relic uses are counted")
	var saved := Run.from_save(cfg, JSON.parse_string(JSON.stringify(r.to_save())))
	assert_true(saved != null and saved.screen == "victory", "the won run still replays")
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	game.run = r
	game.show_current()
	assert_eq(game.current.find_child("Highlights", true, false).get_child_count(), labels.size())
	assert_true(game.current.find_child("NextSteps", true, false).text.begins_with("NEXT: Challenge 1"))
	game.queue_free()

## KAN-099: a boss seals the player's best relic / companion / suit / card for its fight.
func _sealed_boss(kind: String) -> Run:
	var cfg := GameConfig.default_config()
	cfg.data.bosses.seal.kinds = [kind]
	var r := Run.start(cfg, 3)
	Relics.acquire(cfg, r.player, "thick_shell")
	Relics.acquire(cfg, r.player, "loaded_die")
	Companions.keep(cfg, r.player, "4H")
	Companions.keep(cfg, r.player, "9S")
	r.encounter_def = Bosses.encounter_def(cfg, r.rng, 0)
	r._start_combat()
	r.start_combat()
	return r

func test_boss_seal_takes_the_best() -> void:
	var r := _sealed_boss("relic")
	assert_eq(r.combat.seal.id, "loaded_die", "first owned relic in relic_priority")
	assert_eq(int(r.combat.relic_uses.get("loaded_die", 0)), 0, "sealed: no uses")
	assert_eq(int(r.combat.mods.start_block), 1, "the other relic still works (Thick Shell)")
	r = _sealed_boss("companion")
	assert_eq(r.player.companions[int(r.combat.seal.id)], "9S", "highest companion")
	assert_eq(int(r.combat.companion_uses[int(r.combat.seal.id)]), 0)
	r = _sealed_boss("card")
	var top := 0
	for c in r.player.deck:
		top = maxi(top, c.rank)
	var all: Array = r.combat.piles.draw_pile + r.combat.piles.hand
	assert_false(all.any(func(c): return c.uid == int(r.combat.seal.id)), "the card is out of the fight")
	assert_eq(r.player.deck.filter(func(c): return c.uid == int(r.combat.seal.id))[0].rank, top, "highest card")
	assert_eq(r.player.deck.size(), all.size() + r.combat.piles.discard_pile.size() + 1, "but stays in the deck")
	r = _sealed_boss("suit")
	var sealed: Array = r.combat.piles.hand.filter(func(c): return r.combat.card_sealed(c))
	if not sealed.is_empty():
		assert_eq(r.combat.play_card(sealed[0].uid, {"type": "guard"})[0].type, "error")

func test_no_seal_outside_boss_fights() -> void:
	var cfg := GameConfig.default_config()
	var r := Run.start(cfg, 3)
	for i in 400:
		if r.screen == "combat" and r.combat != null:
			var boss: bool = r.encounter_def.get("type", "") == Encounter.BOSS
			assert_eq(r.combat.seal.is_empty(), not boss, "sealed only in boss fights")
			if boss:
				return
		Bots.play_run(r, "strong", 1)
		if r.is_over():
			break

func test_seal_shows_red_x() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	var r: Run = game.run
	r.cfg.data.bosses.seal.kinds = ["relic"]
	Relics.acquire(r.cfg, r.player, "loaded_die")
	DebugJump.go(game, r, "boss")
	game.show_current()
	var panel: Control = game.current.find_child("SealPanel", true, false)
	assert_true(panel != null, "seal panel shown")
	assert_true(panel.find_child("RedX", true, false) != null, "with a red X")
	assert_true(game.current.btn_relic.get_node_or_null("RedX") != null, "Loaded Die button crossed out")
	r.cfg.data.bosses.seal.kinds = ["relic", "companion", "suit", "card"]
	game.queue_free()

## KAN-112 playtest: after a full team swapped a companion, "Your team" still showed the one that
## left. The row now swaps: the leaver slides out (a ghost), the new one grows in, then the ghost goes.
func test_reward_team_row_swaps_on_keep() -> void:
	pending = true
	var tree := Engine.get_main_loop() as SceneTree
	for full in [true, false]:
		var team: Array = ["7S", "9C"] if full else ["7S"]
		var game = _game_with_team(team, "reward")
		var run: Run = game.run
		var slots := Companions.slots(run.cfg)
		while full and run.player.companions.size() < slots:
			run.player.companions.append("4H")
		Companions.sync_bonds(run.player)
		run.reward.companion_choices = ["KS"]
		run.reward.companion_growth = []
		for i in run.player.companions.size():
			run.reward.companion_growth.append({"slot": i, "from": run.player.companions[i], "xp_from": 0, "stars_from": 0, "gain": 0,
				"to": run.player.companions[i], "xp": 0, "stars": 0})
		game.show_current()
		var s = game.current
		var leaving: String = run.player.companions[0]
		if full:
			s._keep("KS")
			var release: Array = _live_buttons(s, "Release")
			assert_true(release.size() >= 1, "asked who leaves")
			release[0].pressed.emit()  # slot 0 leaves
		else:
			s._keep("KS")
		var slot := 0 if full else 1
		assert_eq(run.player.companions[slot], "KS")
		s = game.current
		var row = s.find_children("Team_%d" % slot, "", true, false).filter(func(x): return Modal._alive(x))
		assert_eq(row.size(), 1, "a row for slot %d" % slot)
		var texts: Array = row[0].find_children("*", "Label", true, false).map(func(l): return l.text)
		assert_true(texts.any(func(t): return t.contains("Nightfang") or t.contains("K♠")), "the new one shows: %s" % str(texts))
		assert_false(texts.any(func(t): return t.contains(s._companion_title(leaving))), "the leaver is gone from the row")
		var ghost = s.find_children("LeavingGhost", "", true, false).filter(func(x): return Modal._alive(x))
		assert_eq(ghost.size(), 1 if full else 0, "a leaving ghost only when someone left")
		await tree.create_timer(1.3).timeout
		assert_eq(s.find_children("LeavingGhost", "", true, false).filter(func(x): return Modal._alive(x)).size(), 0, "ghost gone")
		assert_eq(row[0].modulate.a, 1.0, "new row fully shown")
		assert_eq(row[0].scale, Vector2.ONE)
		game.queue_free()
		await tree.process_frame
	done()

## KAN-107: a card can be chosen before or after the companion; Continue finishes the reward.
func test_reward_card_then_companion_then_continue() -> void:
	var game = _game_at("reward")
	var run: Run = game.run
	run.reward.companion_choices = ["5S"]
	game.show_current()
	var s = game.current
	var deck := run.player.deck.size()
	var code: String = run.reward.card_choices[0]
	var offers: Array = s.find_children("*", "CardView", true, false).filter(func(v): return v.payload is Card and not v.is_queued_for_deletion() and run.reward.card_choices.has(v.payload.code()))
	offers[0].clicked.emit(offers[0])
	assert_eq(run.screen, "reward", "choosing a card does not leave")
	assert_eq(s.picked_card, code)
	assert_eq(run.player.deck.size(), deck, "not taken yet")
	s._keep("5S")
	assert_eq(run.screen, "reward", "keeping a companion does not leave")
	assert_eq(s.picked_card, code, "the choice survives the refresh")
	var cont: Button = s.find_children("*", "Button", true, false).filter(func(x): return x.text == "Continue" and not x.is_queued_for_deletion())[0]
	cont.pressed.emit()
	assert_eq(run.player.deck.size(), deck + 1, "Continue takes the chosen card")
	assert_eq(run.screen, "map")
	game.queue_free()

## KAN-107: on a Boss reward (relic panel, heal line, draft) the Continue button stays on screen.
func test_boss_reward_continue_on_screen() -> void:
	pending = true
	var game = _game_at("reward")
	var run: Run = game.run
	run.encounter_def["type"] = Encounter.BOSS
	run.reward.relic = "lucky_coin"
	run.reward.heal_next_act = true
	game.show_current()
	var s = game.current
	var offers: Array = s.find_children("*", "CardView", true, false).filter(func(v): return v.payload is Card and run.reward.card_choices.has(v.payload.code()))
	offers[0].clicked.emit(offers[0])
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var cont: Button = game.current.find_children("*", "Button", true, false).filter(func(x): return x.text == "Continue" and not x.is_queued_for_deletion())[0]
	var r: Rect2 = cont.get_global_rect()
	assert_true(r.end.y <= 720.0 and r.end.x <= 1280.0, "on screen: %s" % r)
	# The chosen card lifts 18 px and its gold outline reaches ~8 px further: clear of Continue.
	var chosen = game.current.find_children("*", "CardView", true, false).filter(func(v): return v.payload is Card and v.selected and not v.is_queued_for_deletion())[0]
	assert_true(chosen.get_global_rect().position.y - 26.0 >= r.end.y, "lifted card overlaps Continue: card top %s, button bottom %s" % [chosen.get_global_rect().position.y, r.end.y])
	game.queue_free()
	done()

## KAN-107 playtest: the companion nudge buttons sometimes ignored clicks. After a card's options
## close, the (empty) options box must not sit over the nudge buttons catching the mouse.
func test_closed_card_options_do_not_block_nudge_buttons() -> void:
	var game = _game_at("combat")
	var s = game.current
	var c: Combat = s.combat
	s._handle(c.select_target(c.lineup[0].id))
	s._handle(c.roll(2))
	s.rolling = false
	c.dice = [4, 3]
	s._refresh()
	var most := -1
	var pick = null
	for v in s.hand_box.get_children():
		var n: int = s._card_options(v.payload).size()
		if n > most:
			most = n
			pick = v
	s._on_hand_card_clicked(pick)
	assert_true(s.options_box.get_child_count() > 0, "options open")
	s._on_hand_card_clicked(pick)  # deselect
	var nudge := Rect2(s.nudge_box.position, s.nudge_box.get_combined_minimum_size())
	var box := Rect2(s.options_box.position, s.options_box.size)
	assert_eq(s.options_box.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the box never takes the mouse")
	assert_false(box.has_area() and box.intersects(nudge), "an empty options box kept its size over the nudge buttons: %s" % box)
	game.queue_free()
