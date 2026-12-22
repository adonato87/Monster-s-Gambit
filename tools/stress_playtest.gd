## Stress playtest (KAN-173): plays loops of 3 full runs per window on one growing profile, through the
## real screens, and checks what a player would notice.
##
##   godot4 --resolution 1280x720 --path . --script tools/stress_playtest.gd -- \
##       window=0 loops=10 speed=6 out=/abs/qa_out/stress
##
## Per window: <out>/w<k>/ holds data/ (its own profile, history, save, settings: the player's files are
## never touched), current/ (this run's screenshots, emptied at the start of each run), bugs/ (a run
## that broke a rule: shots, events.log, repro.json) and issues/ (layout problems, one folder each,
## kept once however often they recur). stress.log has one line per run and per issue.
##
## Each run: title → New Run (Run setup, a random unlocked Challenge) → map → fights (bot choices, sent
## through the combat screen as a player's clicks are) → rewards / shop / rest / treasure (real
## buttons) → summary → Main Menu. After each run: the Vault (buy, equip, switch looks, deck and back),
## the Achievements page and the Bestiary. Checks:
##  - looks: every card picture on every screen uses the chosen Vault look for its card and back
##    (base art shown for an equipped card is a bug), and Art's looks match the saved profile;
##  - Vault: a purchase costs its price, is owned and in use, survives a reload, and the title's
##    Vault button shows the new gold;
##  - achievements: what the run unlocked equals what record_run gives from the profile before the run;
##    nothing whose condition is met is left locked; rewards are granted and in use; the summary
##    lines, pop-ups, title count and Achievements page agree;
##  - Trophy row (§15): screen row = core row once the celebration is over;
##  - layout, on every screen: text or buttons off the screen, spilling out of their panel, buttons
##    overlapping buttons, text overlapping text.
extends SceneTree

const SHOT_EVERY_CATCH := true

var out := ""
var window := 0
var loops := 10
var speed := 6.0
var bot := "strong"
var until_unix := 0.0  # stop starting runs after this time (until=HH:MM, local; the next such time)
var game: Node
var dir := ""
var cur := ""
var cfg: GameConfig
var rng := RandomNumberGenerator.new()
var log_lines: Array = []
var step := 0
var shot_n := 0
var seen_issues := {}
var run_count := 0
var stats := {"runs": 0, "wins": 0, "bugs": 0, "issues": 0, "bought": 0, "achievements": 0, "catches": 0, "hands": 0}

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"window": window = int(kv[1])
			"loops": loops = int(kv[1])
			"speed": speed = float(kv[1])
			"out": out = kv[1]
			"bot": bot = kv[1]
			"until": until_unix = _next_time(kv[1])
	if out == "":
		out = ProjectSettings.globalize_path("res://qa_out/stress")
	dir = "%s/w%d" % [out, window]
	cur = dir + "/current"
	_main.call_deferred()

## The next local time HH:MM from now, as a Unix time.
func _next_time(hhmm: String) -> float:
	var parts := hhmm.split(":")
	var now := Time.get_unix_time_from_system()
	var bias: float = float(Time.get_time_zone_from_system().bias) * 60.0
	var local_now: float = now + bias
	var day_start := floorf(local_now / 86400.0) * 86400.0
	var t := day_start + int(parts[0]) * 3600 + int(parts[1]) * 60
	if t <= local_now:
		t += 86400.0
	return t - bias

func _past_deadline() -> bool:
	return until_unix > 0.0 and Time.get_unix_time_from_system() >= until_unix

func _main() -> void:
	for d in ["bugs", "issues", "data"]:
		DirAccess.make_dir_recursive_absolute(dir + "/" + d)
	Profile.path = dir + "/data/profile.json"
	RunHistory.path = dir + "/data/history.json"
	SaveGame.path = dir + "/data/save.json"
	Settings.path = dir + "/data/settings.json"
	cfg = GameConfig.default_config()
	rng.seed = 1000 + window
	# Issues already reported by this window (a relaunch carries on without repeating them).
	for d in DirAccess.get_directories_at(dir + "/issues"):
		seen_issues[d] = true
	run_count = RunHistory.runs().size()
	Engine.time_scale = speed
	var t0 := Time.get_ticks_msec()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await _frames(5)
	for loop in loops:
		if _past_deadline():
			break
		for i in 3:
			var s := window * 100000 + run_count * 7 + 1
			var why: String = await _run(s)
			run_count += 1
			stats.runs += 1
			if why != "":
				stats.bugs += 1
			_log_line("run %d seed %d: %s" % [run_count, s, "OK" if why == "" else "BUG " + why])
			if why != "":
				# A broken run may leave screens in a bad state: start from a fresh game.
				game.queue_free()
				await _frames(2)
				game = load("res://scenes/main.tscn").instantiate()
				root.add_child(game)
				await _frames(5)
			else:
				await _between_runs()
		await _audit_menus("loop %d" % (loop + 1))
		_log_line("loop %d done: %s" % [loop + 1, JSON.stringify(stats)])
	_log_line("DONE window %d %s %.0fs" % [window, JSON.stringify(stats), (Time.get_ticks_msec() - t0) / 1000.0])
	_clear(cur)
	quit(0)

# ---- one run ----------------------------------------------------------------------------------------

func _run(s: int) -> String:
	_clear(cur)
	DirAccess.make_dir_recursive_absolute(cur)
	log_lines = []
	step = 0
	shot_n = 0
	var before: Dictionary = Profile.load_profile().duplicate(true)
	_before = before
	var why := await _start_from_title(s)
	if why != "":
		return _keep_bug(s, why)
	var r: Run = game.run
	var last_screen := ""
	for guard in 20000:
		if why != "":
			break
		var path := _screen_path()
		if path != last_screen:
			last_screen = path
			await _frames(3)
			await _shot(path.get_file().get_basename())
			why = _check_looks(path)
			if why == "":
				await _check_layout(path.get_file().get_basename())
		if r.is_over() and path.ends_with("summary_screen.gd"):
			break
		match r.screen:
			"combat":
				if path.ends_with("combat_screen.gd") and game.current.combat == r.combat and not r.combat.is_over():
					why = await _fight_turn(game.current, r)
					if why == "__continued__":
						why = ""
						r = game.run
				else:
					await _frames(1)
			"map":
				if path.ends_with("map_screen.gd") and not r.available_nodes().is_empty():
					var roll := rng.randf()
					if roll < 0.12:
						why = await _save_and_continue(r)
						if why != "":
							break
						r = game.run
						continue
					elif roll < 0.3:
						await _visit_overlays_in_run()
						continue
					var id := Bots._choose_node(r, bot)
					_note("map → node %d" % id)
					_press(game.current.buttons[id])
				await _frames(2)
			"reward", "shop", "rest", "treasure":
				if path.ends_with("node_screen.gd") and rng.randf() < 0.06 and not Modal.any_open(self):
					why = await _save_and_continue(r)
					r = game.run
					await _frames(2)
					continue
				if path.ends_with("node_screen.gd"):
					why = await _node_step(r)
				await _frames(2)
			_:
				await _frames(1)
	if why == "" and not (r.is_over() and _screen_path().ends_with("summary_screen.gd")):
		why = "run did not reach the summary (screen %s, run screen %s)" % [_screen_path().get_file(), r.screen]
	if why == "":
		stats.wins += 1 if r.screen == "victory" else 0
		await _frames(30)  # pop-ups slide in; the report is recorded in the game's _process
		why = await _check_summary(r, before)
	if why != "":
		return _keep_bug(s, why)
	if rng.randf() < 0.3:
		await _open_and_check(_find_button(game.current, "View Deck"), "summary_deck")
	# Back to the title.
	var menu := _find_button(game.current, "Main Menu")
	if menu == null:
		return _keep_bug(s, "no Main Menu button on the summary")
	_press(menu)
	await _frames(5)
	if game.current.get("seed_edit") == null:
		return _keep_bug(s, "Main Menu did not return to the title")
	return ""

func _start_from_title(s: int) -> String:
	if game.current.get("seed_edit") == null:
		game.show_title()
		await _frames(3)
	var t = game.current
	t.seed_edit.text = str(s)
	_press(_find_button(t, "Seeded Run"))
	await _frames(3)
	# New-run question (a saved run), then the Run setup panel when there is a choice.
	var yes := _find_named(game, "Yes")
	if yes:
		_press(yes)
		await _frames(3)
	var start := _find_button(game, "Start run")
	if start:
		var levels := game.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled and (b.text == "Normal" or (b.text.is_valid_int() and b.text.length() <= 2)))
		if not levels.is_empty():
			_press(levels[rng.randi_range(0, levels.size() - 1)])
			await _frames(2)
		await _shot("run_setup")
		await _check_layout("run_setup")
		_press(_find_button(game, "Start run"))
		await _frames(3)
		# With a saved run, the setup's Start asks "Start a new run? Your saved run will be lost."
		var yes2 := _find_named(game, "Yes")
		if yes2:
			_press(yes2)
			await _frames(3)
	if game.run == null or game.run.is_over() or game.current.get("seed_edit") != null:
		return "New Run did not start a run"
	_note("run seed %d challenge %d" % [s, int(game.run.setup.challenge)])
	return ""

# ---- fights (as tools/trophy_playtest.gd: bot choices sent through the combat screen) ---------------

var model: Array = []
var model_combat: Combat = null
var _before := {}

func _fight_turn(screen, r: Run) -> String:
	var c: Combat = r.combat
	var wr: WeakRef = weakref(screen)
	if c != model_combat:  # a new fight: its row starts empty
		model = []
		model_combat = c
	if c.turn >= 100:
		return "fight passed 100 turns"
	await _until(func(): return _gone(wr) or not wr.get_ref().rolling, 20.0)
	if _gone(wr) or c.is_over():
		return ""
	if c.attempts_left > 0 and not c.lineup.is_empty() and not c.has_roll() and rng.randf() < 0.04:
		await _until(func(): return _gone(wr) or not wr.get_ref().trophy_view.holding(), 10.0)
		var w2 := await _save_and_continue(r)
		if w2 != "":
			return w2
		model = game.run.combat.trophy_row.map(func(m): return m.card.code()) if game.run.combat else []
		model_combat = game.run.combat
		return "__continued__"
	if c.attempts_left > 0 and not c.lineup.is_empty():
		if rng.randf() < 0.5:
			await _until(func(): return _gone(wr) or not wr.get_ref().trophy_view.holding(), 10.0)
		if _gone(wr):
			return ""
		var t := Bots._choose_target(c, r.cfg, bot)
		_send(screen, c.select_target(t.id), "target %s" % (t.card.label() if t.card else "boss"))
		var n := 1 if c.odds(t.id, 1) >= c.odds(t.id, 2) else 2
		screen._clear_card_selection()
		_send(screen, c.roll(n), "roll %d" % n)
		await _until(func(): return _gone(wr) or not wr.get_ref().rolling, 20.0)
		if _gone(wr):
			return ""
		Bots._improve_roll(c, r.cfg, t, bot)
		screen._refresh()
		var before := c.caught.size()
		screen._clear_card_selection()
		var ev := c.confirm()
		var why := _apply_model(c, ev)
		_send(screen, ev, "catch!")
		if why == "":
			why = _check_core(c)
		if why == "" and c.caught.size() > before:
			stats.catches += 1
			stats.hands += ev.filter(func(e): return e.type == "trophy_hand" and str(e.hand) != "").size()
			why = await _check_row_screen(wr, c, ev)
		return why
	await _until(func(): return _gone(wr) or not wr.get_ref().end_turn_locked, 20.0)
	if _gone(wr) or c.is_over():
		return ""
	for card in Bots._usable_hand(c):
		var p := CardPlay.power_name(card)
		if p != "sharpen" and p != "mend" and CardPlay.validate(card, {"type": p}, [], cfg) == "":
			_send(screen, c.play_card(card.uid, {"type": p}), "play %s" % card.label())
	screen._clear_card_selection()
	screen.end_turn_locked = true
	screen.get_tree().create_timer(screen.END_TURN_LOCK).timeout.connect(screen._unlock_end_turn)
	var ev := c.end_turn()
	var why := _apply_model(c, ev)
	_send(screen, ev, "end turn")
	if why == "":
		why = _check_core(c)
	if why == "" and rng.randf() < 0.05 and not _gone(wr):
		screen._toggle_trophy_chart()
		await _wait(1.0)
		await _shot("hands_chart")
		await _check_layout("hands_chart")
		if not _gone(wr):
			screen._toggle_trophy_chart()
	if why == "" and rng.randf() < 0.15:
		await _frames(3)
		why = _check_looks("res://scripts/ui/combat_screen.gd")
		if why == "":
			await _check_layout("combat_screen")
	return why

func _send(screen, ev: Array, what: String) -> void:
	step += 1
	_note("%d %s → %s | row %s" % [step, what, ",".join(ev.map(func(e): return str(e.type))), str(model)])
	screen._handle(ev)

func _apply_model(c: Combat, ev: Array) -> String:
	for e in ev:
		match str(e.type):
			"trophy_row":
				if e.get("removed", false):
					var code := _code_of(c, int(e.monster))
					if not model.has(code):
						return "Regenerate removed %s, not in the row model %s" % [code, str(model)]
					model.erase(code)
				else:
					model.append(str(e.code))
					if (e.row as Array).map(func(x): return str(x)) != model:
						return "row event %s doesn't match the catches since the row emptied %s" % [str(e.row), str(model)]
			"trophy_hand":
				var cards: Array = (e.cards as Array).map(func(x): return str(x))
				if cards != model:
					return "scored %s but the last catches were %s" % [str(cards), str(model)]
				var want := Trophies.best_hand(c.cfg, cards.map(func(x): return Card.from_code(x)))
				if str(e.hand) != want:
					return "scored '%s' for %s; best hand is '%s'" % [e.hand, str(cards), want]
				model = []
	return ""

func _code_of(c: Combat, id: int) -> String:
	for m in c.encounter_deck + c.lineup + c.caught:
		if m.id == id and m.card != null:
			return m.card.code()
	return "?"

func _check_core(c: Combat) -> String:
	var row: Array = c.trophy_row.map(func(m): return m.card.code())
	if row != model:
		return "core row %s, expected %s" % [str(row), str(model)]
	return ""

func _check_row_screen(wr: WeakRef, c: Combat, ev: Array) -> String:
	await _wait(0.6)
	await _until(func(): return _gone(wr) or not wr.get_ref().rolling, 20.0)
	await _wait(0.6)
	if SHOT_EVERY_CATCH:
		await _shot("catch")
	if _gone(wr) or not c.trophy_enabled or game.current != wr.get_ref():
		return ""
	var tv: TrophyRowView = wr.get_ref().trophy_view
	var tvr: WeakRef = weakref(tv)
	var scored := ev.filter(func(e): return e.type == "trophy_hand")
	if not scored.is_empty():
		var hold := (TrophyCombo.duration(str(scored[-1].hand)) if str(scored[-1].hand) != "" else 1.0) + 0.55
		var ok: bool = await _until(func(): return _gone(tvr) or not tvr.get_ref().holding(), hold + 1.5)
		if not ok:
			return "Trophy row still shows the scored hand %.1fs after it paid" % (hold + 1.5)
	if _gone(tvr) or tv.holding():
		return ""
	await _frames(1)
	if _gone(tvr):
		return ""
	var shown := tv.slots.map(func(s): return str(s.get_meta("code", "")))
	var want := []
	for i in tv.slots.size():
		want.append(model[i] if i < model.size() else "")
	if shown != want:
		await _shot("row_mismatch")
		return "Trophy row on screen %s, core row %s" % [str(shown), str(model)]
	return ""

# ---- reward / shop / rest / treasure: real buttons ---------------------------------------------------

func _node_step(r: Run) -> String:
	var s = game.current
	match r.screen:
		"reward":
			if r.relic_pick_pending():
				var take := _find_button(s, "Take")
				if take == null:
					return "relic pick pending but no Take button"
				_note("reward: take relic")
				_press(take)
				return ""
			var offers := _card_views(s)
			if not offers.is_empty() and rng.randf() < 0.7:
				var pick: CardView = offers[rng.randi_range(0, offers.size() - 1)]
				pick.clicked.emit(pick)
				await _frames(2)
				s = game.current
			# Keep a companion now and then (the reward's companion choice, when offered).
			var keep := _find_button(s, "Keep")
			if keep and rng.randf() < 0.5 and not keep.disabled:
				_press(keep)
				await _frames(2)
				s = game.current
			var cont := _find_button(s, "Continue")
			if cont == null:
				return "reward screen without Continue"
			_note("reward: continue")
			_press(cont)
		"shop":
			var buys: Array = s.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled and (b.text == "Buy" or b.text.begins_with("Heal") or b.text.begins_with("Remove a card") or b.text.begins_with("Upgrade a card")))
			if not buys.is_empty() and rng.randf() < 0.6:
				var b: Button = buys[rng.randi_range(0, buys.size() - 1)]
				_note("shop: %s" % b.text)
				_press(b)
				await _frames(3)
				await _check_layout("node_screen_shop")
				await _finish_overlay_choice()
				return ""
			_press(_find_button(game.current, "Leave shop"))
		"rest":
			var others: Array = s.find_children("*", "Button", true, false).filter(func(x): return x.is_visible_in_tree() and not x.disabled and not x.text.begins_with("HEAL") and not x.text.begins_with("Leave") and not x.text.begins_with("View") and x.text.length() > 3 and not (x.text in ["?", "Menu", "Settings"]))
			if not others.is_empty() and rng.randf() < 0.4:
				var o: Button = others[rng.randi_range(0, others.size() - 1)]
				_note("rest: %s" % o.text.replace("\n", " "))
				_press(o)
				await _frames(3)
				await _shot("rest_choice")
				await _check_layout("rest_choice")
				await _finish_overlay_choice()
				return ""
			var b := _find_button(s, "HEAL")
			if b == null or b.disabled:
				b = _find_button(s, "Leave")
			if b == null:
				return "rest screen without HEAL or Leave"
			_note("rest: %s" % b.text)
			_press(b)
		"treasure":
			var b := _find_button(s, "Continue")
			if b == null:
				return "treasure screen without Continue"
			_press(b)
	return ""

# ---- after a run: summary, Vault, Achievements, Bestiary ---------------------------------------------

func _check_summary(r: Run, before: Dictionary) -> String:
	var summary := r.summary()
	var after: Dictionary = Profile.load_profile()
	# What record_run gives from the profile before the run.
	var expect: Dictionary = Meta.normalize(before.duplicate(true))
	Meta.record_run(cfg, expect, summary)
	var got_new: Array = (after.achievements as Array).filter(func(a): return not (before.get("achievements", []) as Array).has(a))
	var want_new: Array = (expect.achievements as Array).filter(func(a): return not (before.get("achievements", []) as Array).has(a))
	if got_new != want_new:
		return "achievements unlocked %s, expected %s" % [str(got_new), str(want_new)]
	if int(after.vault.gold) != int(expect.vault.gold):
		return "Vault gold %d after the run, expected %d (banked + rewards)" % [int(after.vault.gold), int(expect.vault.gold)]
	stats.achievements += got_new.size()
	var f := Achievements.facts(cfg, summary, after)
	for a in Achievements.list(cfg):
		if not (after.achievements as Array).has(str(a.id)) and Achievements.met(a.when, f):
			return "achievement %s's condition is met but it is locked" % a.id
	for id in got_new:
		var rw: Dictionary = Achievements.get_def(cfg, str(id)).reward
		if rw.has("deck"):
			if not Vault.owns(after.vault, str(rw.deck), str(rw.item)):
				return "achievement %s's reward %s %s not owned" % [id, rw.deck, rw.item]
	# The newest reward of each kind is in use (a later one may replace an earlier).
	var last_back := ""
	for id in got_new:
		var rw: Dictionary = Achievements.get_def(cfg, str(id)).reward
		if rw.has("deck") and str(rw.item) == Vault.BACK:
			last_back = str(rw.deck)
	if last_back != "" and str(after.vault.back) != last_back:
		return "achievement back %s granted but the back in use is '%s'" % [last_back, after.vault.back]
	if Art.looks != after.vault.equipped or Art.back_deck != str(after.vault.back):
		return "looks in use (Art) don't match the saved profile after the run"
	# Summary text and pop-ups.
	var s = game.current
	# Every new achievement is named ("⭑ Name: reward") or counted ("⭑ …and N more achievements").
	var told := 0
	var names := got_new.map(func(id): return str(Achievements.get_def(cfg, str(id)).name))
	for l in s.trainer_box.find_children("*", "Label", true, false):
		if l.is_queued_for_deletion() or not l.text.begins_with("⭑"):
			continue
		if l.text.contains("more achievement"):
			var m := RegEx.create_from_string("(\\d+) more achievement").search(l.text)
			told += int(m.get_string(1)) if m else 0
		elif names.any(func(nm): return l.text.begins_with("⭑ %s:" % nm)):
			told += 1
	if told != got_new.size():
		return "summary tells %d of %d new achievements" % [told, got_new.size()]
	var lowest := 0.0
	for l in s.trainer_box.find_children("*", "Label", true, false):
		if not l.is_queued_for_deletion():
			lowest = maxf(lowest, l.get_global_rect().end.y)
	if lowest > 524.0:
		_report_issue("summary_trainer_overflow", "the Trainer column runs to y %.0f, under the highlight boxes" % lowest, "summary_screen")
	var toasts: Array = s.find_children("Toast_*", "", true, false)
	if toasts.size() != mini(got_new.size(), 4):
		return "summary shows %d achievement pop-ups for %d new achievements" % [toasts.size(), got_new.size()]
	if not got_new.is_empty():
		_note("achievements: %s" % str(got_new))
	return ""

func _between_runs() -> void:
	await _frames(3)
	var t = game.current
	if t.get("seed_edit") == null:
		return
	var p: Dictionary = Profile.load_profile()
	var why := _check_title(p)
	if why != "":
		_report_issue("title_counts", why, "title")
	await _vault_visit()
	if rng.randf() < 0.5:
		await _achievements_visit()
	if rng.randf() < 0.3:
		await _bestiary_visit()

func _check_title(p: Dictionary) -> String:
	var t = game.current
	var vb := _find_button(t, "Vault")
	if vb == null:
		return "title has no Vault button"
	if vb.text != "Vault %d" % int(p.vault.gold):
		return "title Vault button says '%s' with %d gold in the Vault" % [vb.text, int(p.vault.gold)]
	var ab := _find_button(t, "Achievements")
	if ab and ab.text != "Achievements  %d/%d" % [(p.achievements as Array).size(), Achievements.list(cfg).size()]:
		return "title Achievements button says '%s' with %d unlocked" % [ab.text, (p.achievements as Array).size()]
	return ""

func _vault_visit() -> void:
	_press(_find_button(game.current, "Vault"))
	await _frames(3)
	var panel: CollectionPanel = game.find_child("Collection", true, false)
	if panel == null:
		_report_issue("vault_open", "the Vault button didn't open the Collection", "title")
		return
	var v: Dictionary = panel.profile.vault
	for d in Vault.deck_ids(cfg):
		if not Vault.is_open(cfg, v, d):
			continue
		var tab: Button = panel.find_child("Tab_" + d, true, false)
		_press(tab)
		await _frames(2)
		await _shot("vault_" + d)
		await _check_layout("vault_" + d)
		# Buy what this visit can afford (cheapest first, as a saver would), up to 4.
		var buyable: Array = []
		for s in Card.SUIT_LETTERS:
			for rank in ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]:
				var code: String = rank + s
				if Vault.buy_block(cfg, v, d, code) == "":
					buyable.append(code)
		buyable.sort_custom(func(a, b): return Vault.price(cfg, d, a) < Vault.price(cfg, d, b))
		for code in buyable.slice(0, 4):
			if Vault.buy_block(cfg, v, d, code) != "":
				continue
			var gold := int(v.gold)
			var price := Vault.price(cfg, d, code)
			panel.click(code)
			await _frames(2)
			var yes := _find_named(game, "Yes")
			var no := _find_named(game, "No")
			if yes == null:
				_report_issue("vault_confirm", "clicking %s %s opened no Buy question" % [d, code], "vault_" + d)
				continue
			if no and no.text != "Cancel":
				_report_issue("vault_cancel_label", "the Buy question's way out says '%s'" % no.text, "vault_" + d)
			_press(yes)
			await _frames(2)
			stats.bought += 1
			var saved: Dictionary = Profile.load_profile().vault
			var bad := ""
			if int(v.gold) != gold - price:
				bad = "bought %s %s for %d: gold %d → %d" % [d, code, price, gold, int(v.gold)]
			elif not Vault.owns(saved, d, code):
				bad = "bought %s %s but the saved profile doesn't own it" % [d, code]
			elif Vault.look(saved, code) != d or str(Art.looks.get(code, "")) != d:
				bad = "bought %s %s but it isn't in use (saved '%s', on screen '%s')" % [d, code, Vault.look(saved, code), Art.looks.get(code, "")]
			else:
				var pl: Label = panel.find_child("Price_" + code, true, false)
				if pl and pl.text != "in use":
					bad = "bought %s %s; its cell says '%s', not 'in use'" % [d, code, pl.text]
			if bad != "":
				_report_issue("vault_buy_" + d, bad, "vault_" + d)
		# Now and then: switch a look off and on, the whole deck, the base art, the back.
		var roll := rng.randf()
		if roll < 0.15 and Vault.owned_cards(v, d) > 0:
			_press(panel.find_child("UseBase", true, false))
			await _frames(2)
			if (Art.looks.values() as Array).has(d):
				_report_issue("vault_base", "Base art left %s looks in use" % d, "vault_" + d)
			_press(panel.find_child("UseDeck", true, false))
			await _frames(2)
		elif roll < 0.3:
			_press(panel.find_child("BackButton", true, false))
			await _frames(2)
		if Art.looks != Profile.load_profile().vault.equipped:
			_report_issue("vault_looks_sync", "looks in use differ from the saved profile after Vault changes on %s" % d, "vault_" + d)
	_press(panel.find_child("Close", true, false))
	await _frames(3)
	var why := _check_title(Profile.load_profile())
	if why != "":
		await _shot("title_after_vault")
		_report_issue("title_after_vault", why, "title")

func _achievements_visit() -> void:
	var b := _find_button(game.current, "Achievements")
	if b == null:
		return
	_press(b)
	await _frames(3)
	var panel: Control = game.find_child("Achievements", true, false)
	if panel == null:
		_report_issue("achievements_open", "the Achievements button didn't open the page", "title")
		return
	await _shot("achievements")
	await _check_layout("achievements")
	var p: Dictionary = Profile.load_profile()
	for a in Achievements.list(cfg):
		var row := panel.find_child("Ach_" + str(a.id), true, false)
		if row == null:
			_report_issue("achievements_row", "no row for %s" % a.id, "achievements")
			continue
		var title: Label = row.find_child("Title", true, false)
		var unlocked := (p.achievements as Array).has(str(a.id))
		if title.text.begins_with("⭑") != unlocked:
			_report_issue("achievements_state", "%s shows %s but is %s" % [a.id, title.text.left(1), "unlocked" if unlocked else "locked"], "achievements")
	_press(panel.find_child("Close", true, false))
	await _frames(2)

func _bestiary_visit() -> void:
	var b := _find_button(game.current, "Bestiary")
	if b == null:
		return
	_press(b)
	await _frames(3)
	await _shot("bestiary")
	var why := _check_looks("bestiary")
	if why != "":
		_report_issue("bestiary_looks", why, "bestiary")
	await _check_layout("bestiary")
	var close := _find_button(game.find_child("Bestiary", true, false), "Close")
	if close:
		_press(close)
	await _frames(2)

## Every few runs: Settings, the rules book and Past runs, for layout.
func _audit_menus(tag: String) -> void:
	if game.current.get("seed_edit") == null:
		return
	await _shot("title")
	await _check_layout("title")
	for name in ["Past runs", "How to Play"]:
		var b := _find_button(game.current, name)
		if b == null:
			continue
		_press(b)
		await _frames(4)
		await _shot(name.replace(" ", "_").to_lower())
		await _check_layout(name.replace(" ", "_").to_lower())
		var close := _find_button(game, "Close")
		if close == null:
			close = _find_button(game, "Back")
		if close:
			_press(close)
		await _frames(2)
		if game.current.get("seed_edit") == null:
			game.show_title()
			await _frames(3)
	_note(tag)

# ---- round 2: save/continue, overlays ---------------------------------------------------------------

## Leaves the run from the pause menu and continues it from the title: the run must come back exactly
## as it was (§KAN-034 save after every move).
func _save_and_continue(r: Run) -> String:
	var before := _run_state(r)
	PauseMenu.open(game)
	await _frames(3)
	await _shot("pause")
	await _check_layout("pause_menu")
	var menu := _find_button(game, "Main Menu")
	if menu == null:
		return "pause menu without Main Menu"
	_press(menu)
	await _frames(4)
	var t = game.current
	if t.get("seed_edit") == null:
		return "Main Menu from the pause menu did not reach the title"
	var cont := _find_button(t, "Continue")
	if cont == null:
		return "no Continue on the title after leaving a run"
	_press(cont)
	await _frames(4)
	if game.run == null:
		return "Continue did not bring the run back"
	var after := _run_state(game.run)
	_note("save/continue at %s" % r.screen)
	if after != before:
		return "the run changed across save/continue:\n  before %s\n  after  %s" % [before, after]
	return ""

## A seal names its card by label; its id is a card uid, renumbered when a save is loaded.
func _no_ids(d: Dictionary) -> Dictionary:
	var out_d := d.duplicate()
	out_d.erase("id")
	return out_d

func _run_state(r: Run) -> String:
	var p := r.player
	var fight := ""
	if r.combat != null and r.screen == "combat":
		var c := r.combat
		var codes := func(arr): return ",".join(PackedStringArray(arr.map(func(x): return x.card.code() if x is Monster and x.card else (x.code() if x is Card else "boss"))))
		fight = " | fight turn %d catches %d block %d phase %d lineup %s deck %d caught %s row %s hand %s draw %d discard %d seal %s dice %s rel %s comp %s" % [c.turn, c.attempts_left, c.player.block, c.phase,
			codes.call(c.lineup), c.encounter_deck.size(), codes.call(c.caught), codes.call(c.trophy_row), codes.call(c.piles.hand),
			c.piles.draw_pile.size(), c.piles.discard_pile.size(), JSON.stringify(_no_ids(c.seal)), str(c.dice), JSON.stringify(c.relic_uses), str(c.companion_uses)]
	return fight + " || %s | screen %s act %d node %d | hp %d/%d gold %d deck %d relics %s comps %s" % [r.fingerprint(), r.screen, r.act_index, r.current_node, p.health, p.max_health, p.gold, p.deck.size(), str(p.relics), str(p.companions.map(func(c): return str(c)) if "companions" in p else [])]

## In a run: View Deck, the pause menu's Settings and How to Play; each checked for layout.
func _visit_overlays_in_run() -> void:
	var which := rng.randi_range(0, 2)
	match which:
		0:
			await _open_and_check(_find_button(game.current, "View Deck"), "deck_view")
		1:
			PauseMenu.open(game)
			await _frames(3)
			await _open_and_check(_find_button(game, "Settings"), "settings")
			await _close_overlays()
		2:
			game.open_rules()
			await _frames(4)
			await _shot("rules")
			await _check_layout("rules_book")
			await _close_overlays()

func _open_and_check(b: Button, tag: String) -> void:
	if b == null:
		return
	_press(b)
	await _frames(4)
	await _shot(tag)
	await _check_layout(tag)
	if game.find_child("Collection", true, false) == null:
		var why := _check_looks(tag)
		if why != "":
			_report_issue(tag + "_looks", why, tag)
	await _close_overlays()

## Closes whatever overlays are open, topmost first (as Esc does).
func _close_overlays() -> void:
	for i in 6:
		if not Modal.any_open(self):
			break
		Modal.close_top(self)
		await _frames(2)

## A shop or rest choice may open a card picker: pick a card (or the first option), else cancel.
func _finish_overlay_choice() -> void:
	await _frames(2)
	for i in 3:
		if not Modal.any_open(self):
			return
		var views := _card_views(game).filter(func(v): return v.get_parent() != null and _layer(v) != game)
		if not views.is_empty() and rng.randf() < 0.7:
			var v: CardView = views[rng.randi_range(0, views.size() - 1)]
			v.clicked.emit(v)
			await _frames(3)
			await _check_layout("card_picker")
			continue
		var opt := _find_button(game, "+1 rank")
		if opt == null:
			opt = _find_button(game, "Change suit")
		if opt and rng.randf() < 0.7:
			_press(opt)
			await _frames(3)
			continue
		await _close_overlays()
	await _close_overlays()

# ---- looks: no base art for a card whose Vault look is in use ----------------------------------------

const BASE_MONSTER := "res://Assets/Monsters/cards/monster-"
const BASE_CARD := "res://Assets/Playing Cards/card-"
const BASE_BACK := "res://Assets/Playing Cards/card-back"

func _check_looks(where: String) -> String:
	if game.find_child("Collection", true, false) != null:
		return ""  # the Collection shows every deck's art on purpose
	var looks: Dictionary = Profile.load_profile().vault.equipped
	if Art.looks != looks:
		return "looks in use (Art) differ from the saved profile on %s" % where.get_file()
	var back := str(Profile.load_profile().vault.back)
	for n in game.find_children("*", "", true, false):
		var t: Texture2D = null
		if n is CardView:
			t = n.texture
		elif n is TextureRect and n.is_visible_in_tree():
			t = n.texture
		if t == null or t.resource_path == "":
			continue
		var p := t.resource_path
		if back != "" and p.begins_with(BASE_BACK):
			return "base card back on %s (%s) with the %s back in use" % [where.get_file(), _short(n), back]
		var code := _code_from_base(p)
		if code != "" and looks.has(code):
			return "base art for %s on %s (%s) with the %s look in use" % [code, where.get_file(), _short(n), looks[code]]
	return ""

func _code_from_base(p: String) -> String:
	var rest := ""
	if p.begins_with(BASE_MONSTER):
		rest = p.substr(BASE_MONSTER.length())
	elif p.begins_with(BASE_CARD) and not p.begins_with(BASE_BACK):
		rest = p.substr(BASE_CARD.length())
	else:
		return ""
	var parts := rest.get_basename().split("-")
	if parts.size() != 2:
		return ""
	var suit := Art.SUIT_FILE.find(parts[0])
	if suit < 0:
		return ""
	var n := int(parts[1])
	var key := "A" if n == 1 else ("J" if n == 11 else ("Q" if n == 12 else ("K" if n == 13 else str(n))))
	return key + Card.SUIT_LETTERS[suit]

# ---- layout ------------------------------------------------------------------------------------------

func _check_layout(where: String) -> void:
	var found := _layout_problems(where)
	if found.is_empty():
		return
	# Celebrations and pop-ups clear by themselves: only report what is still there 3 s later.
	await _wait(3.0)
	var still := _layout_problems(where)
	for k in found:
		if still.has(k):
			var e: Dictionary = still[k]
			_report_issue(k, e.what, where, e.rect)

## key -> {what, rect} for every layout problem on screen now.
func _layout_problems(where: String) -> Dictionary:
	var out_d := {}
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	var shown: Array = []
	for n in game.find_children("*", "Control", true, false):
		var c := n as Control
		if not (c is Label or c is Button or c is RichTextLabel):
			continue
		if not c.is_visible_in_tree() or c.is_queued_for_deletion() or _faded(c) or _effect(c) or _in_scroll(c):
			continue
		if (c is Label and c.text.strip_edges() == "") or (c is Button and c.text.strip_edges() == "" and c.icon == null):
			continue
		var r := c.get_global_rect()
		if r.size.x < 2 or r.size.y < 2:
			continue
		shown.append(c)
		if not view.grow(2).encloses(r):
			out_d["offscreen_%s_%s" % [where, _key(c)]] = {"what": "%s '%s' is off the screen: %s" % [c.get_class(), _text(c), str(r)], "rect": r}
			continue
		var box := _panel_of(c)
		if box and not box.get_global_rect().grow(3).encloses(r):
			out_d["spill_%s_%s" % [where, _key(c)]] = {"what": "%s '%s' spills out of its panel %s: %s vs %s" % [c.get_class(), _text(c), _short(box), str(r), str(box.get_global_rect())], "rect": r}
	for i in shown.size():
		for j in range(i + 1, shown.size()):
			var a: Control = shown[i]
			var b: Control = shown[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a) or _layer(a) != _layer(b):
				continue
			var both_buttons := a is Button and b is Button
			var both_text := (a is Label or a is RichTextLabel) and (b is Label or b is RichTextLabel)
			if not (both_buttons or both_text):
				continue
			var ra := _text_rect(a)
			var rb := _text_rect(b)
			var ov := ra.intersection(rb)
			# A real overlap covers a good share of a line, not the 2-4 px where two rows' boxes touch.
			var enough := ov.size.y >= 0.4 * minf(minf(ra.size.y, rb.size.y), 30.0) and ov.size.x >= 8.0
			if enough and ov.get_area() > (16.0 if both_buttons else 40.0):
				out_d["overlap_%s_%s_%s" % [where, _key(a), _key(b)]] = {"what": "%s '%s' overlaps %s '%s' by %s" % [a.get_class(), _text(a), b.get_class(), _text(b), str(ov.size)], "rect": ov}
	return out_d

## The layer a control is drawn in: its nearest ancestor with its own z_index (an overlay), else the
## screen. Things in different layers may cover each other on purpose.
func _layer(c: Node) -> Node:
	var n := c.get_parent()
	while n != null and n != game:
		if n is CanvasItem and (n as CanvasItem).z_index != 0:
			return n
		# A full-screen shade (deck view, card pickers, menus) or the HANDS drawer covers what's under it.
		if n is Control and n != game.current and (n as Control).size.x >= 1200 and (n as Control).size.y >= 680:
			return n
		if n.get_script() != null and str(n.get_script().resource_path).ends_with("trophy_drawer.gd"):
			return n
		n = n.get_parent()
	return game

## Animated decoration, not layout: the logo's letter layers and a screen's floating effect text.
func _effect(c: Node) -> bool:
	var fx = game.current.get("fx_layer") if is_instance_valid(game.current) else null
	var n := c.get_parent()
	while n != null:
		if n is LogoView or (fx != null and n == fx):
			return true
		n = n.get_parent()
	return false

## The part of a label actually covered by text (a label's box is often wider than its words).
func _text_rect(c: Control) -> Rect2:
	var r := c.get_global_rect()
	if c is Label and not c.autowrap_mode and c.get_line_count() <= 1:
		var font := c.get_theme_font("font")
		var fs := c.get_theme_font_size("font_size")
		var w := font.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := r.position.x
		if c.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			x += (r.size.x - w) / 2.0
		elif c.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			x += r.size.x - w
		return Rect2(x, r.position.y, minf(w, r.size.x), r.size.y)
	return r

func _panel_of(c: Control) -> Control:
	var p := c.get_parent()
	while p != null and p is Control:
		if p is PanelContainer or p is Panel:
			return p
		p = p.get_parent()
	return null

func _in_scroll(c: Node) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

func _faded(c: CanvasItem) -> bool:
	var n: Node = c
	while n != null and n is CanvasItem:
		if (n as CanvasItem).modulate.a < 0.1 or (n as CanvasItem).self_modulate.a < 0.1:
			return true
		n = n.get_parent()
	return false

func _key(c: Node) -> String:
	var p := str(game.get_path_to(c))
	var re := RegEx.create_from_string("[@0-9]+")
	return re.sub(p, "", true).replace("/", ".").right(60).validate_filename()

func _text(c: Control) -> String:
	var t: String = c.text if "text" in c else ""
	return t.replace("\n", " / ").left(50)

func _short(n: Node) -> String:
	return str(game.get_path_to(n)).right(70)

func _report_issue(key: String, what: String, where: String, rect := Rect2()) -> void:
	key = key.validate_filename().left(120)
	if seen_issues.has(key):
		return
	seen_issues[key] = true
	stats.issues += 1
	var d := "%s/issues/%s" % [dir, key]
	DirAccess.make_dir_recursive_absolute(d)
	var img := root.get_texture().get_image()
	if rect.size != Vector2.ZERO:
		var r := Rect2i(rect.grow(2))
		for x in range(maxi(r.position.x, 0), mini(r.end.x, img.get_width())):
			for y in [r.position.y, r.end.y - 1]:
				if y >= 0 and y < img.get_height():
					img.set_pixel(x, y, Color.RED)
		for y in range(maxi(r.position.y, 0), mini(r.end.y, img.get_height())):
			for x in [r.position.x, r.end.x - 1]:
				if x >= 0 and x < img.get_width():
					img.set_pixel(x, y, Color.RED)
	img.save_png(d + "/screen.png")
	var f := FileAccess.open(d + "/issue.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"where": where, "what": what, "rect": str(rect), "window": window, "run": run_count + 1, "seed": game.run.summary().seed if game.run else 0}, "  "))
	f.close()
	_log_line("ISSUE %s: %s" % [key, what])

# ---- bugs, shots, waiting ----------------------------------------------------------------------------

func _keep_bug(s: int, why: String) -> String:
	var f := FileAccess.open(cur + "/events.log", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	f = FileAccess.open(cur + "/repro.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"seed": s, "window": window, "run": run_count + 1, "why": why, "profile": dir + "/data/profile.json",
		"note": "the profile before this run is in profile_before.json; replay with the same seed and profile"}, "  "))
	f.close()
	var pb := FileAccess.open(cur + "/profile_before.json", FileAccess.WRITE)
	pb.store_string(JSON.stringify(_before, "  "))
	pb.close()
	var dest := "%s/bugs/run%d_seed%d" % [dir, run_count + 1, s]
	_clear(dest)
	DirAccess.rename_absolute(cur, dest)
	return why

func _note(line: String) -> void:
	log_lines.append(line)

func _log_line(line: String) -> void:
	print(line)
	var f := FileAccess.open(dir + "/stress.log", FileAccess.READ_WRITE if FileAccess.file_exists(dir + "/stress.log") else FileAccess.WRITE)
	f.seek_end()
	f.store_line("%s %s" % [Time.get_time_string_from_system(), line])
	f.close()

func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	shot_n += 1
	if DirAccess.dir_exists_absolute(cur):
		root.get_texture().get_image().save_png("%s/%04d_%s.png" % [cur, shot_n, tag])

func _screen_path() -> String:
	if game.current == null or not is_instance_valid(game.current) or game.current.get_script() == null:
		return ""
	return game.current.get_script().resource_path

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _until(cond: Callable, game_sec: float) -> bool:
	var t := 0.0
	while not cond.call():
		if t > game_sec:
			return false
		await process_frame
		t += root.get_process_delta_time()
	return true

func _gone(wr: WeakRef) -> bool:
	return wr.get_ref() == null or not is_instance_valid(wr.get_ref()) or wr.get_ref().is_queued_for_deletion()

func _press(b) -> void:
	if b != null and b is Button and not b.disabled:
		b.pressed.emit()

func _find_button(root_node: Node, prefix: String) -> Button:
	if root_node == null:
		return null
	for n in root_node.find_children("*", "Button", true, false):
		if not n.is_queued_for_deletion() and n.is_visible_in_tree() and (n as Button).text.begins_with(prefix):
			return n
	return null

func _find_named(root_node: Node, name: String) -> Button:
	for n in root_node.find_children(name, "Button", true, false):
		if not n.is_queued_for_deletion() and n.is_visible_in_tree():
			return n
	return null

func _card_views(root_node: Node) -> Array:
	return root_node.find_children("*", "CardView", true, false).filter(
		func(v): return not v.is_queued_for_deletion() and not v.get_parent().is_queued_for_deletion() and v.is_visible_in_tree())

func _clear(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d + "/" + f)
	for sub in DirAccess.get_directories_at(d):
		_clear(d + "/" + sub)
	DirAccess.remove_absolute(d)
