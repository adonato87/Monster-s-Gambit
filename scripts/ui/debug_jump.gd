## Test/screenshot helper: puts a fresh run onto a given screen.
class_name DebugJump
extends RefCounted

static func go(game: Node, run: Run, where: String) -> void:
	match where:
		"act2", "act3":
			run._begin_act(int(where.right(1)) - 1)
		"combat":
			run.enter_node(run.available_nodes()[0])
		"boss":
			run.current_node = run.map.rows[6][0]
			run.enter_node(run.map.boss_id())
		"shop", "rest", "treasure":
			run.current_node = -1
			for id in run.map.nodes.size():
				if run.map.node(id).type == where:
					run.screen = "map"
					run.current_node = -1
					# pretend we're on the row before it
					var row: int = run.map.node(id).row
					if row > 0:
						for pid in run.map.rows[row - 1]:
							if run.map.node(pid).next.has(id):
								run.current_node = pid
					run.enter_node(id)
					return
		"victory", "defeat":
			# play quickly with the strong bot until the run ends, then force the requested result
			Bots.play_run(run, "strong")
			run.screen = where
		"reward":
			run.enter_node(run.available_nodes()[0])
			run.start_combat()
			run.combat.encounter_deck.clear()
			for m in run.combat.lineup.duplicate():
				run.combat.attempts_left = 3
				run.combat.select_target(m.id)
				run.combat.roll(1)
				run.combat.dice = [6]
				run.combat.confirm()
			run.finish_combat()

## ---- Trophy combo test fights (KAN-131, `./play.sh combo <hand> [auto]`) -----------------------------
## Each hand's three cards (they make exactly that hand) and two fillers. Monsters have no traits, so a
## ♥ never regenerates out of the row. "none" is a full row that makes no hand.
const COMBOS := {
	"straight_flush": ["6H", "7H", "8H"],
	"three_of_a_kind": ["7S", "7H", "7D"],
	"flush": ["4D", "8D", "QD"],
	"straight": ["6C", "7D", "8S"],
	"pair": ["7S", "7H", "9C"],
	"none": ["4C", "8D", "QS"],
}
const COMBO_FILLERS := ["2S", "KC"]
const COMBO_ALIASES := {"sf": "straight_flush", "three": "three_of_a_kind", "trips": "three_of_a_kind"}

## The hand id for a command-line name ("" if unknown).
static func combo_hand(name: String) -> String:
	var h := name.to_lower().replace("-", "_")
	h = COMBO_ALIASES.get(h, h)
	return h if COMBOS.has(h) else ""

## Puts the run into an Act 2 fight with the hand's first two cards already in the Trophy row; the
## lineup holds the third (between the two fillers), so one catch completes the hand. 10 catch
## attempts a turn. Call show_current() afterwards.
static func combo_fight(run: Run, hand: String) -> void:
	var cards: Array = COMBOS[hand]
	var codes := [COMBO_FILLERS[0], cards[2], COMBO_FILLERS[1]]
	run._begin_act(1)
	run.enter_node(run.available_nodes()[0])
	var c := run.combat  # not started yet: the combat screen starts it when shown
	var ms: Array[Monster] = []
	for code in codes:
		ms.append(Monster.from_code(code, run.cfg, []))
	c.encounter_deck = ms
	c.lineup_size = codes.size()
	c.trophy_enabled = true
	c.trophy_row.clear()
	for code in cards.slice(0, 2):
		c.trophy_row.append(Monster.from_code(code, run.cfg, []))
	c.base_attempts = 10
	run.player.health = run.player.max_health

## Catches the Monster showing `code` with an exact roll, through the real combat API. Returns the
## events (the screen handles them), or [] if it is not in the lineup.
static func combo_catch(run: Run, code: String) -> Array:
	var c := run.combat
	for m in c.lineup:
		if m.card.code() == code:
			c.attempts_left = maxi(c.attempts_left, 1)
			c.select_target(m.id)
			c.roll(2)
			var v := m.value(run.cfg)
			c.dice = [1, v - 1] if v <= 7 else [v - 6, 6]
			return c.confirm()
	return []
