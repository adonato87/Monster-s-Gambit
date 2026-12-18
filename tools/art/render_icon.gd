## KAN-115: renders the Cavaldo app icon (Assets/icon/icon.png, 512 px) in the logo's style.
## godot4 --resolution 1280x720 --path . --script tools/art/render_icon.gd
extends SceneTree

var vp: SubViewport
var frame := 0

func _initialize() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var c := Control.new()
	c.size = Vector2(512, 512)
	vp.add_child(c)
	var panel := Panel.new()
	panel.size = c.size
	panel.add_theme_stylebox_override("panel", UITheme.box(Color("221040"), LogoView.INK, 16, 92))
	c.add_child(panel)
	var inner := Control.new()  # the title screen's swirl, clipped inside the frame
	inner.position = Vector2(30, 30)
	inner.size = c.size - Vector2(60, 60)
	inner.clip_contents = true
	c.add_child(inner)
	var bg := ColorRect.new()
	bg.size = inner.size
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/swirl_background.gdshader")
	var pal := ["0c0618", "221040", "3c1a66", "7a5a1a"]
	var names := ["col_dark", "col_mid", "col_light", "col_accent"]
	for k in 4:
		m.set_shader_parameter(names[k], Color(pal[k]))
	m.set_shader_parameter("resolution", inner.size)
	m.set_shader_parameter("speed", 0.0)
	bg.material = m
	inner.add_child(bg)
	_die(c, "purple", Vector2(70, 318), -12)
	_die(c, "yellow", Vector2(292, 318), 10)
	var logo := LogoView.make(400, "C")
	logo.position = Vector2((512 - logo.size.x) / 2.0, 172 - logo.size.y / 2.0)
	c.add_child(logo)

func _die(c: Control, color: String, pos: Vector2, deg: float) -> void:
	var tr := TextureRect.new()
	tr.texture = Art.die(6, color)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.size = Vector2(150, 150)
	tr.position = pos
	tr.pivot_offset = tr.size / 2.0
	tr.rotation = deg_to_rad(deg)
	c.add_child(tr)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 12:
		var img := vp.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://Assets/icon/icon.png"))
		print("saved icon")
		return true
	return false
