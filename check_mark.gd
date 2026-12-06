extends Control
class_name CheckMark
## Centang kecil untuk kartu terpilih/terpakai.

var mark_color := Color.WHITE


func set_mark_color(c: Color) -> void:
	mark_color = c
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var s := size.x / 24.0
	draw_circle(c, size.x * 0.5, Color(0, 0, 0, 0.45))
	draw_line(c + Vector2(-6, 0) * s, c + Vector2(-1, 6) * s, mark_color, 3.0 * s, true)
	draw_line(c + Vector2(-1, 6) * s, c + Vector2(7, -6) * s, mark_color, 3.0 * s, true)
