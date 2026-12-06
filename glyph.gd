extends Control
class_name Glyph
## Ikon play/pause/panah sederhana. Node tetap bisa digeser/di-resize di 2D Layout.

enum Kind { PLAY, PAUSE }

@export var kind: Kind = Kind.PLAY
@export var glyph_color: Color = Color.WHITE
@export var flip_h := false
@export var arrow := false


func set_kind(k: Kind) -> void:
	kind = k
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if arrow:
		var c := Vector2(w * 0.5, h * 0.5)
		var dir := 1.0 if flip_h else -1.0
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(5.0 * dir, -7.0),
			c + Vector2(5.0 * dir, 7.0),
			c + Vector2(-6.0 * dir, 0.0),
		]), glyph_color)
		return
	if kind == Kind.PLAY:
		var a := Vector2(w * 0.4043, h * 0.2642)
		var b := Vector2(w * 0.4043, h * 0.8302)
		var c := Vector2(w * 0.7872, h * 0.5472)
		if flip_h:
			a.x = w - a.x
			b.x = w - b.x
			c.x = w - c.x
		draw_colored_polygon(PackedVector2Array([a, b, c]), glyph_color)
	else:
		draw_rect(Rect2(w * 0.3529, h * 0.26, w * 0.1373, h * 0.52), glyph_color)
		draw_rect(Rect2(w * 0.6275, h * 0.26, w * 0.1373, h * 0.52), glyph_color)
