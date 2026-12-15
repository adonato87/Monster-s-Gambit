## Base class for unit tests. Any method named `test_*` is run by tests/run_tests.gd.
## Kept dependency-free on purpose (no GUT) so tests run with a stock headless Godot.
class_name TestCase
extends RefCounted

var failures: Array[String] = []
var assertions := 0

## Async tests (KAN-037): set `pending = true` before the first await and call done() at the end;
## the runner then waits for `finished` before moving on.
signal finished
var pending := false
var is_done := false

func done() -> void:
	is_done = true
	finished.emit()

func before_each() -> void:
	pass

func _fail(msg: String) -> void:
	failures.append(msg)

func assert_true(cond: bool, msg := "expected true") -> void:
	assertions += 1
	if not cond:
		_fail(msg)

func assert_false(cond: bool, msg := "expected false") -> void:
	assert_true(not cond, msg)

func assert_eq(actual, expected, msg := "") -> void:
	assertions += 1
	if typeof(actual) != typeof(expected) and not (_is_num(actual) and _is_num(expected)):
		_fail("%s expected %s (%s) got %s (%s)" % [msg, str(expected), type_string(typeof(expected)), str(actual), type_string(typeof(actual))])
	elif actual != expected:
		_fail("%s expected %s got %s" % [msg, str(expected), str(actual)])

func assert_ne(actual, expected, msg := "") -> void:
	assertions += 1
	if actual == expected:
		_fail("%s expected value other than %s" % [msg, str(expected)])

func assert_near(actual: float, expected: float, tol: float, msg := "") -> void:
	assertions += 1
	if absf(actual - expected) > tol:
		_fail("%s expected %f ± %f got %f" % [msg, expected, tol, actual])

func _is_num(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
