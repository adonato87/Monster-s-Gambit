## Seeded, deterministic random number generator (§12.2).
## Mulberry32 implemented with 32-bit-safe arithmetic, so results are identical on every platform and
## independent of Godot's built-in RNG. All game randomness must flow through a single instance.
class_name Rng
extends RefCounted

const MASK32 := 0xFFFFFFFF

var seed_value: int
var state: int

func _init(seed_in: int = 0) -> void:
	seed_value = seed_in & MASK32
	state = seed_value

## Builds an Rng from any text seed (e.g. a player-entered seed string).
static func from_string(text: String) -> Rng:
	return Rng.new(hash_string(text))

## FNV-1a 32-bit hash; stable across runs and platforms (unlike String.hash()).
static func hash_string(text: String) -> int:
	var h := 0x811C9DC5
	for b in text.to_utf8_buffer():
		h = _imul(h ^ b, 0x01000193)
	return h

static func _imul(a: int, b: int) -> int:
	a &= MASK32
	b &= MASK32
	var lo := a * (b & 0xFFFF)
	var hi := ((a * (b >> 16)) & 0xFFFF) << 16
	return (lo + hi) & MASK32

## Next raw unsigned 32-bit value.
func next_u32() -> int:
	state = (state + 0x6D2B79F5) & MASK32
	var t := state
	t = _imul(t ^ (t >> 15), t | 1)
	t = (t ^ ((t + _imul(t ^ (t >> 7), t | 61)) & MASK32)) & MASK32
	return (t ^ (t >> 14)) & MASK32

## Uniform integer in [lo, hi] inclusive, without modulo bias.
func range_int(lo: int, hi: int) -> int:
	assert(hi >= lo, "range_int: hi < lo")
	var span := hi - lo + 1
	var limit := (MASK32 + 1) - ((MASK32 + 1) % span)
	var v := next_u32()
	while v >= limit:
		v = next_u32()
	return lo + (v % span)

## Uniform float in [0, 1).
func randf() -> float:
	return float(next_u32()) / 4294967296.0

## One six-sided die roll.
func roll_die() -> int:
	return range_int(1, 6)

func chance(p: float) -> bool:
	return self.randf() < p

func pick(arr: Array):
	assert(not arr.is_empty(), "pick from empty array")
	return arr[range_int(0, arr.size() - 1)]

## Index chosen with probability proportional to weights (non-negative numbers).
func weighted_index(weights: Array) -> int:
	var total := 0.0
	for w in weights:
		total += float(w)
	assert(total > 0.0, "weighted_index: total weight is 0")
	var r := self.randf() * total
	for i in weights.size():
		r -= float(weights[i])
		if r < 0.0:
			return i
	return weights.size() - 1

## Picks a key from {key: weight}. Keys are visited in sorted order so results don't depend on
## dictionary insertion order.
func weighted_key(table: Dictionary):
	var keys := table.keys()
	keys.sort()
	var weights := []
	for k in keys:
		weights.append(table[k])
	return keys[weighted_index(weights)]

## In-place Fisher–Yates shuffle.
func shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := range_int(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func get_state() -> int:
	return state

func set_state(s: int) -> void:
	state = s & MASK32
