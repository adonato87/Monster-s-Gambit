## KAN-153: records trailer clips (docs/TRAILER.md) from seeded runs played through the real screens.
##
##   godot4 --resolution 1920x1080 --fixed-fps 60 --path . --script tools/trailer_capture.gd -- \
##       seed=7 [seeds=3] [challenge=0] [out=qa_out/trailer] [look=ember] [per_tag=3] [tags=a,b] \
##       [mode=both|scan|record] [keep_frames=1]
##
## Scan: plays each seed fast with a "director" (the strong bot's choices, sent through the screens'
## own handlers, paced so a viewer can follow) and logs every beat (a catch attempt, an end of turn, a
## map step, a shop buy, a rest, a reward) with its tags and a save from just before it, to beats.json.
## Record: reloads each wanted beat from its save (title → Continue), plays it again at normal speed and
## keeps its 1080p frames, encoded to the Steam trailer spec. Runs are deterministic, so a beat replays
## exactly; record the same beats again with another `look=` to get the same moment in another deck.
## Clips have no sound (frames are rendered at a fixed rate, faster or slower than real time); the edit
## lays the trailer music and the game's SFX (Assets/Audio/sfx) under them.
## The player's save, history, profile and settings are never touched (scratch files under out/data).
extends SceneTree

## Clip tags, rarest first: a clip is named after the first of its tags in this list.
const TAG_ORDER := [
	"boss_caught", "trophy_straight_flush", "trophy_three_of_a_kind", "rule_break", "seal", "curse",
	"boss_intro", "trophy_flush", "trophy_straight", "shift_catch", "coin", "relic", "companion",
	"regenerate", "armor_break", "critical", "trophy_pair", "fix_catch", "summary", "fight_won",
	"shop_buy", "rest_train", "reward", "suit_power", "enemy_hit", "map", "catch", "miss",
]
## Ordinary tags keep fewer clips (they are everywhere).
const CAPS := {"catch": 2, "miss": 2, "map": 2, "enemy_hit": 2, "suit_power": 3}
const SETTLE := 1.2      # seconds a reloaded screen settles before recording starts
const TAIL := 0.6        # seconds kept after a beat ends
const FPS := 60
const SIZE := Vector2i(1920, 1080)

var out := ""
var seed0 := 7
var seeds := 1
var challenge := 0
var look := ""
var per_tag := 3
var only_tags: Array = []
var mode := "both"
var keep_frames := false
var cfg: GameConfig
var game: Node
var bot := "strong"
var title_shot := false  # title=1: also record the title screen into a new run (trailer C)

# Recording
var rec_dir := ""   # keep_frames: PNGs go here
var rec_mp4 := ""   # otherwise frames stream straight into ffmpeg (no files: much faster)
## Frames stream into ffmpeg's stdin. Each clip waits for its ffmpeg to finish (checked in /proc:
## OS.is_process_running reports a piped process as gone too early, so encoders piled up).
var rec_pipe: Dictionary = {}
var rec_n := 0
var resized := 0  # frames the window had been shrunk for (scaled back up; should stay 0)

# Scan
var beats: Array = []
var cur_seed := 0

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"seed": seed0 = int(kv[1])
			"seeds": seeds = int(kv[1])
			"challenge": challenge = int(kv[1])
			"out": out = kv[1]
			"look": look = kv[1]
			"per_tag": per_tag = int(kv[1])
			"tags": only_tags = Array(kv[1].split(",", false))
			"mode": mode = kv[1]
			"keep_frames": keep_frames = kv[1] == "1"
			"title": title_shot = kv[1] == "1"
	if out == "":
		out = ProjectSettings.globalize_path("res://qa_out/trailer")
	process_frame.connect(_on_frame)
	# A titled 1920x1080 window doesn't fit a 1080p screen, so Windows shrinks it (to 1776x999): use a
	# borderless window at the corner of the screen, exactly the clip size.
	root.borderless = true
	root.position = Vector2i.ZERO
	root.size = SIZE
	_main.call_deferred()

func _main() -> void:
	for d in ["data", "clips", "tmp"]:
		DirAccess.make_dir_recursive_absolute(out + "/" + d)
	Profile.path = out + "/data/profile.json"
	RunHistory.path = out + "/data/history.json"
	SaveGame.path = out + "/data/save.json"
	Settings.path = out + "/data/settings.json"
	cfg = GameConfig.default_config()
	_setup_profile()
	# No first-run tips in trailer footage (a fresh scratch profile would show them).
	Settings.load_settings()
	Settings.set_value("hints", false)
	Settings.save_settings()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await _frames(5)
	if mode in ["both", "scan"]:
		Engine.time_scale = 8.0
		for i in seeds:
			cur_seed = seed0 + i
			var why: String = await _scan_run(cur_seed)
			print("TRAILER scan seed %d: %s, %d beats so far" % [cur_seed, "ok" if why == "" else why, beats.size()])
		_write_json(out + "/beats.json", beats)
	if mode in ["both", "record"]:
		Engine.time_scale = 1.0
		if beats.is_empty():
			beats = _read_json(out + "/beats.json")
		if title_shot:
			await _record_title()
		await _record_all()
	quit(0)

## The title screen with its Monster fan, then New Run, the setup panel and the first map.
func _record_title() -> void:
	SaveGame.clear()
	game.show_title()
	await _wait(SETTLE)
	var name := "000_title" + ("_" + look if look != "" else "")
	_rec_start(name)
	await _wait(3.0)
	_press(_find_button(game.current, "New Run"))
	await _wait(1.4)
	var start := _find_button(game, "Start run")
	if start:
		_press(start)
	await _until(func(): return _screen_path().ends_with("map_screen.gd"), 5.0)
	await _wait(2.0)
	var secs := _rec_stop(name)
	print("TRAILER clip %s (title) %.1fs" % [name, secs])
	SaveGame.clear()

## A scratch profile; with look=<deck>, every card and the card back wear that Vault deck.
func _setup_profile() -> void:
	Profile.reset()
	var p := Profile.load_profile()
	if look != "":
		var v := Vault.empty()
		for item in Vault.all_items():
			Vault.grant(cfg, v, look, item)
		Vault.equip_deck(v, look)
		Vault.set_back(v, look)
		p.vault = v
	Profile.save_profile(p)
	Art.use_vault(p.get("vault", {}))

# ---- scan ------------------------------------------------------------------------------------------

func _scan_run(s: int) -> String:
	SaveGame.clear()
	game.show_title()
	await _frames(3)
	game.current.seed_edit.text = str(s)
	_press(_find_button(game.current, "Seeded Run"))
	await _frames(3)
	var level := _find_button(game, str(challenge)) if challenge > 0 else _find_button(game, "Normal")
	if level:
		_press(level)
		await _frames(2)
	var start := _find_button(game, "Start run")
	if start:
		_press(start)
		await _frames(3)
	var yes := _find_named(game, "Yes")
	if yes:
		_press(yes)
		await _frames(3)
	if game.run == null:
		return "the run did not start"
	for guard in 5000:
		var r: Run = game.run
		if r == null:
			return "no run"
		if r.is_over():
			await _wait(1.0)
			return ""
		var kind := _beat_kind(r)
		if kind == "":
			await _frames(1)
			continue
		var save := r.to_save().duplicate(true)
		var info := {"seed": s, "act": r.act_index + 1, "node": r.current_node, "screen": r.screen,
			"turn": r.combat.turn if r.combat else 0}
		var ev: Array = await _play_beat(kind)
		await _close_popups()
		var tags := _tags(kind, ev)
		if not tags.is_empty():
			beats.append({"id": beats.size(), "kind": kind, "tags": tags, "save": save, "info": info})
	var gr: Run = game.run
	return "the run did not end (screen %s, run screen %s, modal %s, combat over %s)" % [_screen_path().get_file(),
		gr.screen if gr else "-", Modal.any_open(self), gr.combat.is_over() if gr and gr.combat else "-"]

## What kind of beat the current screen is ready for ("" = wait a frame).
func _beat_kind(r: Run) -> String:
	var path := _screen_path()
	match r.screen:
		"combat":
			if not path.ends_with("combat_screen.gd") or game.current.combat != r.combat or r.combat.is_over():
				return ""
			var s = game.current
			if s.rolling or s.end_turn_locked or s.trophy_view.holding():
				return ""
			var c: Combat = r.combat
			return "attempt" if c.attempts_left > 0 and not c.lineup.is_empty() else "turn_end"
		"map":
			return "map" if path.ends_with("map_screen.gd") and not r.available_nodes().is_empty() else ""
		"reward", "shop", "rest", "treasure":
			return r.screen if path.ends_with("node_screen.gd") and not Modal.any_open(self) else ""
	return ""

# ---- the director: one beat each, the same in scan and record -----------------------------------

func _play_beat(kind: String) -> Array:
	var ev: Array = await _beat(kind)
	if game.run and game.run.is_over():  # the last beat runs on into the summary
		await _wait(3.5)
		ev.append({"type": "_over"})
	return ev

func _beat(kind: String) -> Array:
	match kind:
		"attempt": return await _attempt()
		"turn_end": return await _turn_end()
		"map": return await _map_step()
		"reward": return await _reward()
		"shop": return await _shop()
		"rest": return await _rest()
		"treasure":
			await _wait(0.6)
			_press(_find_button(game.current, "Continue"))
			await _wait(0.4)
			return [{"type": "treasure"}]
	return []

func _attempt() -> Array:
	var screen = game.current
	var r: Run = game.run
	var c: Combat = r.combat
	var wr: WeakRef = weakref(screen)
	var ev: Array = []
	var t := Bots._choose_target(c, r.cfg, bot)
	if t.is_boss:
		ev.append({"type": "_boss"})
	await _wait(0.35)
	ev += _send(screen, c.select_target(t.id))
	await _wait(0.45)
	var n := 1 if c.odds(t.id, 1) >= c.odds(t.id, 2) else 2
	screen._clear_card_selection()
	ev += _send(screen, c.roll(n))
	await _until(func(): return _gone(wr) or not wr.get_ref().rolling, 10.0)
	await _wait(0.4)
	for p in _plan(c, r.cfg, t):
		if _gone(wr):
			return ev
		match str(p.kind):
			"card":
				screen.selected_card_uid = int(p.uid)
				screen.pending_play = {}
				screen._refresh()
				await _wait(0.55)
				screen.selected_card_uid = -1
				screen.pending_play = {}
				ev += _send(screen, c.play_card(int(p.uid), p.play))
				ev.append({"type": "_play", "play": str(p.play.type)})
			"companion":
				ev += _send(screen, c.use_companion(int(p.slot), int(p.die), int(p.delta)))
			"relic":
				ev += _send(screen, c.use_relic(str(p.id), int(p.die)))
		await _until(func(): return _gone(wr) or not wr.get_ref().rolling, 10.0)
		await _wait(0.5)
	if _gone(wr):
		return ev
	screen._clear_card_selection()
	await _wait(0.25)
	ev += _send(screen, c.confirm())
	await _until(func(): return _gone(wr) or not wr.get_ref().rolling, 10.0)
	await _wait(0.3)
	await _until(func(): return _gone(wr) or not wr.get_ref().trophy_view.holding(), 6.0)
	if c.is_over():  # the last catch: the fight-won flourish, then the next screen
		await _wait(1.8)
	else:
		await _wait(0.3)
	return ev

## The strong bot's roll improvement (Bots._improve_roll), as steps to send through the screen.
func _plan(c: Combat, cfg_r: GameConfig, t: Monster) -> Array:
	if c.preview().get("success", false):
		return []
	var nudge := Companions.catching_nudge(c, t)
	if not nudge.is_empty():
		return [{"kind": "companion", "slot": nudge.slot, "die": nudge.die, "delta": nudge.delta}]
	var amount := int(c.mods.nudge_amount)
	var ctx := c.catch_context(t)
	var hand := Bots._usable_hand(c)
	for card in hand:
		for play in CardPlay.legal_plays(card, c.dice, cfg_r, amount):
			if play.type == "reroll" or not CardPlay.needs_dice(play):
				continue
			if CatchRules.evaluate(CardPlay.apply_dice(card, play, c.dice, Rng.new(0)), ctx).success:
				return [{"kind": "card", "uid": card.uid, "play": play}]
	for a in hand:
		for pa in CardPlay.legal_plays(a, c.dice, cfg_r, amount):
			if pa.type == "reroll" or not CardPlay.needs_dice(pa):
				continue
			var d1 := CardPlay.apply_dice(a, pa, c.dice, Rng.new(0))
			for b in hand:
				if b == a:
					continue
				for pb in CardPlay.legal_plays(b, d1, cfg_r, amount):
					if pb.type == "reroll" or not CardPlay.needs_dice(pb):
						continue
					if CatchRules.evaluate(CardPlay.apply_dice(b, pb, d1, Rng.new(0)), ctx).success:
						return [{"kind": "card", "uid": a.uid, "play": pa}, {"kind": "card", "uid": b.uid, "play": pb}]
	var slot := Companions.ready_nudge_slot(c)
	if slot >= 0:
		for a in hand:
			for pa in CardPlay.legal_plays(a, c.dice, cfg_r, amount):
				if pa.type == "reroll" or not CardPlay.needs_dice(pa):
					continue
				var d1 := CardPlay.apply_dice(a, pa, c.dice, Rng.new(0))
				for i in d1.size():
					for delta in [-1, 1]:
						var nd: Array = d1.duplicate()
						nd[i] = clampi(nd[i] + delta, 1, 6)
						if nd[i] != d1[i] and CatchRules.evaluate(nd, ctx).success:
							return [{"kind": "card", "uid": a.uid, "play": pa}, {"kind": "companion", "slot": slot, "die": i, "delta": delta}]
	var loaded := c.catching_relic_die("loaded_die")
	if loaded >= 0:
		return [{"kind": "relic", "id": "loaded_die", "die": loaded}]
	for card in hand:
		if card.suit == Card.Suit.SPADES and not card.cursed:
			return [{"kind": "card", "uid": card.uid, "play": {"type": "reroll", "die": c.best_reroll_die()}}]
	return []

func _turn_end() -> Array:
	var screen = game.current
	var r: Run = game.run
	var c: Combat = r.combat
	var wr: WeakRef = weakref(screen)
	var ev: Array = []
	await _wait(0.3)
	# Cards left in hand would be discarded: spend them on their suit powers.
	for card in Bots._usable_hand(c):
		var p := CardPlay.power_name(card)
		if p == "sharpen" or card.cursed or CardPlay.validate(card, {"type": p}, [], r.cfg) != "":
			continue
		if p == "mend" and r.player.health >= r.player.max_health:
			continue
		screen.selected_card_uid = card.uid
		screen._refresh()
		await _wait(0.4)
		screen.selected_card_uid = -1
		ev += _send(screen, c.play_card(card.uid, {"type": p}))
		await _wait(0.5)
	if _gone(wr) or c.is_over():
		return ev
	screen._clear_card_selection()
	screen.end_turn_locked = true
	screen.get_tree().create_timer(screen.END_TURN_LOCK).timeout.connect(screen._unlock_end_turn)
	ev += _send(screen, c.end_turn())
	await _wait(2.2)  # Monsters strike, the turn starts, the hand is dealt
	await _until(func(): return _gone(wr) or not wr.get_ref().rolling, 6.0)
	return ev

func _map_step() -> Array:
	var r: Run = game.run
	await _wait(0.6)
	var id := Bots._choose_node(r, bot)
	_press(game.current.buttons[id])
	await _wait(0.4)
	# Into a fight: keep the fight's opening (deal-in, a boss's seal and its banner).
	await _until(func(): return _screen_path().ends_with("combat_screen.gd") or r.screen != "combat", 3.0)
	var ev: Array = [{"type": "map", "node": id}]
	if r.screen == "combat" and r.combat:
		await _wait(2.6)
		ev.append({"type": "fight_start", "boss": r.combat.lineup.any(func(m): return m.is_boss),
			"seal": not r.combat.seal.is_empty() or not r.combat.seals.is_empty(),
			"rule": not r.combat.active_rule.is_empty()})
	return ev

func _reward() -> Array:
	var r: Run = game.run
	var s = game.current
	await _wait(0.6)
	if r.relic_pick_pending():
		_press(_find_button(s, "Take"))
		await _wait(0.6)
		return [{"type": "reward", "relic": true}]
	var ev: Array = [{"type": "reward"}]
	var want := Bots._choose_card(r, bot)
	for v in _card_views(s):
		if want != "" and v.payload is Card and (v.payload as Card).code() == want:
			v.clicked.emit(v)
			ev.append({"type": "reward_card"})
			await _wait(0.6)
			break
	s = game.current
	var keep := _find_button(s, "Keep")
	if keep and not keep.disabled and r.player.companions.size() < 2:
		_press(keep)
		await _wait(0.6)
		s = game.current
	_press(_find_button(s, "Continue"))
	await _wait(0.4)
	return ev

func _shop() -> Array:
	var r: Run = game.run
	await _wait(0.7)
	var ev: Array = []
	for b in game.current.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.text == "Buy" and r.player.gold >= 0:
			_press(b)
			ev.append({"type": "shop_buy"})
			await _wait(1.0)
			break
	_press(_find_button(game.current, "Leave shop"))
	await _wait(0.4)
	return ev

func _rest() -> Array:
	var r: Run = game.run
	await _wait(0.7)
	var train := _find_button(game.current, "TRAIN")
	if train and not train.disabled:
		_press(train)
		await _wait(0.8)
		# Only the "Train which companion?" popup (the screen's last child), never the screen behind it.
		var s = game.current
		var popup: Node = s.get_child(s.get_child_count() - 1)
		for b in popup.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not b.disabled and not (b.text in ["Cancel", "Close", "Back"]):
				_press(b)
				await _wait(1.0)
				return [{"type": "rest_train"}]
		await _close_popups()
		await _wait(0.3)
	var heal := _find_button(game.current, "HEAL")
	if heal == null or heal.disabled:
		heal = _find_button(game.current, "Leave")
	_press(heal)
	await _wait(0.6)
	return [{"type": "rest_heal"}] if r.player.health > 0 else []

# ---- tags ------------------------------------------------------------------------------------------

func _tags(kind: String, ev: Array) -> Array:
	var t := {}
	var plays := ev.filter(func(e): return e.type == "_play").map(func(e): return e.play)
	for e in ev:
		match str(e.type):
			"catch_attempt":
				if e.success:
					t["catch"] = true
					if e.critical:
						t["critical"] = true
					if "fix" in plays:
						t["fix_catch"] = true
					if "shift" in plays:
						t["shift_catch"] = true
				else:
					t["miss"] = true
			"trophy_hand":
				if str(e.hand) != "":
					t["trophy_" + str(e.hand)] = true
			"armor_broken": t["armor_break"] = true
			"regenerate": t["regenerate"] = true
			"companion_used": t["companion"] = true
			"relic_used": t["relic"] = true
			"coin_flip": t["coin"] = true
			"cursed": t["curse"] = true
			"rule_break": t["rule_break"] = true
			"victory":
				t["fight_won"] = true
				if ev.any(func(x): return x.type == "_boss"):
					t["boss_caught"] = true
			"heal": t["suit_power"] = true
			"block":
				if str(e.get("source", "")) == "card":
					t["suit_power"] = true
			"gold":
				if str(e.get("source", "")) == "loot":
					t["suit_power"] = true
			"_over": t["summary"] = true
			"damage", "monster_hit": t["enemy_hit"] = true
			"map": t["map"] = true
			"fight_start":
				if e.boss:
					t["boss_intro"] = true
				if e.seal:
					t["seal"] = true
				if e.get("rule", false):
					t["rule_break"] = true
			"shop_buy": t["shop_buy"] = true
			"rest_train": t["rest_train"] = true
			"reward_card": t["reward"] = true
	var out_tags: Array = []
	for name in TAG_ORDER:
		if t.has(name):
			out_tags.append(name)
	return out_tags

# ---- record ----------------------------------------------------------------------------------------

func _record_all() -> void:
	var kept := {}
	var csv := ["n,file,tags,seconds,seed,act,node,screen,turn,look"]
	var n := 0
	for b in beats:
		var tags: Array = b.tags
		var lead := ""
		for tag in tags:
			if not only_tags.is_empty() and not (tag in only_tags):
				continue
			if int(kept.get(tag, 0)) < int(CAPS.get(tag, per_tag)):
				lead = tag
				break
		if lead == "":
			continue
		for tag in tags:
			kept[tag] = int(kept.get(tag, 0)) + 1
		n += 1
		var name := "%03d_%s" % [n, lead]
		var secs: float = await _record_beat(b, name)
		if secs <= 0.0:
			print("TRAILER record %s: could not reload" % name)
			continue
		var i: Dictionary = b.info
		csv.append("%d,%s.mp4,%s,%.2f,%d,%d,%d,%s,%d,%s" % [n, name, " ".join(PackedStringArray(tags)), secs,
			int(i.seed), int(i.act), int(i.node), i.screen, int(i.turn), look if look != "" else "base"])
		print("TRAILER clip %s (%s) %.1fs" % [name, " ".join(PackedStringArray(tags)), secs])
	if n == 0:  # e.g. only the title shot: keep the existing clip list
		return
	var f := FileAccess.open(out + "/clips.csv", FileAccess.WRITE)
	f.store_string("\n".join(csv) + "\n")
	print("TRAILER done: %d clips in %s/clips" % [n, out])
	if resized > 0:
		print("TRAILER warning: the window was not %dx%d for %d frames; they were scaled up (less sharp)" % [SIZE.x, SIZE.y, resized])

func _record_beat(b: Dictionary, name: String) -> float:
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(b.save))
	f = null
	game.show_title()
	await _frames(3)
	if not game.continue_run():
		return 0.0
	await _frames(3)
	var kind: String = b.kind
	# Wait for the screen this beat starts on, then let it settle.
	for i in 600:
		if _beat_kind(game.run) == kind:
			break
		await _frames(1)
	if _beat_kind(game.run) != kind:
		return 0.0
	await _wait(SETTLE)
	_rec_start(name)
	await _play_beat(kind)
	await _wait(TAIL)
	return _rec_stop(name)

func _rec_start(name: String) -> void:
	rec_n = 0
	if keep_frames:
		var d := out + "/clips/" + name + "_frames"
		_clear(d)
		DirAccess.make_dir_recursive_absolute(d)
		rec_dir = d
	else:
		rec_mp4 = out + "/clips/" + name + ".mp4"

func _rec_stop(name: String) -> float:
	var mp4 := out + "/clips/" + name + ".mp4"
	var d := out + "/clips/" + name + "_frames"
	rec_dir = ""
	rec_mp4 = ""
	var frames := rec_n
	if keep_frames:
		var o: Array = []
		OS.execute("ffmpeg", ["-y", "-loglevel", "error", "-framerate", str(FPS), "-i", d + "/f_%06d.png"] + ENCODE + [mp4], o, true)
	elif not rec_pipe.is_empty():
		var pid := int(rec_pipe.pid)
		(rec_pipe.stdio as FileAccess).close()  # the end of ffmpeg's input
		(rec_pipe.stderr as FileAccess).close()
		rec_pipe = {}
		var t0 := Time.get_ticks_msec()
		while _alive(pid) and Time.get_ticks_msec() - t0 < 300000:
			OS.delay_msec(50)
	return frames / float(FPS)

const ENCODE := ["-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-b:v", "20M", "-maxrate", "24M",
	"-bufsize", "40M", "-movflags", "+faststart", "-an"]

func _on_frame() -> void:
	if rec_dir == "" and rec_mp4 == "":
		return
	var img := root.get_texture().get_image()
	if img.get_size() != SIZE:
		resized += 1
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	if rec_dir != "":
		img.save_png("%s/f_%06d.png" % [rec_dir, rec_n])
	else:
		if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
			img.convert(Image.FORMAT_RGB8)
		if rec_pipe.is_empty():  # start ffmpeg on the first frame, now the frame format is known
			var fmt := "rgba" if img.get_format() == Image.FORMAT_RGBA8 else "rgb24"
			rec_pipe = OS.execute_with_pipe("ffmpeg", ["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", fmt,
				"-s", "%dx%d" % [SIZE.x, SIZE.y], "-framerate", str(FPS), "-i", "-"] + ENCODE + [rec_mp4], true)
		(rec_pipe.stdio as FileAccess).store_buffer(img.get_data())
	rec_n += 1

## True while the process exists and isn't a zombie (Linux /proc).
func _alive(pid: int) -> bool:
	var f := FileAccess.open("/proc/%d/stat" % pid, FileAccess.READ)
	if f == null:
		return false
	var parts := f.get_as_text().split(") ")
	return parts.size() > 1 and not parts[1].begins_with("Z")

## Closes any popup left open (a safety net: a beat must end on a screen the next beat can use).
func _close_popups() -> void:
	for i in 4:
		if not Modal.any_open(self):
			return
		var b := _find_button(game, "Close")
		if b == null:
			b = _find_button(game, "Cancel")
		if b == null:
			b = _find_button(game, "Back")
		if b == null:
			return
		_press(b)
		await _frames(2)

# ---- helpers ---------------------------------------------------------------------------------------

func _send(screen, ev: Array) -> Array:
	screen._handle(ev)
	return ev

func _screen_path() -> String:
	var s = game.current if game else null
	return s.get_script().resource_path if s and s.get_script() else ""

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

func _find_named(root_node: Node, node_name: String) -> Button:
	for n in root_node.find_children(node_name, "Button", true, false):
		if not n.is_queued_for_deletion() and n.is_visible_in_tree():
			return n
	return null

func _card_views(root_node: Node) -> Array:
	return root_node.find_children("*", "CardView", true, false).filter(
		func(v): return not v.is_queued_for_deletion() and v.is_visible_in_tree())

func _write_json(path: String, data) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))

func _read_json(path: String) -> Array:
	var j = JSON.parse_string(FileAccess.get_file_as_string(path))
	return j if j is Array else []

func _clear(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d + "/" + f)
	for sub in DirAccess.get_directories_at(d):
		_clear(d + "/" + sub)
	DirAccess.remove_absolute(d)
