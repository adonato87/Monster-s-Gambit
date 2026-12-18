## A short burst of square pixel particles, drawn by hand so every random number comes from the
## VFX layer's own RNG (Godot's CPU particles would draw from the global random stream).
## Bounded: at most MAX particles; frees itself when the last one is gone.
class_name VFXBurst
extends Node2D

const MAX := 48

var parts := []  # [pos, vel, size, color, life, age, spin]
var gravity := 900.0
var drag := 0.0

## origin: where it bursts (in the parent's space). angle/spread in radians (0 = right, -PI/2 = up).
static func spawn(parent: Node, origin: Vector2, count: int, colors: Array, rng: RandomNumberGenerator,
		speed := Vector2(120, 320), angle := -PI / 2.0, spread := PI, size := Vector2(3, 7),
		life := Vector2(0.45, 0.8), gravity_px := 900.0) -> VFXBurst:
	var b := VFXBurst.new()
	b.gravity = gravity_px
	b.position = origin
	b.z_index = 10
	for i in mini(count, MAX):
		var a := angle + rng.randf_range(-spread / 2.0, spread / 2.0)
		var v := Vector2.RIGHT.rotated(a) * rng.randf_range(speed.x, speed.y)
		var s := roundf(rng.randf_range(size.x, size.y))
		b.parts.append([Vector2.ZERO, v, s, colors[rng.randi() % colors.size()], rng.randf_range(life.x, life.y), 0.0])
	parent.add_child(b)
	return b

func _process(delta: float) -> void:
	var alive := false
	for p in parts:
		p[5] += delta
		if p[5] < p[4]:
			alive = true
			p[1].y += gravity * delta
			p[1] *= 1.0 - minf(1.0, drag * delta)
			p[0] += p[1] * delta
	queue_redraw()
	if not alive:
		queue_free()

func _draw() -> void:
	for p in parts:
		if p[5] >= p[4]:
			continue
		var t: float = p[5] / p[4]
		var c: Color = p[3]
		c.a *= 1.0 - t * t
		var s: float = p[2]
		draw_rect(Rect2((p[0] - Vector2(s, s) / 2.0).round(), Vector2(s, s)), c)
