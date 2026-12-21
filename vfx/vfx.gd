## VFX autoload (docs/vfx-plan.md): visual "juice" layered on top of the game. Effects only react
## to existing signals and events; they never change game state, timing that matters, saves or
## randomness. Each effect is a child node in vfx/effects/ with its own VFXSettings toggle.
extends Node

## Combat screens report the events they handle (one-line emit in combat_screen._handle).
signal combat_events(screen: Control, events: Array)
## The Game reports each screen it shows (one-line emit in game._show).
signal screen_shown(screen: Control)

## Visual randomness only. Never use randf()/randi()/randomize(): that global stream must stay
## exactly as the game left it (gameplay itself rolls through Rng, but we don't touch either).
var rng := RandomNumberGenerator.new()
## Overlay for effects drawn above a screen (under the CRT post-process layer, which is 100).
var layer: CanvasLayer

const EFFECTS := [
	"res://vfx/effects/button_squash.gd",
	"res://vfx/effects/counter_pop.gd",
	"res://vfx/effects/damage_splatter.gd",
	"res://vfx/effects/boss_shimmer.gd",
	"res://vfx/effects/logo_bob.gd",
	"res://vfx/effects/treasure_burst.gd",
	"res://vfx/effects/reward_flip.gd",
	"res://vfx/effects/monster_fly_in.gd",
	"res://vfx/effects/boss_intro.gd",
	"res://vfx/effects/trophy_combo.gd",
]

func _ready() -> void:
	rng.seed = 0x5EED
	layer = CanvasLayer.new()
	layer.name = "VFXLayer"
	layer.layer = 50
	add_child(layer)
	for p in EFFECTS:
		var e: Node = load(p).new()
		e.name = p.get_file().get_basename()
		add_child(e)
