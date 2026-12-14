## A Monster in an encounter (§4): a playing card plus traits, armor and (for bosses) catch health.
class_name Monster
extends RefCounted

const FIERCE := "fierce"
const ARMORED := "armored"
const REGENERATE := "regenerate"
const TREASURE := "treasure"
const ALL_TRAITS := [FIERCE, ARMORED, REGENERATE, TREASURE]
## §4.4: the trait comes from the Monster card's suit (indexed by Card.Suit).
const SUIT_TRAIT := [FIERCE, ARMORED, REGENERATE, TREASURE]
## Joker rule break "traits swapped" (♠↔♣, ♥↔♦).
const SWAPPED := {FIERCE: ARMORED, ARMORED: FIERCE, REGENERATE: TREASURE, TREASURE: REGENERATE}

static var _next_id := 1

var id: int
var card: Card
var traits: Array[String] = []
var is_elite := false
var is_boss := false
## Boss data id from data/bosses.json ("" for normal Monsters).
var boss_id := ""
## Successful catches still needed. Normal = 1, Armored = 2 (§4.4), bosses from data (§9).
var catches_needed := 1
## Armor still intact (Armored trait, before its first successful catch).
var armored_intact := false
## Display name for bosses / Joker.
var display_name := ""
## Bosses with special numeric rules (Joker has no value, A-12).
var value_override := -1
var damage_override := -1
var critical_only_override := false

func _init(card_in: Card = null) -> void:
	card = card_in
	id = _next_id
	_next_id += 1

## Creates a Monster from a card with the trait of its suit if that trait is enabled.
static func from_card(c: Card, cfg: GameConfig, enabled_traits: Array = ALL_TRAITS) -> Monster:
	var m := Monster.new(c)
	var t: String = SUIT_TRAIT[c.suit]
	if enabled_traits.has(t):
		m.add_trait(t, cfg)
	return m

static func from_code(code: String, cfg: GameConfig, enabled_traits: Array = ALL_TRAITS) -> Monster:
	return from_card(Card.from_code(code), cfg, enabled_traits)

func add_trait(t: String, cfg: GameConfig) -> void:
	if traits.has(t):
		return
	traits.append(t)
	if t == ARMORED and not is_boss:
		catches_needed = cfg.num("traits.armored_catches")
		armored_intact = true

## Traits in effect, applying the Joker swap rule break when active.
func effective_traits(swapped := false) -> Array:
	if not swapped:
		return traits.duplicate()
	return traits.map(func(t): return SWAPPED[t])

func has_trait(t: String, swapped := false) -> bool:
	return effective_traits(swapped).has(t)

func value(cfg: GameConfig) -> int:
	return value_override if value_override >= 0 else card.value(cfg)

func points(cfg: GameConfig) -> int:
	return card.monster_points(cfg) if card != null else 0

func is_ace() -> bool:
	return card != null and card.is_ace()

## Damage dealt in the Enemy response (§4.3): table damage + Fierce + global modifiers.
func damage(cfg: GameConfig, swapped := false, global_bonus := 0) -> int:
	var d := damage_override if damage_override >= 0 else card.base_damage(cfg)
	if has_trait(FIERCE, swapped):
		d += cfg.num("traits.fierce_bonus_damage")
	return d + global_bonus

## Catch rule context for this Monster (§3.1). Aces and some bosses are Critical-only.
func catch_context(cfg: GameConfig) -> CatchRules.CatchContext:
	return CatchRules.context(cfg, value(cfg), is_ace() or critical_only_override)

## Gold on catch from Treasure (§4.4).
func treasure_gold(cfg: GameConfig, swapped := false) -> int:
	if not has_trait(TREASURE, swapped):
		return 0
	return value(cfg) * cfg.num("traits.treasure_gold_multiplier")

## Applies one successful catch. Returns {"caught": bool, "armor_broken": bool, "remaining": int}.
func register_hit() -> Dictionary:
	var broke := false
	if armored_intact:
		armored_intact = false
		broke = true
	catches_needed -= 1
	return {"caught": catches_needed <= 0, "armor_broken": broke, "remaining": maxi(catches_needed, 0)}

func label() -> String:
	if display_name != "":
		return display_name
	return card.label()

func to_dict() -> Dictionary:
	return {"id": id, "card": card.code() if card else "", "traits": traits, "elite": is_elite,
		"boss": boss_id, "catches_needed": catches_needed, "armored": armored_intact}
