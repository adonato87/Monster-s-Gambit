extends TestCase

func _seq(rng: Rng, n: int) -> Array:
	var out := []
	for i in n:
		out.append(rng.next_u32())
	return out

func test_same_seed_same_sequence() -> void:
	assert_eq(_seq(Rng.new(42), 50), _seq(Rng.new(42), 50))

func test_different_seed_different_sequence() -> void:
	assert_ne(_seq(Rng.new(42), 10), _seq(Rng.new(43), 10))

func test_known_vector() -> void:
	# Reference Mulberry32 output for seed 1 (JS reference implementation).
	var r := Rng.new(1)
	assert_eq(r.next_u32(), 2693262067)
	assert_eq(r.next_u32(), 11749833)

func test_values_are_u32() -> void:
	var r := Rng.new(7)
	for i in 2000:
		var v := r.next_u32()
		assert_true(v >= 0 and v <= 0xFFFFFFFF)

func test_die_range_and_rough_uniformity() -> void:
	var r := Rng.new(123)
	var counts := [0, 0, 0, 0, 0, 0]
	for i in 60000:
		var d := r.roll_die()
		assert_true(d >= 1 and d <= 6)
		counts[d - 1] += 1
	for c in counts:
		assert_near(c / 60000.0, 1.0 / 6.0, 0.01, "face frequency")

func test_shuffle_is_permutation_and_deterministic() -> void:
	var a := range(20)
	var b := range(20)
	Rng.new(9).shuffle(a)
	Rng.new(9).shuffle(b)
	assert_eq(a, b)
	var sorted := a.duplicate()
	sorted.sort()
	assert_eq(sorted, range(20))
	assert_ne(a, range(20))

func test_state_restore_replays() -> void:
	var r := Rng.new(5)
	r.next_u32()
	var s := r.get_state()
	var first := _seq(r, 5)
	r.set_state(s)
	assert_eq(_seq(r, 5), first)

func test_string_seed_stable() -> void:
	assert_eq(Rng.hash_string("monster"), Rng.hash_string("monster"))
	assert_ne(Rng.hash_string("monster"), Rng.hash_string("monsters"))
	assert_eq(Rng.hash_string(""), 0x811C9DC5)

func test_weighted() -> void:
	var r := Rng.new(3)
	var hits := 0
	for i in 10000:
		if r.weighted_index([1, 3]) == 1:
			hits += 1
	assert_near(hits / 10000.0, 0.75, 0.02)
	assert_eq(r.weighted_index([0, 0, 5]), 2)

## Regression: chance()/weighted_index() must use this Rng, not Godot's global randf().
func test_chance_and_weighted_are_seeded() -> void:
	var seq := func() -> Array:
		var r := Rng.new(5)
		var out := []
		for i in 50:
			out.append(r.chance(0.35))
			out.append(r.weighted_index([1, 2, 3]))
			out.append(r.weighted_key({"a": 1, "b": 1}))
		return out
	assert_eq(seq.call(), seq.call())
