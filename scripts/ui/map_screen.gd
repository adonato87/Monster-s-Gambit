## Act map (KAN-020): rows bottom→top, edges, node buttons coloured by type; reachable nodes pulse.
extends Control

const TYPE_STYLE := {
	"normal": {"label": "FIGHT", "bg": "724930", "tip": "Normal fight: catch the Monsters. Reward: gold + choose a card."},
	"elite": {"label": "ELITE", "bg": "7a2a1a", "tip": "Elite fight: a face-card Monster with two traits. Reward: +15 gold, a card and a Relic."},
	"rest": {"label": "REST", "bg": "3d6b2a", "tip": "Rest: heal 30% of max health, or upgrade a card."},
	"shop": {"label": "SHOP", "bg": "3f3b93", "tip": "Shop: buy cards and Relics, heal, remove or upgrade cards."},
	"treasure": {"label": "TREASURE", "bg": "95714b", "tip": "Treasure: a Relic, gold, or a rare card."},
	"boss": {"label": "BOSS", "bg": "bf1929", "tip": "Boss fight."},
}
const AREA := Rect2(300, 30, 960, 660)

var game: Node
var run: Run
## The map this screen was built for (run.map changes when an Act ends; this screen may outlive it
## until it is freed).
var map: ActMap
var positions := {}
var buttons := {}
var _t := 0.0

func setup(game_in: Node, run_in: Run) -> void:
	game = game_in
	run = run_in
	map = run.map

func _ready() -> void:
	SidePanel.build(game, run, self)
	var header := Label.new()
	header.text = "Choose your path"
	header.add_theme_font_size_override("font_size", 30)
	header.add_theme_color_override("font_color", UITheme.TAN)
	header.position = Vector2(AREA.position.x, 4)
	add_child(header)
	_layout()
	var avail := run.available_nodes()
	var visited := _visited()
	for id in positions:
		var n: Dictionary = map.node(id)
		var st: Dictionary = TYPE_STYLE.get(n.type, TYPE_STYLE.normal)
		var b := Button.new()
		b.text = st.label
		if n.type == "boss":
			b.text = Bosses.get_def(run.cfg, Bosses.for_act(run.cfg, run.act_index)).name.to_upper()
		b.tooltip_text = st.tip
		b.custom_minimum_size = Vector2(112 if n.type != "boss" else 260, 44)
		var bg := Color(st.bg)
		var reachable := avail.has(id)
		if not reachable and not visited.has(id):
			bg = bg.darkened(0.55)
		b.add_theme_stylebox_override("normal", UITheme.box(bg, UITheme.DARK, 3, 6))
		b.add_theme_stylebox_override("hover", UITheme.box(bg.lightened(0.25), UITheme.CREAM, 3, 6))
		b.add_theme_stylebox_override("disabled", UITheme.box(bg, Color("2a1c16") if not visited.has(id) else Color("ffd35a"), 3, 6, false))
		b.add_theme_color_override("font_disabled_color", Color("a08a7a") if not visited.has(id) else Color("ffd35a"))
		b.disabled = not reachable
		b.position = positions[id] - b.custom_minimum_size / 2
		b.pressed.connect(func(): _enter(id))
		add_child(b)
		buttons[id] = b
	queue_redraw()

func _visited() -> Dictionary:
	# The path is not stored per node; the current node and everything below it on the way are
	# approximated by the current node only (enough to highlight where you are).
	var v := {}
	if run.current_node >= 0:
		v[run.current_node] = true
	return v

func _layout() -> void:
	var rows: Array = map.rows
	var n_rows := rows.size()
	for r in n_rows:
		var ids: Array = rows[r]
		var y := AREA.end.y - 30 - (AREA.size.y - 60) * float(r) / float(n_rows - 1)
		for i in ids.size():
			var x := AREA.position.x + AREA.size.x * (float(i) + 1.0) / float(ids.size() + 1)
			# small deterministic jitter so rows don't look like a grid
			var jx := float((ids[i] * 37) % 21 - 10)
			positions[ids[i]] = Vector2(x + (jx if r < n_rows - 1 else 0.0), y)

func _draw() -> void:
	if map != run.map:
		return
	for id in positions:
		for nx in map.node(id).next:
			var a: Vector2 = positions[id]
			var b: Vector2 = positions[nx]
			var col := Color("c08b4c") if (id == run.current_node) else Color(0.75, 0.6, 0.45, 0.35)
			_dashed(a, b, col, 3.0 if id == run.current_node else 2.0)
	if run.current_node >= 0 and positions.has(run.current_node):
		draw_circle(positions[run.current_node], 34, Color(1, 0.83, 0.35, 0.18))

func _dashed(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var len := a.distance_to(b)
	var dir := (b - a) / len
	var t := 22.0
	while t < len - 22.0:
		draw_line(a + dir * t, a + dir * minf(t + 8.0, len - 22.0), col, w)
		t += 14.0

func _process(delta: float) -> void:
	_t += delta
	if map != run.map:
		return
	var s := 1.0 + 0.06 * sin(_t * 5.0)
	for id in run.available_nodes():
		if buttons.has(id):
			var b: Button = buttons[id]
			b.pivot_offset = b.size / 2
			b.scale = Vector2(s, s)

func _enter(id: int) -> void:
	if run.enter_node(id) == "":
		game.audio.play("click")
		game.show_current()
