## KAN-154: renders the CAVALDO wordmark (LogoView) alone on a transparent PNG, for the trailer end card.
##   godot4 --path . --script tools/trailer_logo.gd -- <out.png>
extends SceneTree
var f := 0
var vp: SubViewport
func _initialize() -> void:
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.size = Vector2i(1400, 360)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var logo := LogoView.fit(1300, 330)
	logo.position = (Vector2(vp.size) - logo.size) / 2.0
	vp.add_child(logo)
func _process(_d: float) -> bool:
	f += 1
	if f == 10:
		var img := vp.get_texture().get_image()
		img.save_png(OS.get_cmdline_user_args()[0])
		print("LOGO ", img.get_size())
	return f >= 11
