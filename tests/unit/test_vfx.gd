extends TestCase
## VFX layer (docs/vfx-plan.md): every effect is visual only, has its own toggle, never touches the
## global random stream, and with all toggles off nothing changes.

func _vfx() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("VFX")

func test_autoload_and_toggles() -> void:
	assert_true(_vfx() != null, "VFX autoload is loaded")
	var old := VFXSettings.path
	VFXSettings.path = "user://test_vfx.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(VFXSettings.path))
	VFXSettings.load_settings()
	for k in VFXSettings.DEFAULTS:
		assert_true(VFXSettings.enabled(k), "%s defaults on" % k)
	VFXSettings.set_enabled("button_squash", false, true)
	VFXSettings.load_settings()
	assert_false(VFXSettings.enabled("button_squash"), "saved and loaded")
	VFXSettings.set_all(true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(VFXSettings.path))
	VFXSettings.path = old

func _button() -> Button:
	var b := Button.new()
	b.text = "Test"
	b.size = Vector2(120, 40)
	b.pivot_offset = Vector2(3, 4)
	(Engine.get_main_loop() as SceneTree).root.add_child(b)
	return b

func test_button_squash_is_visual_only_and_restores() -> void:
	VFXSettings.set_all(true)
	var b := _button()
	var presses := [0]
	b.pressed.connect(func(): presses[0] += 1)
	b.button_down.emit()
	assert_true(b.has_meta("vfx_tween"), "squash started")
	var tw: Tween = b.get_meta("vfx_tween")
	tw.custom_step(1.0)  # finish it
	assert_eq(b.scale, Vector2.ONE, "scale back to exactly 1")
	assert_eq(b.pivot_offset, Vector2(3, 4), "pivot restored")
	assert_eq(presses[0], 0, "the effect never presses the button itself")
	b.free()

func test_all_off_changes_nothing() -> void:
	VFXSettings.set_all(false)
	var b := _button()
	b.button_down.emit()
	assert_false(b.has_meta("vfx_tween"), "no tween with the toggle off")
	assert_eq(b.scale, Vector2.ONE)
	assert_eq(b.pivot_offset, Vector2(3, 4))
	b.free()
	VFXSettings.set_all(true)

func test_effects_never_touch_the_global_random_stream() -> void:
	VFXSettings.set_all(true)
	seed(424242)
	var expected := [randi(), randi(), randi()]
	seed(424242)
	var b := _button()
	for i in 5:
		b.button_down.emit()
	var vfx := _vfx()
	for i in 20:
		vfx.rng.randf()
	assert_eq([randi(), randi(), randi()], expected, "global randi() sequence unchanged by VFX")
	b.free()

func test_vfx_code_never_calls_global_random() -> void:
	for f in _files("res://vfx"):
		var src := FileAccess.get_file_as_string(f)
		for bad in ["randf(", "randi(", "randomize(", "randf_range(", "randi_range(", "shuffle(", "pick_random("]:
			for line in src.split("\n"):
				var code := line.split("#")[0]
				if code.contains(bad) and not code.contains("rng.") and not code.contains("## "):
					assert_true(false, "%s uses global %s: %s" % [f, bad, line.strip_edges()])

func _files(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(d)))
	return out

# ---- KAN-117 counter pop ------------------------------------------------------------------------

func _combat_game() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	game.run.enter_node(game.run.available_nodes()[0])
	game.show_current()
	return game

func test_counter_pop_maps_events_to_the_right_number() -> void:
	var cp = _vfx().get_node("counter_pop")
	assert_eq(cp.label_for({"type": "damage", "taken": 3, "blocked": 0}), "lbl_hp")
	assert_eq(cp.label_for({"type": "damage", "taken": 0, "blocked": 2}), "lbl_block", "all blocked: Block changes")
	assert_eq(cp.label_for({"type": "damage", "taken": 0, "blocked": 0}), "")
	assert_eq(cp.label_for({"type": "heal", "amount": 0}), "", "no heal, no pop")
	assert_eq(cp.label_for({"type": "heal", "amount": 2}), "lbl_hp")
	assert_eq(cp.label_for({"type": "gold", "amount": 3}), "lbl_gold")
	assert_eq(cp.label_for({"type": "block", "amount": 3}), "lbl_block")
	assert_eq(cp.label_for({"type": "caught", "points": 5}), "", "Points already pulses in the game: no double pop")

func test_counter_pop_hook_and_restore() -> void:
	VFXSettings.set_all(true)
	var game = _combat_game()
	var screen = game.current
	var seen := []
	var spy := func(_s, evs): seen.append_array(evs)
	_vfx().combat_events.connect(spy)
	var gold_before: int = game.run.player.gold
	var fp: String = str(screen.combat.fingerprint()) if screen.combat.has_method("fingerprint") else ""
	screen._handle([{"type": "gold", "amount": 3, "source": "test"}])
	_vfx().combat_events.disconnect(spy)
	assert_eq(seen.size(), 1, "the combat screen reports each event it handles")
	assert_eq(game.run.player.gold, gold_before, "reporting an event changes no state")
	if fp != "":
		assert_eq(str(screen.combat.fingerprint()), fp)
	var l: Label = screen.lbl_gold
	_vfx().get_node("counter_pop").pop(l)
	assert_true(l.scale.x > 1.0, "the number pops")
	(l.get_meta("vfx_tween") as Tween).custom_step(1.0)
	assert_eq(l.scale, Vector2.ONE, "scale back to exactly 1")
	assert_false(l.has_meta("vfx_pivot"), "pivot restored")
	game.free()

func test_counter_pop_off_does_nothing() -> void:
	VFXSettings.set_all(false)
	var game = _combat_game()
	var screen = game.current
	_vfx().get_node("counter_pop")._on_events(screen, [{"type": "gold", "amount": 3}])
	assert_false(screen.lbl_gold.has_meta("vfx_tween"))
	assert_eq(screen.lbl_gold.scale, Vector2.ONE)
	game.free()
	VFXSettings.set_all(true)

func test_counter_pop_survives_the_container_resorting() -> void:
	VFXSettings.set_all(true)
	var game = _combat_game()
	var l: Label = game.current.lbl_gold
	_vfx().get_node("counter_pop").pop(l)
	l.get_parent().notification(Container.NOTIFICATION_SORT_CHILDREN)  # what a new number triggers
	assert_eq(l.scale, Vector2.ONE, "the container resets scale (why the tween needs an explicit start)")
	(l.get_meta("vfx_tween") as Tween).custom_step(0.03)
	assert_true(l.scale.x > 1.1, "the pop still plays after the reset (%.2f)" % l.scale.x)
	(l.get_meta("vfx_tween") as Tween).custom_step(1.0)
	assert_eq(l.scale, Vector2.ONE)
	game.free()

# ---- KAN-118 damage splatter --------------------------------------------------------------------

func test_damage_splatter_bursts_bounded_and_frees() -> void:
	VFXSettings.set_all(true)
	var ds = _vfx().get_node("damage_splatter")
	assert_eq(ds.drops_for(1), 11)
	assert_eq(ds.drops_for(30), VFXBurst.MAX, "particle count is bounded")
	var game = _combat_game()
	var layer: CanvasLayer = _vfx().layer
	var before := layer.get_child_count()
	ds._on_events(game.current, [{"type": "damage", "amount": 4, "taken": 4, "blocked": 0}])
	assert_eq(layer.get_child_count(), before + 1, "one burst on the overlay layer")
	var b: VFXBurst = layer.get_child(layer.get_child_count() - 1)
	assert_eq(b.parts.size(), ds.drops_for(4))
	for i in 60:
		b._process(1.0 / 30.0)
	assert_true(b.is_queued_for_deletion(), "frees itself when done")
	ds._on_events(game.current, [{"type": "damage", "amount": 4, "taken": 0, "blocked": 4}])
	assert_eq(layer.get_child_count(), before + 1, "a fully blocked hit doesn't splatter")
	game.free()

func test_damage_splatter_off_does_nothing() -> void:
	VFXSettings.set_all(false)
	var game = _combat_game()
	var layer: CanvasLayer = _vfx().layer
	var before := layer.get_child_count()
	_vfx().get_node("damage_splatter")._on_events(game.current, [{"type": "damage", "amount": 4, "taken": 4, "blocked": 0}])
	assert_eq(layer.get_child_count(), before)
	game.free()
	VFXSettings.set_all(true)

# ---- KAN-119 boss shimmer -----------------------------------------------------------------------

func _card(path: String) -> CardView:
	var cv := CardView.new().setup(Art.tex(path), 1.0, null)
	(Engine.get_main_loop() as SceneTree).root.add_child(cv)
	return cv

func test_boss_shimmer_only_on_boss_cards_and_leaves_the_art_alone() -> void:
	VFXSettings.set_all(true)
	var bs = _vfx().get_node("boss_shimmer")
	var boss := _card("res://Assets/Monsters/bosses/boss-joker.png")
	var plain := _card("res://Assets/Monsters/cards/monster-spades-5.png")
	var art_tex = boss.content().texture
	var art_mat = boss.content().material
	var o: TextureRect = bs.add_shimmer(boss)
	assert_true(o != null and boss.content().has_node("VFXShimmer"), "boss card shimmers")
	assert_eq(o.mouse_filter, Control.MOUSE_FILTER_IGNORE, "clicks and tooltips still reach the card")
	assert_eq(boss.content().texture, art_tex, "card texture untouched")
	assert_eq(boss.content().material, art_mat, "card material untouched")
	assert_true(bs.add_shimmer(boss) == null, "only once per card")
	assert_true(bs.add_shimmer(plain) == null, "ordinary Monsters don't shimmer")
	boss.free()
	plain.free()

func test_boss_shimmer_off_does_nothing() -> void:
	VFXSettings.set_all(false)
	var boss := _card("res://Assets/Monsters/bosses/boss-king-of-beasts.png")
	assert_true(_vfx().get_node("boss_shimmer").add_shimmer(boss) == null)
	assert_false(boss.content().has_node("VFXShimmer"))
	boss.free()
	VFXSettings.set_all(true)

func test_boss_shimmer_phase_is_stable_across_rebuilds() -> void:
	var bs = _vfx().get_node("boss_shimmer")
	var p := "res://Assets/Monsters/bosses/boss-joker.png"
	assert_eq(bs.phase_for(p), bs.phase_for(p), "same Boss, same phase: no restart when combat rebuilds")
	assert_ne(bs.phase_for(p), bs.phase_for("res://Assets/Monsters/bosses/boss-witch-queen.png"))

# ---- KAN-120 logo bob ---------------------------------------------------------------------------

func _title() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	return game

func test_logo_bob_letters_line_up_with_the_logo() -> void:
	VFXSettings.set_all(true)
	var game = _title()
	var logo: LogoView = game.current.get_node("Logo")
	var rect := logo.get_rect()
	var lb = _vfx().get_node("logo_bob")
	var box: Control = lb.attach(logo)
	assert_true(box != null, "title logo gets per-letter copies")
	var body: Control = box.get_child(2)  # layers: glow, shadow, body, top – drawn in that order
	assert_eq(box.get_child_count(), 4, "drawn layer by layer, like the logo")
	assert_eq(body.get_child_count(), logo.text.length())
	for i in logo.text.length():  # each letter starts where it starts in the whole word (kerning included)
		assert_eq(body.get_child(i).position.x, LogoView.text_width(logo.font_px, logo.text.substr(0, i)))
	var last: Control = body.get_child(logo.text.length() - 1)
	var end := last.position.x + LogoView.text_width(logo.font_px, logo.text.right(1))
	assert_near(end, LogoView.text_width(logo.font_px), 4.0, "the last letter ends where the word ends")
	assert_eq(logo.get_rect(), rect, "the logo's own rect is unchanged (layout untouched)")
	lb._process(0.5)
	var moved := false
	for c in body.get_children():
		moved = moved or c.position.y != 0.0 or c.rotation != 0.0
	assert_true(moved, "letters bob")
	for i in logo.text.length():
		assert_eq(box.get_child(0).get_child(i).rotation, body.get_child(i).rotation, "a letter's glow moves with it")
	game.free()

func test_logo_bob_only_on_title_and_off_does_nothing() -> void:
	var lb = _vfx().get_node("logo_bob")
	var side := LogoView.fit(230, 84)
	assert_false(lb.is_title_logo(side), "side-panel logos stay still")
	side.free()
	VFXSettings.set_all(false)
	var game = _title()
	var logo: LogoView = game.current.get_node("Logo")
	assert_true(lb.attach(logo) == null)
	assert_false(logo.has_node("VFXLetters"))
	for c in logo.get_children():
		assert_true((c as CanvasItem).visible, "logo drawn as usual")
	game.free()
	VFXSettings.set_all(true)

# ---- KAN-121 treasure burst ---------------------------------------------------------------------

func _treasure_game(t: Dictionary) -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	DebugJump.go(game, game.run, "treasure")
	game.run.screen = "treasure"  # not every random map has a treasure room for the jump to find
	game.run.treasure = t
	game.show_current()
	return game

func test_treasure_burst_springs_every_kind_of_find() -> void:
	VFXSettings.set_all(true)
	var tb = _vfx().get_node("treasure_burst")
	for t in [{"kind": "gold", "gold": 59}, {"kind": "relic", "relic": "lucky_coin"}, {"kind": "rare_card", "card": "QH"}]:
		var game = _treasure_game(t)
		var center: Control = game.current.find_child("TreasureCenter", true, false)
		assert_true(center != null, "%s: treasure screen" % t.kind)
		var items: Array = tb.finds(center)
		assert_true(items.size() >= 1, "%s: the find is animated" % t.kind)
		for c in items:
			assert_false(c is Button, "Continue is never animated")
			tb.spring(c)
			assert_true(c.scale.x < 1.0)
			(c.get_meta("vfx_tween") as Tween).custom_step(1.0)
			assert_eq(c.scale, Vector2.ONE, "%s: back to full size" % t.kind)
		var bursts: Array = tb.burst(Vector2(700, 360))
		var n := 0
		for b in bursts:
			n += b.parts.size()
			b.free()
		assert_true(n > 0 and n <= 2 * VFXBurst.MAX, "confetti bounded (%d)" % n)
		game.free()

func test_treasure_burst_off_does_nothing() -> void:
	VFXSettings.set_all(false)
	var game = _treasure_game({"kind": "gold", "gold": 59})
	var center: Control = game.current.find_child("TreasureCenter", true, false)
	var before: int = _vfx().layer.get_child_count()
	_vfx().get_node("treasure_burst").celebrate(center)
	for c in _vfx().get_node("treasure_burst").finds(center):
		assert_eq(c.scale, Vector2.ONE)
		assert_false(c.has_meta("vfx_tween"))
	assert_eq(_vfx().layer.get_child_count(), before)
	game.free()
	VFXSettings.set_all(true)

func test_treasure_confetti_is_drawn_behind_the_find() -> void:
	VFXSettings.set_all(true)
	var game = _treasure_game({"kind": "relic", "relic": "lucky_coin"})
	var center: Control = game.current.find_child("TreasureCenter", true, false)
	var bursts: Array = _vfx().get_node("treasure_burst").burst(Vector2(700, 360), center)
	for b in bursts:
		assert_eq(b.get_parent(), center.get_parent(), "in the screen, not on top")
		assert_true(b.get_index() < center.get_index(), "drawn before (under) the treasure column")
	game.free()

# ---- KAN-122 reward flip ------------------------------------------------------------------------

func _reward_game() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	DebugJump.go(game, game.run, "reward")
	game.show_current()
	return game

func _draft(screen: Node) -> Array:
	return screen.find_children("*", "CardView", true, false).filter(func(v): return v.payload is Card and Modal._alive(v))

func test_reward_flip_shows_the_back_then_the_face() -> void:
	VFXSettings.set_all(true)
	var game = _reward_game()
	var cards := _draft(game.current)
	assert_true(cards.size() >= 2, "reward draft on screen")
	var cv: CardView = cards[0]
	var tw: Tween = _vfx().get_node("reward_flip").flip(cv)
	assert_true(cv.content().has_node("VFXBack"), "starts face-down (the game's card back)")
	assert_eq((cv.content().get_node("VFXBack") as TextureRect).texture, Art.card_back())
	tw.custom_step(0.05)
	assert_true(cv.content().scale.x < 1.0, "turning edge-on")
	tw.custom_step(1.0)
	assert_eq(cv.content().scale, Vector2.ONE, "face-up at full size")
	assert_eq(cv.texture, cv.content().texture, "the card's face is its own art")
	game.free()

func test_reward_flip_only_on_reward_and_only_first_build() -> void:
	VFXSettings.set_all(true)
	var rf = _vfx().get_node("reward_flip")
	var game = _reward_game()
	var cards := _draft(game.current)
	assert_true(rf.reward_screen_of(cards[0]) != null)
	game.current.set_meta("vfx_flip_frame", Engine.get_process_frames() - 5)  # first reveal was earlier
	rf._maybe_flip(cards[0])
	assert_false(cards[0].content().has_node("VFXBack"), "a rebuild after a click doesn't flip again")
	game.free()
	var shop = load("res://scenes/main.tscn").instantiate()
	shop.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(shop)
	DebugJump.go(shop, shop.run, "shop")
	shop.show_current()
	for v in _draft(shop.current):
		assert_true(rf.reward_screen_of(v) == null, "shop cards don't flip")
	shop.free()

func test_reward_flip_off_does_nothing() -> void:
	VFXSettings.set_all(false)
	var game = _reward_game()
	var cards := _draft(game.current)
	game.current.remove_meta("vfx_flip_frame") if game.current.has_meta("vfx_flip_frame") else null
	_vfx().get_node("reward_flip")._maybe_flip(cards[0])
	assert_false(cards[0].content().has_node("VFXBack"))
	assert_eq(cards[0].content().scale, Vector2.ONE)
	game.free()
	VFXSettings.set_all(true)

# ---- KAN-123 monster fly-in ---------------------------------------------------------------------

func _lineup_cards(game) -> Array:
	return game.current.find_children("*", "CardView", true, false).filter(func(v): return v.payload is Monster and Modal._alive(v))

func test_monster_fly_in_lands_and_restores() -> void:
	VFXSettings.set_all(true)
	var game = _combat_game()
	var cards := _lineup_cards(game)
	assert_true(cards.size() >= 1, "Monsters on the board")
	var cv: CardView = cards[0]
	var tw: Tween = _vfx().get_node("monster_fly_in").fly(cv)
	assert_true(cv.content().position.y < 0.0, "starts above its slot")
	assert_eq(cv.content().modulate.a, 0.0)
	tw.custom_step(2.0)
	assert_eq(cv.content().position.y, -18.0 if cv.selected else 0.0, "lands in its slot")
	assert_eq(cv.content().scale, Vector2.ONE)
	assert_eq(cv.content().modulate.a, 1.0)
	game.free()

func test_monster_fly_in_only_on_arrival() -> void:
	VFXSettings.set_all(true)
	var fi = _vfx().get_node("monster_fly_in")
	var game = _combat_game()
	var cards := _lineup_cards(game)
	var cv: CardView = cards[0]
	assert_true(fi.combat_screen_of(cv) != null)
	var screen = fi.combat_screen_of(cv)
	var seen := {}
	seen[cv.payload.get_instance_id()] = [Engine.get_process_frames() - 3, 0]  # arrived a few frames ago
	screen.set_meta("vfx_seen_monsters", seen)
	cv.content().position.y = 0.0
	fi._maybe_fly(cv)
	assert_eq(cv.content().position.y, 0.0, "a Monster already on the board doesn't fly in again on a rebuild")
	screen.set_meta("vfx_seen_monsters", {})
	fi._maybe_fly(cv)
	assert_true(cv.content().position.y < 0.0, "a new arrival flies in")
	assert_true(screen.get_meta("vfx_seen_monsters").has(cv.payload.get_instance_id()))
	cv.content().position.y = 0.0
	fi._maybe_fly(cv)  # the screen rebuilt the lineup again in the same frame: still arriving
	assert_true(cv.content().position.y < 0.0, "a rebuild in the arrival frame still flies in")
	game.free()

func test_monster_fly_in_off_does_nothing() -> void:
	VFXSettings.set_all(false)
	var game = _combat_game()
	var cv: CardView = _lineup_cards(game)[0]
	var screen = _vfx().get_node("monster_fly_in").combat_screen_of(cv)
	screen.set_meta("vfx_seen_monsters", {})
	_vfx().get_node("monster_fly_in")._maybe_fly(cv)
	assert_eq(cv.content().position.y, 0.0)
	assert_eq(cv.content().modulate.a, 1.0)
	game.free()
	VFXSettings.set_all(true)

# ---- KAN-124 boss intro -------------------------------------------------------------------------

func _boss_game() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	DebugJump.go(game, game.run, "boss")
	game.show_current()
	return game

func _boss_card(game) -> CardView:
	for v in _lineup_cards(game):
		if v.payload.is_boss:
			return v
	return null

func test_boss_intro_slams_and_restores() -> void:
	VFXSettings.set_all(true)
	var game = _boss_game()
	var cv := _boss_card(game)
	assert_true(cv != null, "Boss on the board")
	var screen: Control = game.current
	var home := screen.position
	var bi = _vfx().get_node("boss_intro")
	var tw: Tween = bi.slam(cv, screen)
	assert_true(cv.content().position.y < -100.0, "falls from high above")
	tw.custom_step(0.3)  # landed: shake and dust start
	var shake: Tween = screen.get_meta("vfx_shake")
	assert_true(shake != null and shake.is_valid(), "the screen shakes on landing")
	tw.custom_step(2.0)
	shake.custom_step(2.0)
	assert_eq(screen.position, home, "screen shake restored exactly")
	assert_eq(cv.content().position.y, -18.0 if cv.selected else 0.0)
	assert_eq(cv.content().scale, Vector2.ONE)
	assert_eq(cv.content().modulate.a, 1.0)
	var bursts: Array = bi.dust(Vector2(600, 300))
	for b in bursts:
		assert_true(b.parts.size() <= VFXBurst.MAX)
		b.free()
	game.free()

func test_boss_intro_once_and_only_for_bosses() -> void:
	VFXSettings.set_all(true)
	var bi = _vfx().get_node("boss_intro")
	var game = _boss_game()
	var cv := _boss_card(game)
	game.current.set_meta("vfx_boss_slam", [cv.payload.get_instance_id(), Engine.get_process_frames() - 4])
	cv.content().position.y = 0.0
	bi._maybe_slam(cv)
	assert_eq(cv.content().position.y, 0.0, "no second slam on a rebuild")
	game.free()
	var g2 = _combat_game()
	for v in _lineup_cards(g2):
		assert_false(v.payload.is_boss, "a normal fight has no Boss to slam")
	g2.free()

func test_boss_intro_off_leaves_the_boss_to_fly_in() -> void:
	VFXSettings.set_all(true)
	VFXSettings.set_enabled("boss_intro", false)
	var game = _boss_game()
	var cv := _boss_card(game)
	var home: Vector2 = game.current.position
	game.current.remove_meta("vfx_boss_slam") if game.current.has_meta("vfx_boss_slam") else null
	_vfx().get_node("boss_intro")._maybe_slam(cv)
	assert_false(game.current.has_meta("vfx_shake"), "no shake")
	assert_eq(game.current.position, home)
	game.current.set_meta("vfx_seen_monsters", {})
	_vfx().get_node("monster_fly_in")._maybe_fly(cv)
	assert_true(cv.content().position.y < 0.0, "with boss_intro off the Boss flies in like any Monster")
	game.free()
	VFXSettings.set_all(true)
