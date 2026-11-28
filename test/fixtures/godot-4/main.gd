extends Node2D

var t := 0.0
var player := Vector2(360, 380)


func _process(delta: float) -> void:
	t += delta
	if Input.is_key_pressed(KEY_LEFT):
		player.x -= 300.0 * delta
	if Input.is_key_pressed(KEY_RIGHT):
		player.x += 300.0 * delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(720, 420)), Color("#140e28"))
	for i in 6:
		var a := t * (1.0 + i * 0.2) + i
		var p := Vector2(360 + cos(a) * (70 + i * 30), 190 + sin(a) * (40 + i * 14))
		draw_circle(p, 9 + i * 2, Color.from_hsv(0.75 + i * 0.05, 0.6, 1.0))
	draw_rect(Rect2(player - Vector2(50, 8), Vector2(100, 16)), Color.WHITE)
