## Visual QA (only used by qa/qa.gd under `-- --qa`): walks the visible Control tree and reports
## layout problems. Read-only: it never changes a node.
##
## Checks: text_clipped (cut off without an intended ellipsis), outside_box (text spilling out of
## the panel/card/button it sits in), offscreen, text_overlap (text on text), text_covered (a box
## drawn on top of text), misaligned_row / misaligned_col (siblings off by 1–3 px),
## zero_size_interactive, invisible_interactive, covered_but_clickable (a button hidden under a box
## that lets the click through).
extends RefCounted

const SKIP_LAYERS := ["VFXLayer"]   # visual effects: transient by design

class Item:
	var c: Control
	var rect: Rect2      # in the window's canvas (1280x720 design space)
	var ink := Rect2()   # where text is actually drawn (text controls only)
	var key := []        # draw order: [layer, z, dfs]
	var alpha := 1.0
	var card: Node       # nearest CardView ancestor (or self)
	var modal: Node      # nearest open overlay ancestor
	var window := 0      # 0 = the game; n = an embedded popup (tooltips)
	var scrolled := false

static func check(root: Window, view: Rect2) -> Array:
	var items := []
	var dfs := [0]
	_walk(root, items, dfs, 0, 0, 1.0, null, null, 0, false)
	var out := []
	var texts := items.filter(func(i): return i.ink.has_area())
	for i in items:
		_single(i, view, out)
	_text_overlaps(texts, out)
	_text_covered(texts, items, view, out)
	_misaligned(items, out)
	_covered_buttons(items, view, out)
	return out

# ---- tree walk ------------------------------------------------------------------------------------

static func _walk(n: Node, items: Array, dfs: Array, layer: int, z: int, alpha: float, card, modal, window: int, scrolled: bool) -> void:
	if n is CanvasLayer:
		if n.name in SKIP_LAYERS or not n.visible:
			return
		layer = n.layer
	if n is Window and n != n.get_tree().root:
		if not n.visible:
			return
		window = n.get_instance_id()
	if n is CanvasItem:
		if not n.visible:
			return
		alpha *= n.modulate.a
		z = n.z_index + (z if n.z_as_relative else 0)
	if n.is_in_group("modal") and Modal._alive(n):
		modal = n
	if n is CardView:
		card = n
	if n is Control:
		dfs[0] += 1
		var it := Item.new()
		it.c = n
		it.rect = _rect(n)
		it.key = [layer, z, dfs[0]]
		it.alpha = alpha * n.self_modulate.a
		it.card = card
		it.modal = modal
		it.window = window
		it.scrolled = scrolled
		it.ink = it.rect if n is LogoView else _ink(n, it.rect)
		items.append(it)
		if n is LogoView:
			return  # its glyph layers are stacked on purpose (glow, shadow, body, light top)
		if n is ScrollContainer:
			scrolled = true
	for ch in n.get_children():
		_walk(ch, items, dfs, layer, z, alpha, card, modal, window, scrolled)

static func _rect(c: Control) -> Rect2:
	var t := c.get_global_transform()
	var r := Rect2(t.origin, c.size * t.get_scale())
	var w := c.get_window()
	if w != null and w != c.get_tree().root:
		r.position += Vector2(w.position)
	return r

static func _font(c: Control) -> Font:
	return c.get_theme_font("normal_font" if c is RichTextLabel else "font")

static func _fsize(c: Control) -> int:
	return c.get_theme_font_size("normal_font_size" if c is RichTextLabel else "font_size")

## Where the text is drawn, from the font metrics and the alignment.
static func _ink(c: Control, r: Rect2) -> Rect2:
	var sc := r.size / c.size if c.size.x > 0 and c.size.y > 0 else Vector2.ONE
	if c is Label:
		var l := c as Label
		var txt := l.text.to_upper() if l.uppercase else l.text
		if txt.strip_edges() == "" or l.visible_characters == 0:
			return Rect2()
		var f := _font(l)
		var fs := _fsize(l)
		var lh := f.get_height(fs) + l.get_theme_constant("line_spacing")
		var lines := l.get_visible_line_count()
		var w := 0.0
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			for line in txt.split("\n"):
				w = maxf(w, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
			w = minf(w, l.size.x) if l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING else w
		else:
			w = minf(l.size.x, f.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, fs).x)
		var h := lines * lh
		var band := _band(f, fs, lh)
		var x := 0.0
		match l.horizontal_alignment:
			HORIZONTAL_ALIGNMENT_CENTER: x = (l.size.x - w) / 2.0
			HORIZONTAL_ALIGNMENT_RIGHT: x = l.size.x - w
		var y := 0.0
		match l.vertical_alignment:
			VERTICAL_ALIGNMENT_CENTER: y = (l.size.y - h) / 2.0
			VERTICAL_ALIGNMENT_BOTTOM: y = l.size.y - h
		return Rect2(r.position + Vector2(x, y + band) * sc, Vector2(w, maxf(1.0, h - 2.0 * band)) * sc)
	if c is Button:
		var b := c as Button
		if b.text.strip_edges() == "":
			return Rect2()
		var f := _font(b)
		var w := f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _fsize(b)).x
		var h := f.get_height(_fsize(b))
		w = minf(w, b.size.x)
		var band := _band(f, _fsize(b), h)
		return Rect2(r.position + Vector2((b.size.x - w) / 2.0, (b.size.y - h) / 2.0 + band) * sc, Vector2(w, h - 2.0 * band) * sc)
	if c is RichTextLabel:
		var t := c as RichTextLabel
		if t.get_parsed_text().strip_edges() == "":
			return Rect2()
		var h := minf(t.size.y, t.get_content_height())
		var w := minf(t.size.x, t.get_content_width())
		return Rect2(r.position, Vector2(w, h) * sc)
	return Rect2()

## How much of a line box, top and bottom, is empty space rather than glyphs (the letters fill
## roughly 0.8 of the font size, centred in the line).
static func _band(f: Font, fs: int, lh: float) -> float:
	return maxf(0.0, (lh - fs * 0.8) / 2.0)

# ---- per-control checks ---------------------------------------------------------------------------

static func _single(i: Item, view: Rect2, out: Array) -> void:
	var c := i.c
	var interactive: bool = (c is BaseButton and not c.disabled) or (c is CardView and c.clicked.get_connections().size() > 0)
	if i.alpha < 0.05:
		if interactive and c.mouse_filter == Control.MOUSE_FILTER_STOP:
			out.append(_f("invisible_interactive", i, null, "alpha %.2f" % i.alpha))
		return
	if interactive and (i.rect.size.x < 2 or i.rect.size.y < 2):
		out.append(_f("zero_size_interactive", i, null, "size %s" % i.rect.size))
	# text cut off
	if c is Label:
		var l := c as Label
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.max_lines_visible < 0 and l.get_line_count() > l.get_visible_line_count():
			out.append(_f("text_clipped", i, null, "%d of %d lines visible" % [l.get_visible_line_count(), l.get_line_count()]))
		elif l.autowrap_mode == TextServer.AUTOWRAP_OFF and (l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
			var f := _font(l)
			var txt := l.text.to_upper() if l.uppercase else l.text
			for line in txt.split("\n"):
				var w := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, _fsize(l)).x
				if w > l.size.x + 1:
					var ell := l.text_overrun_behavior in [TextServer.OVERRUN_TRIM_ELLIPSIS, TextServer.OVERRUN_TRIM_WORD_ELLIPSIS]
					if not ell:
						out.append(_f("text_clipped", i, null, "line %d px wide in %d px" % [w, l.size.x]))
					break
	elif c is Button and (c as Button).clip_text and (c as Button).text != "":
		var b := c as Button
		var sb := b.get_theme_stylebox("normal")
		var w := _font(b).get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _fsize(b)).x
		var room := b.size.x - (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT) if sb else 0.0)
		if w > room + 1 and b.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
			out.append(_f("text_clipped", i, null, "text %d px in %d px" % [w, room]))
	elif c is RichTextLabel:
		var t := c as RichTextLabel
		if not t.fit_content and not t.scroll_active and t.get_content_height() > t.size.y + 2:
			out.append(_f("text_clipped", i, null, "content %d px tall in %d px" % [t.get_content_height(), t.size.y]))
	if i.scrolled:
		return
	# text spilling out of the box it sits in
	if i.ink.has_area():
		var box := _box_of(c)
		if box != null:
			var br := _rect(box)
			if br.size.x < view.size.x * 0.9 and not br.grow(1.0).encloses(i.ink):
				var f := _f("outside_box", i, null, "box %s" % _norm(str(box.get_path())))
				f.other_rect = _r(br)
				out.append(f)
	# off screen
	var r := i.ink if i.ink.has_area() else i.rect
	if i.window == 0 and r.has_area() and _draws(c) and not view.grow(1.0).encloses(r):
		out.append(_f("offscreen", i, null, ""))

## The nearest ancestor that visibly frames `c` (panel, card, button, filled rect).
static func _box_of(c: Control) -> Control:
	var p := c.get_parent()
	while p is Control:
		if _framed(p):
			return p
		p = p.get_parent()
	return null

static func _framed(c: Control) -> bool:
	if c is CardView or c is Button:
		return true
	if c is PanelContainer or c is Panel:
		var sb := c.get_theme_stylebox("panel")
		return sb != null and not (sb is StyleBoxEmpty)
	if c is ColorRect:
		return (c as ColorRect).color.a > 0.3
	if c is NinePatchRect:
		return true
	return false

static func _draws(c: Control) -> bool:
	return c is Label or c is Button or c is RichTextLabel or c is CardView or c is PanelContainer \
		or c is Panel or (c is TextureRect and c.texture != null) or c is NinePatchRect

static func _opaque(i: Item, view: Rect2) -> bool:
	var c := i.c
	if i.alpha < 0.5 or i.rect.size.x >= view.size.x * 0.9:
		return false  # backgrounds and modal shades are meant to sit behind / over everything
	if c is PanelContainer or c is Panel:
		var sb := c.get_theme_stylebox("panel")
		if sb is StyleBoxFlat and (not sb.draw_center or sb.bg_color.a < 0.3):
			return false  # a frame: draws only a border around what's inside it
	return _framed(c) or (c is TextureRect and c.texture != null)

# ---- pair checks ----------------------------------------------------------------------------------

static func _related(a: Item, b: Item) -> bool:
	return a.c.is_ancestor_of(b.c) or b.c.is_ancestor_of(a.c) or a.c == b.c

static func _separate_cards(a: Item, b: Item) -> bool:
	return a.card != null and b.card != null and a.card != b.card  # cards in a hand/row may stack

static func _text_overlaps(texts: Array, out: Array) -> void:
	for x in texts.size():
		for y in range(x + 1, texts.size()):
			var a: Item = texts[x]
			var b: Item = texts[y]
			if a.window != b.window or a.scrolled or b.scrolled or a.alpha < 0.05 or b.alpha < 0.05:
				continue
			if _related(a, b) or _separate_cards(a, b) or a.modal != b.modal:
				continue
			var inter := a.ink.intersection(b.ink)
			if inter.size.x > 2 and inter.size.y > 2:
				out.append(_f("text_overlap", a, b, "%dx%d px" % [inter.size.x, inter.size.y]))

static func _text_covered(texts: Array, items: Array, view: Rect2, out: Array) -> void:
	for t: Item in texts:
		if t.alpha < 0.05 or t.scrolled:
			continue
		for b: Item in items:
			if b.window != t.window or not _opaque(b, view) or _related(t, b) or _separate_cards(t, b):
				continue
			if b.modal != t.modal or b.key < t.key:
				continue  # drawn before the text (behind it), or an overlay on purpose
			var inter := t.ink.intersection(b.rect)
			if inter.size.x > 3 and inter.size.y > 3 and inter.get_area() > t.ink.get_area() * 0.1:
				out.append(_f("text_covered", t, b, "%dx%d px" % [inter.size.x, inter.size.y]))

static func _misaligned(items: Array, out: Array) -> void:
	var by_parent := {}
	for i: Item in items:
		var p := i.c.get_parent()
		if p is Container or not (p is Control) or i.alpha < 0.05 or not i.rect.has_area() or i.scrolled:
			continue
		if not by_parent.has(p):
			by_parent[p] = []
		by_parent[p].append(i)
	for p in by_parent:
		var kids: Array = by_parent[p]
		for x in kids.size():
			for y in range(x + 1, kids.size()):
				var a: Item = kids[x]
				var b: Item = kids[y]
				if a.c.get_class() != b.c.get_class() or a.c.get_script() != b.c.get_script():
					continue
				if str(a.c.get_parent().get_script().resource_path if a.c.get_parent().get_script() else "").ends_with("map_screen.gd"):
					continue  # the map is an organic graph: its nodes are offset on purpose
				var dy := absf(a.rect.position.y - b.rect.position.y)
				var dx := absf(a.rect.position.x - b.rect.position.x)
				var side_by_side := a.rect.end.x <= b.rect.position.x or b.rect.end.x <= a.rect.position.x
				var stacked := a.rect.end.y <= b.rect.position.y or b.rect.end.y <= a.rect.position.y
				if side_by_side and dy >= 1.0 and dy <= 3.0 and absf(a.rect.size.y - b.rect.size.y) < 1.0:
					out.append(_f("misaligned_row", a, b, "tops %d px apart" % dy))
				elif stacked and dx >= 1.0 and dx <= 3.0 and absf(a.rect.size.x - b.rect.size.x) < 1.0:
					out.append(_f("misaligned_col", a, b, "lefts %d px apart" % dx))

static func _covered_buttons(items: Array, view: Rect2, out: Array) -> void:
	for btn: Item in items:
		var c := btn.c
		var clickable: bool = (c is BaseButton and not c.disabled) or (c is CardView and c.clicked.get_connections().size() > 0)
		if not clickable or btn.alpha < 0.05 or btn.scrolled:
			continue
		var p := btn.rect.get_center()
		for o: Item in items:
			if o.window != btn.window or o.key < btn.key or _related(btn, o) or not _opaque(o, view):
				continue
			if o.modal != btn.modal or _separate_cards(btn, o):
				continue
			if o.rect.has_point(p) and o.c.mouse_filter != Control.MOUSE_FILTER_STOP:
				out.append(_f("covered_but_clickable", btn, o, ""))
				break

# ---- findings -------------------------------------------------------------------------------------

static func _r(r: Rect2) -> Array:
	return [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)]

static func _f(kind: String, a: Item, b: Item, detail: String) -> Dictionary:
	var f := {"check": kind, "path": _norm(str(a.c.get_path())), "rect": _r(a.ink if a.ink.has_area() else a.rect),
		"detail": detail, "text": _text_of(a.c)}
	if b != null:
		f.other = _norm(str(b.c.get_path()))
		f.other_rect = _r(b.ink if b.ink.has_area() else b.rect)
		f.other_text = _text_of(b.c)
	return f

static func _text_of(c: Control) -> String:
	var t := ""
	if c is Label or c is Button:
		t = c.text
	elif c is RichTextLabel:
		t = (c as RichTextLabel).get_parsed_text()
	return t.substr(0, 60).replace("\n", " / ")

## Node paths with Godot's generated names (@Label@1027) made stable across runs.
static func _norm(path: String) -> String:
	var re := RegEx.create_from_string("@([A-Za-z0-9]+)@\\d+")
	return re.sub(path, "@$1", true)
