## Achievement rarity simulator (§17, KAN-143). Plays careers like tools/vault_sim.gd (real profile:
## perks grow, Challenge unlocks, achievements checked by Meta.record_run) and reports, for each
## achievement, how many careers unlocked it by run 10 / 40 / max_runs and the median unlock run,
## against its tier. Tiers are judged per player: starter = most new players (simple bot) by run 10;
## middle = most skilled players (strong bot) by run 40, but not most new players by run 10;
## prestige = few new players by run 40, yet reachable by skilled players. Run both bots.
## Usage: godot4 --headless --path . --script res://tools/achievement_sim.gd -- [careers=12] [bot=strong]
##        [challenge=top|0] [max_runs=100] [seed=1] [achievements.list.3.when.exact_catches=8 ...]
extends SceneTree

func _initialize() -> void:
	var args := {"careers": "12", "bot": "strong", "challenge": "top", "max_runs": "100", "seed": "1"}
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
	var n := int(args.careers)
	var max_runs := int(args.max_runs)
	var unlocked_at := {}  # id -> [run number per career that unlocked it]
	var per_run := {}  # id -> runs whose own facts met it (ignoring "once"), for a per-run chance
	var runs_total := 0
	var dist := {}  # fact -> values per run (won runs only for "win_" facts)
	var boss_min := []  # least damage taken in a won boss fight, per run that beat one
	for c in n:
		var p := Meta.empty_profile()
		for i in max_runs:
			var ch := int(p.challenge_unlocked) if args.challenge == "top" else 0
			var fams := Meta.starter_families(p)
			var setup := Meta.make_setup(cfg, p, ch, str(fams[0]) if not fams.is_empty() else "")
			var r := Run.start(cfg, int(args.seed) * 1000003 + c * 1009 + i, setup)
			Bots.play_run(r, str(args.bot))
			runs_total += 1
			var rep := Meta.record_run(cfg, p, r.summary())
			var f := Achievements.facts(cfg, r.summary(), p)
			for k in ["exact_catches", "critical_catches", "companion_rank", "hands", "relic_count", "gold_left", "lowest_health", "damage_taken", "shop_buys", "families_kept", "trainer_level", "caught"]:
				var key: String = (("win_" if bool(f.win) else "loss_") + k) if k in ["gold_left", "lowest_health", "damage_taken", "shop_buys"] else k
				if not dist.has(key):
					dist[key] = []
				dist[key].append(int(f[k]))
			if bool(f.win):
				if not dist.has("win_final_boss_damage"):
					dist["win_final_boss_damage"] = []
				dist["win_final_boss_damage"].append(int(f.final_boss_damage))
			for h in ["hand_straight_flush", "hand_three_of_a_kind", "caught_times"]:
				if not dist.has(h):
					dist[h] = []
				dist[h].append(int(f[h]))
			if int(r.stats.boss_damage_min) >= 0:
				boss_min.append(int(r.stats.boss_damage_min))
			for a in Achievements.list(cfg):
				if Achievements.met(a.when, f):
					per_run[a.id] = int(per_run.get(a.id, 0)) + 1
			for a in rep.achievements:
				if not unlocked_at.has(a.id):
					unlocked_at[a.id] = []
				unlocked_at[a.id].append(i + 1)
	print("per-run facts: p50 / p90 / p99 / max   (p10 for lowest_health and damage_taken)")
	var keys := dist.keys()
	keys.sort()
	for k in keys:
		var a: Array = dist[k]
		a.sort()
		print("  %-22s n=%-5d p10 %4d  p50 %4d  p90 %4d  p99 %4d  max %4d" % [k, a.size(), a[a.size() / 10], a[a.size() / 2], a[a.size() * 9 / 10], a[mini(a.size() - 1, a.size() * 99 / 100)], a[-1]])
	if not boss_min.is_empty():
		boss_min.sort()
		print("  %-22s n=%-5d min %d  p10 %d  p50 %d" % ["boss fight least dmg", boss_min.size(), boss_min[0], boss_min[boss_min.size() / 10], boss_min[boss_min.size() / 2]])
	print("bot=%s challenge=%s careers=%d max_runs=%d runs=%d" % [args.bot, args.challenge, n, max_runs, runs_total])
	print("%-16s %-8s %7s %7s %7s %7s %8s  %s" % ["achievement", "tier", "by 10", "by 40", "by max", "median", "per run", "verdict"])
	for a in Achievements.list(cfg):
		var runs: Array = unlocked_at.get(a.id, [])
		runs.sort()
		var by10 := runs.filter(func(x): return x <= 10).size()
		var by40 := runs.filter(func(x): return x <= 40).size()
		var med := str(runs[runs.size() / 2]) if runs.size() * 2 > n else "-"
		var verdict := "ok"
		var simple := str(args.bot) == "simple"
		match str(a.tier):
			"starter":
				if simple and by10 * 2 <= n:
					verdict = "TOO RARE"
			"middle":
				if not simple and by40 * 2 <= n:
					verdict = "TOO RARE"
				elif simple and by10 * 2 > n:
					verdict = "TOO EASY"
			"prestige":
				if not simple and runs.is_empty():
					verdict = "UNREACHED"
				elif simple and by40 * 2 > n:
					verdict = "TOO EASY"
		print("%-16s %-8s %4d/%-2d %4d/%-2d %4d/%-2d %7s %7.1f%%  %s" % [a.id, a.tier, by10, n, by40, n, runs.size(), n, med,
			100.0 * int(per_run.get(a.id, 0)) / maxi(runs_total, 1), verdict])
	quit()
