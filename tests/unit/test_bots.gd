extends TestCase

var cfg := GameConfig.default_config()

func test_bots_finish_runs_without_errors() -> void:
	for kind in ["simple", "strong"]:
		for s in 5:
			var r := Run.start(cfg, 500 + s)
			Bots.play_run(r, kind)
			assert_true(r.is_over(), "%s seed %d" % [kind, s])

func test_strong_beats_simple() -> void:
	var wins := {"simple": 0, "strong": 0}
	for kind in wins:
		for s in 30:
			var r := Run.start(cfg, 900 + s)
			Bots.play_run(r, kind)
			if r.screen == "victory":
				wins[kind] += 1
	assert_true(wins.strong > wins.simple, "strong %d vs simple %d" % [wins.strong, wins.simple])
