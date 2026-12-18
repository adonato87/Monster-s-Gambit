## Relic balance probe (KAN-103..106). Strong bot by default. Prints one "JSON {...}" line per run.
##   godot4 --headless --path . --script res://tools/relic_sim.gd -- runs=50 seed=1 [bot=strong] [relics=a+b]
## relics=... gives those relics at the start (power test); without it the run finds relics as usual.
## cfg.<path>=<json> overrides a config value for the batch (tuning without editing data/*.json).
## Per run: relics held entering Act 2, Act 3, and at the start of the final boss fight ("final"),
## whether the run was won, the highest Act reached, and where a lost run died (died_in). Summarise with tools/relic_report.py.
extends SceneTree

func _initialize() -> void:
	var a := {"runs": "50", "seed": "1", "bot": "strong", "relics": ""}
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2:
			a[kv[0]] = kv[1]
	var cfg := GameConfig.default_config()
	# Tuning without editing data: cfg.<path>=<json>, e.g. cfg.balance.shop.relics_shown=1
	for k in a:
		if str(k).begins_with("cfg."):
			cfg.set_value(str(k).substr(4), JSON.parse_string(a[k]))
	var given: Array = [] if a.relics == "" else Array(a.relics.split("+"))
	var last_act := cfg.act_count() - 1
	for i in int(a.runs):
		var r := Run.start(cfg, int(a.seed) * 1000000 + i)
		for id in given:
			Relics.acquire(cfg, r.player, id)
		var rec := {"given": a.relics, "act2": null, "act3": null, "final": null}
		for step in 5000:
			if r.is_over():
				break
			Bots.play_run(r, a.bot, 1)
			var act := int(r.stats.highest_act)
			if act >= 2 and rec.act2 == null:
				rec.act2 = r.player.relics.duplicate()
			if act >= 3 and rec.act3 == null:
				rec.act3 = r.player.relics.duplicate()
			if rec.final == null and r.screen == "combat" and r.act_index == last_act and r.current_node >= 0 \
					and r.map.node(r.current_node).type == "boss":
				rec.final = r.player.relics.duplicate()
		rec["end"] = r.player.relics.duplicate()
		rec["win"] = r.screen == "victory"
		rec["act"] = int(r.stats.highest_act)
		# KAN-107: where a lost run died ("2 boss" = the Act 2 Boss), for per-boss death rates.
		rec["died_in"] = "" if rec.win else "%d %s" % [r.act_index + 1, str(r.encounter_def.get("type", ""))]
		print("JSON " + JSON.stringify(rec))
	quit()
