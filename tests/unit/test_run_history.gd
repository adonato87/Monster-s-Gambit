## KAN-036: run history storage.
extends TestCase

func _summary(result: String, pts: int, act: int, seed: int) -> Dictionary:
	var s := {"result": result, "total_points": pts, "monsters_caught": pts / 5, "seed": seed}
	if result != "victory":
		s["highest_act"] = act
	return s

func test_records_newest_first_with_totals() -> void:
	RunHistory.clear()
	assert_eq(RunHistory.runs(), [])
	assert_eq(RunHistory.best().runs, 0)
	RunHistory.record(_summary("defeat", 40, 2, 1))
	RunHistory.record(_summary("victory", 120, 3, 2))
	RunHistory.record(_summary("defeat", 10, 1, 3))
	var list := RunHistory.runs()
	assert_eq(list.map(func(e): return int(e.seed)), [3, 2, 1])
	assert_eq(int(list[1].act), 3, "a victory reached the last Act")
	assert_eq(RunHistory.best(), {"runs": 3, "wins": 1, "best_points": 120, "best_act": 3})
	assert_true(RunHistory.describe(list[1]).contains("Victory!"))
	assert_true(RunHistory.describe(list[0]).contains("Fell in Act 1"))

func test_keeps_the_last_max_but_counts_all() -> void:
	RunHistory.clear()
	for i in RunHistory.MAX + 5:
		RunHistory.record(_summary("defeat", i, 1, i))
	assert_eq(RunHistory.runs().size(), RunHistory.MAX)
	assert_eq(int(RunHistory.runs()[0].seed), RunHistory.MAX + 4)
	assert_eq(RunHistory.best().runs, RunHistory.MAX + 5, "lifetime totals keep counting")

func test_bad_file_reads_as_empty() -> void:
	var f := FileAccess.open(RunHistory.path, FileAccess.WRITE)
	f.store_string("[[[")
	f = null
	assert_eq(RunHistory.runs(), [])
	RunHistory.record(_summary("defeat", 5, 1, 9))
	assert_eq(RunHistory.runs().size(), 1, "recording over a bad file starts fresh")
	RunHistory.clear()
