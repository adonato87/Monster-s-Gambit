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
	Bots.hand_aware = str(args.get("hands", "1")) != "0"  # KAN-130: hands=0 ignores the Trophy row
	var wins := 0
	var acts := [0, 0, 0, 0]
	var fights := 0
	var dmg := 0
	var turns := 0
	var act1_normal := {"fights": 0, "dmg": 0, "turns": 0}
	var act1_boss := {"fights": 0, "dmg": 0}
	var by_row := {}  # KAN-082: "act:row" → {fights, dmg, turns, sevens} for every fight (rows 1-based, boss = B)
	var kept := {}  # §13: companion name → runs that ended with one
	var ranks_gained := 0  # §13.5 Bonds: ranks gained by companions still on the team at the end
	var evolved := 0
	var hands := {}  # §15: hand id → times scored; runs with at least one
	var hand_runs := {}
	var rows_full := 0
	var hand_runs_won := {}
	var end_gold := {"win": [], "loss": []}  # §16 / KAN-132: gold left at run end (the Vault's income)
	for i in n:
		var r := Run.start(cfg, int(args.seed) * 100000 + i)
		_play_tracked(r, String(args.bot), act1_normal, act1_boss, by_row)
		if r.screen == "victory":
			wins += 1
			acts[3] += 1
		else:
			acts[int(r.stats.highest_act) - 1] += 1
		end_gold["win" if r.screen == "victory" else "loss"].append(int(r.player.gold))
		rows_full += int(r.stats.trophy_rows)
		for h in r.stats.trophy_hands:
			hands[h] = int(hands.get(h, 0)) + int(r.stats.trophy_hands[h])
			hand_runs[h] = int(hand_runs.get(h, 0)) + 1
			if r.screen == "victory":
				hand_runs_won[h] = int(hand_runs_won.get(h, 0)) + 1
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
	# KAN-083: the funnel – share of runs that cleared each Act (a run that ends in Act 2 cleared Act 1).
	var cleared := [n - acts[0], n - acts[0] - acts[1], acts[3]]
	print("funnel: cleared act 1 %.1f%% -> act 2 %.1f%% -> act 3 (win) %.1f%%" % [
		100.0 * cleared[0] / n, 100.0 * cleared[1] / n, 100.0 * cleared[2] / n])
	print("avg damage per fight: %.2f" % (float(dmg) / maxi(fights, 1)))
	print("avg turns per fight: %.2f" % (float(turns) / maxi(fights, 1)))
	print("act 1 normal fights: avg damage %.2f, avg turns %.2f (target ~5-8 dmg, 4-5 turns)" % [
		float(act1_normal.dmg) / maxi(act1_normal.fights, 1), float(act1_normal.turns) / maxi(act1_normal.fights, 1)])
	print("act 1 boss: avg damage %.2f over %d fights (target ~10-15)" % [float(act1_boss.dmg) / maxi(act1_boss.fights, 1), act1_boss.fights])
	_print_rows(by_row, cfg)
	print("per act and fight type: fights / died in it / avg damage / avg turns / regenerations")
	var keys := by_type.keys()
	keys.sort()
	for k in keys:
		var ft: Dictionary = by_type[k]
		var f := maxi(int(ft.fights), 1)
		print("  %-16s %5d  died %5.1f%%  dmg %5.1f  turns %4.1f  regen %4.1f" % [k, int(ft.fights), 100.0 * ft.lost / f, float(ft.dmg) / f, float(ft.turns) / f, float(ft.regen) / f])
	print("companions at run end: %s" % (str(kept) if not kept.is_empty() else "none"))
	print("bonds: %.2f ranks gained per run, %d companions evolved" % [float(ranks_gained) / n, evolved])
	# KAN-130: per hand – total scored, per run, share of runs with one, and the win rate of those runs.
	print("trophy hands (planning %s, %d full rows): hand / total / %% of rows / per run / runs with one / win%% when one" % ["on" if Bots.hand_aware else "off", rows_full])
	var scored := 0
	for h in Trophies.order(cfg):
		var hr := int(hand_runs.get(h, 0))
		scored += int(hands.get(h, 0))
		print("  %-16s %6d  %5.1f%%  %5.2f  %5.1f%%  %5.1f%%" % [h, int(hands.get(h, 0)), 100.0 * int(hands.get(h, 0)) / maxi(rows_full, 1), float(hands.get(h, 0)) / n, 100.0 * hr / n, 100.0 * int(hand_runs_won.get(h, 0)) / maxi(hr, 1)])
	print("  %-16s %6d  %5.1f%%" % ["no hand", rows_full - scored, 100.0 * (rows_full - scored) / maxi(rows_full, 1)])
	for k in ["win", "loss"]:
		var g: Array = end_gold[k]
		g.sort()
		if not g.is_empty():
			var tot := 0
			for v in g:
				tot += int(v)
			print("leftover gold (%s, %d runs): avg %.1f  median %d  p10 %d  p90 %d" % [k, g.size(), float(tot) / g.size(), g[g.size() / 2], g[g.size() / 10], g[g.size() * 9 / 10]])
	print("TROPHY_JSON " + JSON.stringify({"runs": n, "wins": wins, "rows": rows_full, "hands": hands, "hand_runs": hand_runs}))
	quit()

## Same as Bots.play_run, but records per-fight numbers for Act 1.
var by_type := {}

func _play_tracked(r: Run, kind: String, a1n: Dictionary, a1b: Dictionary, by_row: Dictionary) -> void:
	for step in 600:
		if r.is_over():
			return
		if r.screen == "combat":
			r.start_combat()
			var sevens := 0
			for code in r.encounter_def.get("monsters", []):
				if Card.from_code(code).rank == 7:
					sevens += 1
			Bots.play_combat(r.combat, r.cfg, kind)
			var key := "%d:%d" % [r.act_index, int(r.map.node(r.current_node).row)]
			var row: Dictionary = by_row.get(key, {"fights": 0, "dmg": 0, "turns": 0, "sevens": 0})
			row.fights += 1
			row.dmg += r.combat.damage_taken
			row.turns += r.combat.turn
			row.sevens += sevens
			by_row[key] = row
			# KAN-107: per Act and fight type – deaths, damage, turns, ♥ regenerations.
			var tk := "act %d %s" % [r.act_index + 1, r.encounter_def.get("type", "normal")]
			var ft: Dictionary = by_type.get(tk, {"fights": 0, "dmg": 0, "turns": 0, "lost": 0, "regen": 0})
			ft.fights += 1
			ft.dmg += r.combat.damage_taken
			ft.turns += r.combat.turn
			ft.lost += 1 if r.player.health <= 0 else 0
			ft.regen += r.combat.regenerations
			by_type[tk] = ft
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

## KAN-082: damage and turns per fight for every map row, to see the difficulty steps.
func _print_rows(by_row: Dictionary, cfg: GameConfig) -> void:
	print("per row (all fights reached): dmg / turns / 7s in deck   [fights]")
	var rows := cfg.num("map.rows")
	for a in cfg.act_count():
		var parts := []
		for r in rows + 1:
			var row: Dictionary = by_row.get("%d:%d" % [a, r], {})
			if row.is_empty():
				continue
			var f := maxi(int(row.fights), 1)
			parts.append("%s %.1f/%.1f/%.1f [%d]" % ["B" if r == rows else str(r + 1),
				float(row.dmg) / f, float(row.turns) / f, float(row.sevens) / f, int(row.fights)])
		print("  act %d: %s" % [a + 1, "  ".join(parts)])
