## Card Vault pricing simulator (§16.3, KAN-138). Plays whole "careers": runs one after another with
## a real profile, so Trainer perks grow, Challenge levels unlock and leftover gold is banked through
## Meta.record_run. After each run the player buys the cheapest open Vault cards, deck by deck.
## Reports how many runs each deck takes to complete and the most cards one run's gold could buy.
## Usage: godot4 --headless --path . --script res://tools/vault_sim.gd -- [careers=20] [bot=strong]
##        [challenge=top|0] [max_runs=80] [seed=1] [buy=focus|cheapest] [vault.prices.frostbite.number=90 ...]
## buy=focus (default) finishes one deck before starting the next, saving up when it can't afford the
## next card; buy=cheapest spends on the cheapest open card of any deck.
extends SceneTree

func _initialize() -> void:
	var args := {"careers": "20", "bot": "strong", "challenge": "top", "max_runs": "80", "seed": "1", "buy": "focus"}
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
	var decks := Vault.deck_ids(cfg)
	var done_at := {}  # deck -> [run number each career completed it (buyable cards only)]
	for d in decks:
		done_at[d] = []
	var best_single := {}  # deck -> most cards of that deck bought after one run
	var leftover := []
	var wins := 0
	var runs_total := 0
	for c in int(args.careers):
		var p := Meta.empty_profile()
		var finished := {}
		for i in int(args.max_runs):
			var ch := int(p.challenge_unlocked) if args.challenge == "top" else 0
			var setup := Meta.make_setup(cfg, p, ch, _starter(p))
			var r := Run.start(cfg, int(args.seed) * 1000003 + c * 1009 + i, setup)
			Bots.play_run(r, str(args.bot))
			runs_total += 1
			wins += 1 if r.screen == "victory" else 0
			var s := r.summary()
			leftover.append(int(s.gold_left))
			Meta.record_run(cfg, p, s)
			var bought := _buy_all(cfg, p.vault, decks if args.buy == "cheapest" else _focus(cfg, p.vault, decks))
			for d in bought:
				best_single[d] = maxi(int(best_single.get(d, 0)), int(bought[d]))
			for d in decks:
				if not finished.has(d) and _buyable_left(cfg, p.vault, d) == 0:
					finished[d] = i + 1
					done_at[d].append(i + 1)
			if finished.size() == decks.size():
				break
	leftover.sort()
	print("buy=%s bot=%s challenge=%s careers=%s  win rate %.1f%%  runs %d" % [args.buy, args.bot, args.challenge, args.careers, 100.0 * wins / maxi(runs_total, 1), runs_total])
	print("leftover gold per run: median %d  p10 %d  p90 %d  max %d" % [leftover[leftover.size() / 2], leftover[leftover.size() / 10], leftover[leftover.size() * 9 / 10], leftover[-1]])
	for d in decks:
		var a: Array = done_at[d]
		a.sort()
		var cost := _deck_cost(cfg, d)
		if a.is_empty():
			print("  %-10s cost %6d  not completed within %s runs  most cards after one run: %d" % [d, cost, args.max_runs, int(best_single.get(d, 0))])
		else:
			print("  %-10s cost %6d  completed by run: median %d  p10 %d  p90 %d  (%d/%s careers)  most cards after one run: %d" % [
				d, cost, a[a.size() / 2], a[a.size() / 10], a[mini(a.size() - 1, a.size() * 9 / 10)], a.size(), args.careers, int(best_single.get(d, 0))])
	quit()

## buy=focus: only the first deck that still has cards to buy.
func _focus(cfg: GameConfig, v: Dictionary, decks: Array) -> Array:
	for d in decks:
		if _buyable_left(cfg, v, d) > 0:
			return [d]
	return []

## The family the player has kept most (the starter perk needs one kept before), or none.
func _starter(p: Dictionary) -> String:
	var fams := Meta.starter_families(p)
	return str(fams[0]) if not fams.is_empty() else ""

## Buys the cheapest open item until nothing affordable is left. Returns cards bought per deck.
func _buy_all(cfg: GameConfig, v: Dictionary, decks: Array) -> Dictionary:
	var out := {}
	while true:
		var best_deck := ""
		var best_item := ""
		var best_price := 1 << 30
		for d in decks:
			for item in Vault.all_items():
				if Vault.buy_block(cfg, v, d, item) == "":
					var pr := Vault.price(cfg, d, item)
					if pr < best_price:
						best_price = pr
						best_deck = d
						best_item = item
		if best_deck == "":
			return out
		Vault.buy(cfg, v, best_deck, best_item)
		out[best_deck] = int(out.get(best_deck, 0)) + 1
	return out

func _buyable_left(cfg: GameConfig, v: Dictionary, d: String) -> int:
	var n := 0
	for item in Vault.all_items():
		if Vault.price(cfg, d, item) >= 0 and not Vault.owns(v, d, item):
			n += 1
	return n

func _deck_cost(cfg: GameConfig, d: String) -> int:
	var t := 0
	for item in Vault.all_items():
		t += maxi(0, Vault.price(cfg, d, item))
	return t
