## Boss shimmer (toggle "boss_shimmer"; ref: balatro_02_joker_tilt_shimmer f_01–f_02, foil and
## holo cards). Every Boss card (King of Beasts, Witch Queen, Joker) gets a holographic band that
## sweeps across it every few seconds, so the Bosses read as special wherever they appear.
## An overlay TextureRect is added inside the card's art node (it follows lift, tilt and pops);
## it uses the card texture only as a mask. The card's own texture and material are untouched.
extends Node

const TOGGLE := "boss_shimmer"
const SHADER := preload("res://vfx/shaders/foil_shimmer.gdshader")

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

static func is_boss_card(v: Node) -> bool:
	return v is CardView and v.texture != null and v.texture.resource_path.contains("/Monsters/bosses/")

## A fixed phase per Boss: combat rebuilds its cards on every refresh, and the shader runs on the
## global TIME, so the same Boss keeps sweeping smoothly instead of restarting on each click.
static func phase_for(path: String) -> float:
	return float(absi(path.hash()) % 1000) / 1000.0 * 3.4

func _on_node_added(n: Node) -> void:
	if is_boss_card(n):
		add_shimmer.call_deferred(n)  # once the card has finished building

func add_shimmer(target) -> TextureRect:
	if not VFXSettings.enabled(TOGGLE) or not is_instance_valid(target) or not is_boss_card(target):
		return null
	var art: Control = target.content()
	if art == null or art.has_node("VFXShimmer"):
		return null
	var o := TextureRect.new()
	o.name = "VFXShimmer"
	o.texture = target.texture
	o.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	o.stretch_mode = TextureRect.STRETCH_SCALE
	o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.size = art.size
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("phase", phase_for(target.texture.resource_path))
	m.set_shader_parameter("art_px", Vector2(target.texture.get_size()))
	o.material = m
	art.add_child(o)
	return o
