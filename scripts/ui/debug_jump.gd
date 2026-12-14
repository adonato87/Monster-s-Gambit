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
