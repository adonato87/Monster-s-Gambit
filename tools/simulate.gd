## Headless simulator (§12.4): plays N seeded runs with a bot and reports balance stats.
## Usage: godot4 --headless --path . --script res://tools/simulate.gd -- [runs=200] [bot=simple|strong] [seed=1]
##        [balance.player.catch_attempts=2 ...]   (any config path = JSON value, for tuning sweeps)
extends SceneTree

func _initialize() -> void:
	var args := {"runs": "200", "bot": "simple", "seed": "1"}
	var cfg := GameConfig.default_config().duplicate_config()
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() != 2:
			continue
		if kv[0].contains("."):
			var v = JSON.parse_string(kv[1])
			cfg.set_value(kv[0], v if v != null else kv[1])
			print("override %s = %s" % [kv[0], kv[1]])
		else:
			args[kv[0]] = kv[1]
	var n := int(args.runs)
	var wins := 0
	var acts := [0, 0, 0, 0]
	var fights := 0
	var dmg := 0
	var turns := 0
	var act1_normal := {"fights": 0, "dmg": 0, "turns": 0}
	var act1_boss := {"fights": 0, "dmg": 0}
	var kept := {}  # §13: companion name → runs that ended with one
	var ranks_gained := 0  # §13.5 Bonds: ranks gained by companions still on the team at the end
	var evolved := 0
	for i in n:
		var r := Run.start(cfg, int(args.seed) * 100000 + i)
		_play_tracked(r, String(args.bot), act1_normal, act1_boss)
		if r.screen == "victory":
			wins += 1
			acts[3] += 1
		else:
			acts[int(r.stats.highest_act) - 1] += 1
		fights += int(r.stats.encounters_completed) + (0 if r.screen == "victory" else 1)
		dmg += int(r.stats.damage_taken)
		turns += int(r.stats.turns)
		for code in r.player.companions:
			var nm: String = Companions.get_def(cfg, code).family
			kept[nm] = int(kept.get(nm, 0)) + 1
		for j in mini(r.player.companions.size(), r.player.companion_origin.size()):
			var now := Card.from_code(r.player.companions[j]).rank
			var was := Card.from_code(r.player.companion_origin[j]).rank
			ranks_gained += now - was
			if Companions.band(cfg, now) != Companions.band(cfg, was):
				evolved += 1
	print("bot=%s runs=%d" % [args.bot, n])
	print("win rate: %.1f%%" % (100.0 * wins / n))
	print("runs ending in act 1/2/3: %d / %d / %d   victories: %d" % [acts[0], acts[1], acts[2], acts[3]])
	print("avg damage per fight: %.2f" % (float(dmg) / maxi(fights, 1)))
	print("avg turns per fight: %.2f" % (float(turns) / maxi(fights, 1)))
	print("act 1 normal fights: avg damage %.2f, avg turns %.2f (target ~5-8 dmg, 4-5 turns)" % [
		float(act1_normal.dmg) / maxi(act1_normal.fights, 1), float(act1_normal.turns) / maxi(act1_normal.fights, 1)])
	print("act 1 boss: avg damage %.2f over %d fights (target ~10-15)" % [float(act1_boss.dmg) / maxi(act1_boss.fights, 1), act1_boss.fights])
	print("companions at run end: %s" % (str(kept) if not kept.is_empty() else "none"))
	print("bonds: %.2f ranks gained per run, %d companions evolved" % [float(ranks_gained) / n, evolved])
	quit()

## Same as Bots.play_run, but records per-fight numbers for Act 1.
func _play_tracked(r: Run, kind: String, a1n: Dictionary, a1b: Dictionary) -> void:
	for step in 600:
		if r.is_over():
			return
		if r.screen == "combat":
			r.start_combat()
			Bots.play_combat(r.combat, r.cfg, kind)
			if r.act_index == 0:
				var t: String = r.encounter_def.get("type", "normal")
				if t == "normal":
					a1n.fights += 1
					a1n.dmg += r.combat.damage_taken
					a1n.turns += r.combat.turn
				elif t == "boss":
					a1b.fights += 1
					a1b.dmg += r.combat.damage_taken
			r.finish_combat()
		else:
			_step_non_combat(r, kind)

func _step_non_combat(r: Run, kind: String) -> void:
	Bots.play_run(r, kind, 1)  # one non-combat step
