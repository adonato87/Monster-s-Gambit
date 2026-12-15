## Overlays that sit above a screen (KAN-039): Settings, rules book, deck view, past runs, upgrade
## dialog. While one is open the screen's keyboard shortcuts stand down, and Esc closes the topmost.
class_name Modal
extends RefCounted

const GROUP := "modal"

## Marks `node` as an open overlay. `on_close` runs instead of queue_free when Esc closes it.
static func register(node: Node, on_close: Callable = Callable()) -> void:
	node.add_to_group(GROUP)
	node.set_meta("modal_close", on_close)

static func _open(tree: SceneTree) -> Array:
	return tree.get_nodes_in_group(GROUP).filter(_alive)

## Open = in the tree and neither it nor any parent is on its way out (a closed screen frees its overlays).
static func _alive(n: Node) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return false
	while n:
		if n.is_queued_for_deletion():
			return false
		n = n.get_parent()
	return true

static func any_open(tree: SceneTree) -> bool:
	return not _open(tree).is_empty()

## Closes the most recently opened overlay. False if none is open.
static func close_top(tree: SceneTree) -> bool:
	var open := _open(tree)
	if open.is_empty():
		return false
	var top: Node = open[-1]
	var cb: Callable = top.get_meta("modal_close", Callable())
	if cb.is_valid():
		cb.call()
	else:
		top.queue_free()
	return true
