## Trophy row playtest (KAN-171): plays full runs through the real combat screen with the bot's
## choices and checks the Trophy row after every action.
##
##   godot4 --resolution 1280x720 --path . --script tools/trophy_playtest.gd -- \
##       runs=1000 seed=1 speed=6 out=/abs/qa_out/trophy_playtest [shots=1] [bot=strong]
##
## Every catch is screenshotted into <out>/current/ (emptied at the start of each run). When a check
## fails, that folder (shots, events.log, repro.json with seed/bot/speed/step) moves to <out>/bugs/.
## Checks, every step:
##  - core: the row matches a model built from the events (catches join, Regenerate removes); every
##    scored hand is exactly the 3 cards caught since the row last emptied, and pays its best hand.
##  - screen: once the scored-hand celebration is over, the row's slots show exactly the core row; the
##    celebration ends within its time (a stuck row is a bug); a row never shows more than 3 cards.
## Players differ in pace, so each step either waits for the screen to settle or acts at once (seeded).
## speed > 1 runs the game clock faster (Engine.time_scale) so 1000 runs fit in hours.
## Profile, history, save and settings go to <out>/data: the player's files are never touched.
extends SceneTree

var out := ""
var runs := 1000
var first_seed := 1
var speed := 6.0
var bot := "strong"
var shots := true
var game: Node
var cur := ""        # <out>/current
var log_lines: Array = []
var step := 0
var shot_n := 0
var model: Array = []  # expected Trophy row: card codes in catch order
var failures := 0
var pace: RandomNumberGenerator

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"runs": runs = int(kv[1])
			"seed": first_seed = int(kv[1])
			"speed": speed = float(kv[1])
			"out": out = kv[1]
			"bot": bot = kv[1]
			"shots": shots = kv[1] != "0"
	if out == "":
		out = ProjectSettings.globalize_path("res://qa_out/trophy_playtest")
	cur = out + "/current"
	_main.call_deferred()

func _main() -> void:
	DirAccess.make_dir_recursive_absolute(out + "/bugs")
	DirAccess.make_dir_recursive_absolute(out + "/data")
	Profile.path = out + "/data/profile.json"
	RunHistory.path = out + "/data/history.json"
	SaveGame.path = out + "/data/save.json"
	Settings.path = out + "/data/settings.json"
	Engine.time_scale = speed
	var t0 := Time.get_ticks_msec()
	var hands := 0
	for i in runs:
		var s := first_seed + i
		var r: Dictionary = await _play(s)
		hands += int(r.hands)
		if not r.ok:
			failures += 1
		print("run %d seed %d: %s  steps %d  catches %d  hands %d  %s" % [i + 1, s, "OK " if r.ok else "BUG", r.steps, r.catches, r.hands, r.get("why", "")])
	print("DONE runs %d  failures %d  hands scored %d  %.0fs" % [runs, failures, hands, (Time.get_ticks_msec() - t0) / 1000.0])
	_clear(cur)
	quit(1 if failures > 0 else 0)

# ---- one run --------------------------------------------------------------------------------------

func _play(s: int) -> Dictionary:
	_clear(cur)
	DirAccess.make_dir_recursive_absolute(cur)
	log_lines = []
	step = 0
	shot_n = 0
	pace = RandomNumberGenerator.new()
	pace.seed = s * 7919
	var res := {"ok": true, "steps": 0, "catches": 0, "hands": 0}
	game = load("res://scenes/main.tscn").instantiate()
	game.skip_title = true
	game.autosave = false
	root.add_child(game)
	await process_frame
	game.new_run(s)
	await process_frame
	var run: Run = game.run
	var why := ""
	for guard in 4000:
		if run.is_over() or why != "":
			break
		if run.screen == "combat":
			why = await _fight(run, res)
		else:
			_off_combat(run)
			game.show_current()
			await process_frame
	if why == "" and not run.is_over():
		why = "run did not finish (harness guard)"
	res.steps = step
	if why != "":
		res.ok = false
		res.why = why
		_keep_bug(s, why)
	game.queue_free()
	await process_frame
	return res

func _fight(run: Run, res: Dictionary) -> String:
	await process_frame
	var screen = game.current
	if not screen is Control or not screen.has_method("_confirm"):
		return "combat screen missing"
	var c: Combat = run.combat
	var wr: WeakRef = weakref(screen)
	model = []
	_note("== fight: act %d floor %d, row %s" % [run.act_index + 1, run.current_node, "on" if c.trophy_enabled else "off"])
	var why := _check_core(c)
	while why == "" and not c.is_over() and c.turn < 100:
		while why == "" and c.attempts_left > 0 and not c.is_over() and not c.lineup.is_empty():
			await _settle(screen, pace.randf() < 0.5)
			var t := Bots._choose_target(c, run.cfg, bot)
			_send(screen, c.select_target(t.id), "target %s" % t.card.label() if t.card else "target boss")
			var n := 2
			if bot == "strong":
				n = 1 if c.odds(t.id, 1) >= c.odds(t.id, 2) else 2
			screen._clear_card_selection()
			_send(screen, c.roll(n), "roll %d" % n)
			await _until(func(): return _gone(wr) or not wr.get_ref().rolling, 20.0)
			Bots._improve_roll(c, run.cfg, t, bot)
			screen._refresh()
			var before := c.caught.size()
			screen._clear_card_selection()
			var ev := c.confirm()
			why = _apply_model(c, ev)
			_send(screen, ev, "catch!")
			if why == "":
				why = _check_core(c)
			if c.caught.size() > before:
				res.catches += 1
				res.hands += ev.filter(func(e): return e.type == "trophy_hand" and str(e.hand) != "").size()
				why = await _check_screen(screen, c, ev, why)
		if why == "" and not c.is_over():
			await _settle(screen, pace.randf() < 0.5)
			await _until(func(): return _gone(wr) or not wr.get_ref().end_turn_locked, 20.0)
			screen._clear_card_selection()
			screen.end_turn_locked = true
			get_root_timer(screen)
			var ev := c.end_turn()
			why = _apply_model(c, ev)
			_send(screen, ev, "end turn")
			if why == "":
				why = _check_core(c)
	if why != "":
		return why
	# The fight is over: the screen hands over after its VICTORY / DEFEATED moment.
	var ok: bool = await _until(func(): return _gone(wr) or game.current != wr.get_ref(), 30.0)
	if not ok:
		return "combat screen never handed over after the fight"
	return ""

func get_root_timer(screen: Node) -> void:
	screen.get_tree().create_timer(screen.END_TURN_LOCK).timeout.connect(screen._unlock_end_turn)

func _send(screen, ev: Array, what: String) -> void:
	step += 1
	var kinds := ev.map(func(e): return str(e.type))
	_note("%d %s → %s | row %s" % [step, what, ",".join(kinds), str(model)])
	screen._handle(ev)

## Off the combat screen: the bot's choices (as Bots.play_run), straight on the run.
func _off_combat(r: Run) -> void:
	step += 1
	_note("%d %s" % [step, r.screen])
	match r.screen:
		"map":
			r.enter_node(Bots._choose_node(r, bot))
		"reward":
			if r.relic_pick_pending():
				r.pick_relic(Bots.best_relic(r.cfg, r.reward.relic_choices))
			Bots._keep_companion(r, bot)
			r.take_reward(Bots._choose_card(r, bot))
		"shop":
			if bot == "strong":
				Bots._shop(r)
			r.leave_node()
		"treasure":
			r.leave_node()
		"rest":
			r.rest("heal")
		_:
			r.leave_node()

# ---- checks ---------------------------------------------------------------------------------------

## Updates the model from a batch of events; checks each scored hand against it.
func _apply_model(c: Combat, ev: Array) -> String:
	for e in ev:
		match str(e.type):
			"trophy_row":
				if e.get("removed", false):
					# Regenerate: the Monster went back to the deck; find its code from the deck.
					var code := _code_of(c, int(e.monster))
					if not model.has(code):
						return "Regenerate removed %s, which the row model doesn't hold (%s)" % [code, str(model)]
					model.erase(code)
				else:
					model.append(str(e.code))
					if (e.row as Array).map(func(x): return str(x)) != model:
						return "row event %s doesn't match the catches since the row emptied %s" % [str(e.row), str(model)]
					if model.size() > Trophies.row_size(c.cfg):
						return "row holds %d cards" % model.size()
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
	if row.size() >= Trophies.row_size(c.cfg):
		return "core row full and not scored: %s" % str(row)
	return ""

## After a catch: screenshot once the card has landed, then (sometimes at once, sometimes after the
## celebration) check what the row shows.
func _check_screen(screen, c: Combat, ev: Array, why: String) -> String:
	var tv: TrophyRowView = screen.trophy_view
	var tvr: WeakRef = weakref(tv)
	var sr: WeakRef = weakref(screen)
	var scored := ev.filter(func(e): return e.type == "trophy_hand")
	await _wait(0.6)
	# A Lucky Coin flip plays first; the catch reaches the row when the coin lands.
	await _until(func(): return _gone(sr) or not sr.get_ref().rolling, 20.0)
	await _wait(0.6)
	await _shot("catch")
	if why != "":
		return why
	if not c.trophy_enabled:
		return ""
	if not is_instance_valid(screen) or game.current != screen:
		return ""
	if not scored.is_empty():
		# The celebration shows the scored cards, then the row must empty by itself.
		var hold := (TrophyCombo.duration(str(scored[-1].hand)) if str(scored[-1].hand) != "" else 1.0) + 0.55
		var ok: bool = await _until(func(): return _gone(tvr) or not tvr.get_ref().holding(), hold + 1.5)
		if not ok:
			await _shot("stuck")
			return "row still shows the scored hand %s %.1fs after it paid (core row %s)" % [str(tv._held), hold + 1.5, str(model)]
	if not _gone(tvr) and not tv.holding():
		await process_frame
		if _gone(tvr):
			return ""
		var shown := tv.slots.map(func(s): return str(s.get_meta("code", "")))
		var want := []
		for i in tv.slots.size():
			want.append(model[i] if i < model.size() else "")
		if shown != want:
			await _shot("mismatch")
			return "screen row %s, core row %s" % [str(shown), str(model)]
		var filled := tv.slots.filter(func(s): return s.get_child_count() > 0 and str(s.get_meta("code", "")) != "").size()
		if filled != model.size():
			return "screen row has %d cards drawn, core row %d" % [filled, model.size()]
	return ""

func _gone(wr: WeakRef) -> bool:
	return wr.get_ref() == null or not is_instance_valid(wr.get_ref()) or wr.get_ref().is_queued_for_deletion()

# ---- waiting, shots, bug folders --------------------------------------------------------------------

## Waits for animations to finish (patient) or just a frame (a quick player).
func _settle(screen, patient: bool) -> void:
	var wr: WeakRef = weakref(screen)
	await process_frame
	await _until(func(): return _gone(wr) or not wr.get_ref().rolling, 20.0)
	if patient and is_instance_valid(screen) and screen.trophy_view:
		await _until(func(): return _gone(wr) or not wr.get_ref().trophy_view.holding(), 10.0)

## Game-clock seconds (scaled with speed).
func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _until(cond: Callable, game_sec: float) -> bool:
	var t := 0.0
	while not cond.call():
		if t > game_sec:
			return false
		await process_frame
		t += get_process_time_delta()
	return true

## Game-clock seconds since the last frame (Godot already scales the frame time by Engine.time_scale).
func get_process_time_delta() -> float:
	return root.get_process_delta_time()

func _shot(tag: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	shot_n += 1
	root.get_texture().get_image().save_png("%s/%04d_step%d_%s.png" % [cur, shot_n, step, tag])

func _note(line: String) -> void:
	log_lines.append(line)

func _keep_bug(s: int, why: String) -> void:
	var f := FileAccess.open(cur + "/events.log", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	var repro := {"seed": s, "bot": bot, "speed": speed, "step": step, "why": why,
		"rerun": "godot4 --resolution 1280x720 --path . --script tools/trophy_playtest.gd -- runs=1 seed=%d speed=%s bot=%s" % [s, str(speed), bot]}
	f = FileAccess.open(cur + "/repro.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(repro, "  "))
	f.close()
	var dest := "%s/bugs/seed%d" % [out, s]
	_clear(dest)
	DirAccess.rename_absolute(cur, dest)
	print("  → %s: %s" % [dest, why])

func _clear(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_clear(dir + "/" + d)
	DirAccess.remove_absolute(dir)
