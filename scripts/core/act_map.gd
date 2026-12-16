## Branching Act map (§8): `rows` rows of 2–4 nodes, each linked to 1–2 nodes in the next row, no
## dead ends, then a single boss node. Row 1 is a Normal fight, the row before the boss is a Rest,
## and each Act has at least one Rest and one Shop. Generated from the run Rng.
## KAN-086: no path visits two `map.no_repeat_types` (Rest, Shop) in a row.
class_name ActMap
extends RefCounted

const BOSS := "boss"

## Node: {id, row, col, type, next: [ids]}
var nodes: Array = []
var rows: Array = []  # rows[r] = [node ids]
var act := 0

func node(id: int) -> Dictionary:
	return nodes[id]

func boss_id() -> int:
	return rows[rows.size() - 1][0]

func start_ids() -> Array:
	return rows[0]

static func generate(cfg: GameConfig, rng: Rng, act_index: int) -> ActMap:
	var m := ActMap.new()
	m.act = act_index
	var row_count := cfg.num("map.rows")
	var lo := cfg.num("map.min_nodes_per_row")
	var hi := cfg.num("map.max_nodes_per_row")
	for r in row_count:
		var ids := []
		for c in rng.range_int(lo, hi):
			ids.append(m._add(r, c))
		m.rows.append(ids)
	m.rows.append([m._add(row_count, 0, BOSS)])
	for r in row_count - 1:
		m._link_rows(rng, m.rows[r], m.rows[r + 1], cfg.num("map.max_edges_per_node"))
	for id in m.rows[row_count - 1]:
		m.nodes[id].next = [m.boss_id()]
	m._assign_types(cfg, rng)
	return m

func _add(r: int, c: int, type := "") -> int:
	var id := nodes.size()
	nodes.append({"id": id, "row": r, "col": c, "type": type, "next": []})
	return id

## Non-crossing links: every lower node gets 1–2 edges and every upper node at least one.
func _link_rows(rng: Rng, a: Array, b: Array, max_edges: int) -> void:
	var n := a.size()
	var k := b.size()
	var pos := func(i: int, count: int, other: int) -> int:
		return 0 if count == 1 else roundi(float(i) * float(other - 1) / float(count - 1))
	for j in k:  # cover every upper node
		var i: int = pos.call(j, k, n)
		_connect(a[i], b[j])
	for i in n:  # every lower node has at least one edge
		if nodes[a[i]].next.is_empty():
			_connect(a[i], b[pos.call(i, n, k)])
	for i in n:  # optional extra edge to a neighbour, keeping the layout non-crossing
		var nx: Array = nodes[a[i]].next
		if nx.size() >= max_edges or not rng.chance(0.35):
			continue
		var cols := nx.map(func(id): return nodes[id].col)
		var cand := []
		if cols.min() - 1 >= 0:
			cand.append(cols.min() - 1)
		if cols.max() + 1 < k:
			cand.append(cols.max() + 1)
		if cand.is_empty():
			continue
		var j: int = rng.pick(cand)
		if not _crosses(a, i, j, b):
			_connect(a[i], b[j])

func _crosses(a: Array, i: int, j: int, b: Array) -> bool:
	for i2 in a.size():
		if i2 == i:
			continue
		for nid in nodes[a[i2]].next:
			var j2: int = nodes[nid].col
			if (i2 < i and j2 > j) or (i2 > i and j2 < j):
				return true
	return false

func _connect(from_id: int, to_id: int) -> void:
	if not nodes[from_id].next.has(to_id):
		nodes[from_id].next.append(to_id)

func _assign_types(cfg: GameConfig, rng: Rng) -> void:
	var weights: Dictionary = cfg.act(act).node_weights.duplicate()
	for k in weights.keys():
		if float(weights[k]) <= 0.0:
			weights.erase(k)
	var last := rows.size() - 2
	# The fixed rows are typed first, so the middle rows can avoid repeating them.
	for id in rows[0]:
		nodes[id].type = cfg.balance("map.first_row_type")
	for id in rows[last]:
		nodes[id].type = cfg.balance("map.pre_boss_row_type")
	for r in range(1, last):
		for id in rows[r]:
			var allowed := weights.duplicate()
			for t in _blocked_types(cfg, id):
				allowed.erase(t)
			nodes[id].type = rng.weighted_key(allowed if not allowed.is_empty() else weights)
	# Guarantee required types (Rest is already guaranteed by the pre-boss row), on a node
	# where it does not repeat a neighbour.
	for req in cfg.balance("map.required_types_per_act"):
		if count_type(req) > 0:
			continue
		var middle := []
		for r in range(1, last):
			middle.append_array(rows[r])
		var ok := middle.filter(func(id): return not _blocked_types(cfg, id).has(req))
		nodes[rng.pick(ok if not ok.is_empty() else middle)].type = req

## KAN-086: types this node may not take because a parent or child already has it.
func _blocked_types(cfg: GameConfig, id: int) -> Array:
	var no_repeat: Array = cfg.balance("map.no_repeat_types", [])
	var out := []
	for n in nodes:
		var linked: bool = n.next.has(id) or nodes[id].next.has(n.id)
		if linked and no_repeat.has(n.type) and not out.has(n.type):
			out.append(n.type)
	return out

func count_type(t: String) -> int:
	return nodes.filter(func(n): return n.type == t).size()

func to_dict() -> Dictionary:
	return {"act": act, "nodes": nodes.duplicate(true), "rows": rows.duplicate(true)}
