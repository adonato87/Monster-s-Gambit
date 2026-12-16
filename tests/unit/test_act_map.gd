extends TestCase

var cfg := GameConfig.default_config()

func _maps(act: int, n := 40) -> Array:
	var out := []
	for s in n:
		out.append(ActMap.generate(cfg, Rng.new(s * 7 + act), act))
	return out

func test_shape() -> void:
	for m in _maps(0):
		assert_eq(m.rows.size(), 8, "7 rows + boss")
		for r in 7:
			assert_true(m.rows[r].size() >= 2 and m.rows[r].size() <= 4, "row size")
		assert_eq(m.rows[7].size(), 1)
		assert_eq(m.node(m.boss_id()).type, ActMap.BOSS)

func test_edges_and_no_dead_ends() -> void:
	for act in 3:
		for m in _maps(act):
			var incoming := {}
			for r in 7:
				for id in m.rows[r]:
					var nx: Array = m.node(id).next
					if r < 6:
						assert_true(nx.size() >= 1 and nx.size() <= 2, "1-2 edges")
					else:
						assert_eq(nx, [m.boss_id()])
					for t in nx:
						assert_eq(m.node(t).row, r + 1, "edges go to next row")
						incoming[t] = true
			for r in range(1, 8):
				for id in m.rows[r]:
					assert_true(incoming.has(id), "every node reachable")

func test_non_crossing() -> void:
	for m in _maps(1):
		for r in 6:
			var edges := []
			for id in m.rows[r]:
				for t in m.node(id).next:
					edges.append([m.node(id).col, m.node(t).col])
			for e in edges:
				for f in edges:
					assert_false(e[0] < f[0] and e[1] > f[1], "crossing edges")

func test_row_rules_and_required_types() -> void:
	for act in 3:
		for m in _maps(act):
			for id in m.rows[0]:
				assert_eq(m.node(id).type, "normal")
			for id in m.rows[6]:
				assert_eq(m.node(id).type, "rest")
			assert_true(m.count_type("shop") >= 1, "shop")
			assert_true(m.count_type("rest") >= 1, "rest")

func test_act1_no_elites() -> void:
	for m in _maps(0, 80):
		assert_eq(m.count_type("elite"), 0)
	var elites := 0
	for m in _maps(2, 40):
		elites += m.count_type("elite")
	assert_true(elites > 0, "later acts have elites")

func test_deterministic() -> void:
	assert_eq(ActMap.generate(cfg, Rng.new(5), 1).to_dict(), ActMap.generate(cfg, Rng.new(5), 1).to_dict())

## KAN-086: no path has two Rests or two Shops in a row.
func test_no_back_to_back_rests_or_shops() -> void:
	var checked := 0
	for act in 3:
		for m in _maps(act, 120):
			for n in m.nodes:
				if not ["rest", "shop"].has(n.type):
					continue
				for nid in n.next:
					assert_ne(m.node(nid).type, n.type, "act %d: %s → %s" % [act + 1, n.type, m.node(nid).type])
					checked += 1
			assert_true(m.count_type("shop") >= 1, "still a shop")
	assert_true(checked > 100)
