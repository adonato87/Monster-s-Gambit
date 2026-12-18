## Damage splatter (toggle "damage_splatter"; ref: dndg_01_blackjack_round f_01–f_04, the splatter
## on the HP panel). When the player takes damage, red pixel drops burst from the Health bar and
## fall; more damage, more drops. Plays on top of the game's existing flash, shake and "-N HP".
## Drawn on the VFX overlay layer; touches nothing on the screen.
extends Node

const TOGGLE := "damage_splatter"
const COLORS := [Color("bf1929"), Color("e2384a"), Color("ff5a6a"), Color("8a0f1c")]

func _ready() -> void:
	get_parent().combat_events.connect(_on_events)

static func drops_for(taken: int) -> int:
	return clampi(8 + taken * 3, 10, VFXBurst.MAX)

func _on_events(screen: Control, events: Array) -> void:
	if not VFXSettings.enabled(TOGGLE):
		return
	for e: Dictionary in events:
		if str(e.get("type", "")) == "damage" and int(e.get("taken", 0)) > 0:
			var bar = screen.get("bar_hp")
			if bar is Control and bar.is_inside_tree():
				splatter(bar.get_global_rect(), int(e.taken))

func splatter(rect: Rect2, taken: int) -> VFXBurst:
	var vfx := get_parent()
	# from the right end of the bar, spraying up and to the right, away from the game's "-N HP"
	# number (which floats up at the left of the panel), then falling
	var origin := Vector2(rect.end.x - 6.0, rect.get_center().y)
	return VFXBurst.spawn(vfx.layer, origin, drops_for(taken), COLORS, vfx.rng,
		Vector2(160, 380), -PI / 4.0, PI * 0.45, Vector2(4, 8), Vector2(0.45, 0.85), 1100.0)
