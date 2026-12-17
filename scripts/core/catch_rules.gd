## Catch resolution (§3.1) as pure functions over final dice values.
## `ctx` is a CatchContext describing everything that can change the rules for one attempt
## (Ace rule, boss restrictions, relics, Joker rule breaks).
class_name CatchRules
extends RefCounted

## Rule set for one catch attempt. Build with CatchRules.context(cfg) then adjust.
class CatchContext:
	extends RefCounted
	## Numeric value to match exactly (J/Q/K = 10). 0 disables exact matches.
	var target_value := 0
	## Aces / Joker: exact totals never count (§3.1 Ace rule, §9.4).
	var critical_only := false
	## One-die faces that count as a Critical (default [6]).
	var one_die_critical_faces: Array = [6]
	## KAN-102: one-die faces that become a Critical only if a coin flip lands heads (Lucky Coin: 5).
	var coin_flip_faces: Array = []
	## Two-dice doubles count as a Critical (Joker rule break can disable).
	var doubles_critical := true
	## Exact match tolerance (Joker "Gift" rule break = 1).
	var exact_tolerance := 0

## Default context for a target value, from config.
static func context(cfg: GameConfig, target_value: int, critical_only := false) -> CatchContext:
	var c := CatchContext.new()
	c.target_value = target_value
	c.critical_only = critical_only
	c.one_die_critical_faces = cfg.balance("catch.one_die_critical_faces").map(func(v): return int(v))
	c.doubles_critical = bool(cfg.balance("catch.two_dice_doubles_critical"))
	return c

static func total(dice: Array) -> int:
	var t := 0
	for d in dice:
		t += int(d)
	return t

static func is_critical(dice: Array, ctx: CatchContext) -> bool:
	if dice.size() == 1:
		return ctx.one_die_critical_faces.has(int(dice[0]))
	if dice.size() == 2:
		return ctx.doubles_critical and int(dice[0]) == int(dice[1])
	return false

static func is_exact(dice: Array, ctx: CatchContext) -> bool:
	if ctx.critical_only or ctx.target_value <= 0:
		return false
	return absi(total(dice) - ctx.target_value) <= ctx.exact_tolerance

## KAN-102: a one-die roll that is a Critical only if the coin flip lands heads (Lucky Coin).
static func is_coin_flip(dice: Array, ctx: CatchContext) -> bool:
	return dice.size() == 1 and not is_critical(dice, ctx) and ctx.coin_flip_faces.has(int(dice[0]))

## Returns {success, exact, critical, coin_flip, total}. `coin_flip` means a heads would add a
## Critical; it never counts as a success here (the flip happens on Catch, Combat._confirm).
static func evaluate(dice: Array, ctx: CatchContext) -> Dictionary:
	assert(dice.size() == 1 or dice.size() == 2, "catch uses 1 or 2 dice")
	var crit := is_critical(dice, ctx)
	var exact := is_exact(dice, ctx)
	return {"success": crit or exact, "exact": exact, "critical": crit,
		"coin_flip": is_coin_flip(dice, ctx), "total": total(dice)}

## Probability of success for a fresh roll with no card play, by exhaustive enumeration (§3.2).
static func success_probability(dice_count: int, ctx: CatchContext) -> float:
	var hits := 0
	var n := 0
	if dice_count == 1:
		for a in range(1, 7):
			n += 1
			if evaluate([a], ctx).success:
				hits += 1
	else:
		for a in range(1, 7):
			for b in range(1, 7):
				n += 1
				if evaluate([a, b], ctx).success:
					hits += 1
	return float(hits) / float(n)

static func roll(rng: Rng, dice_count: int) -> Array:
	var out := []
	for i in dice_count:
		out.append(rng.roll_die())
	return out
