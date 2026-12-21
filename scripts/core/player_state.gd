## Run-level player state (§7, §6.2, §11, §13): health, gold, permanent deck, relics, companions.
class_name PlayerState
extends RefCounted

var max_health: int
var health: int
var gold := 0
var deck: Array[Card] = []
var relics: Array[String] = []
## Kept companions as card codes (§13), in slot order.
var companions: Array[String] = []
## Per companion slot: Bonds XP toward the next rank, and the code it was caught as (§13.5).
var companion_xp: Array[int] = []
var companion_origin: Array[String] = []
## Per companion slot: Mastery stars of an Ace (§13.7).
var companion_stars: Array[int] = []
## Cards removed at shops this run (each removal costs more, §6.3).
var removals := 0
## Block only exists during combat; reset at Cleanup (§7).
var block := 0
## Lowest health reached this run (§17 Close Call). -1 = not hurt yet.
var lowest_health := -1

static func new_run(cfg: GameConfig) -> PlayerState:
	var p := PlayerState.new()
	p.max_health = cfg.num("player.max_health")
	p.health = p.max_health
	p.deck = DeckPiles.starting_deck(cfg)
	return p

## Heals up to max health; returns the amount actually healed.
func heal(amount: int) -> int:
	var before := health
	health = mini(max_health, health + maxi(amount, 0))
	return health - before

## Applies damage after Block. Returns {"blocked": n, "taken": n}.
func take_damage(amount: int) -> Dictionary:
	var blocked := mini(block, amount)
	block -= blocked
	var taken := amount - blocked
	health = maxi(0, health - taken)  # KAN-047: health bottoms out at 0 (§7); `taken` is the full hit
	if taken > 0:
		lowest_health = health if lowest_health < 0 else mini(lowest_health, health)
	return {"blocked": blocked, "taken": taken}

func is_dead() -> bool:
	return health <= 0

func has_relic(id: String) -> bool:
	return relics.has(id)
