@tool
extends Control
class_name GuideDashedPanel
## Panel membulat dengan garis putus-putus. Posisi/ukuran tetap diatur lewat
## 2D Layout; warna, radius, dan pola garis bisa diubah dari Inspector.

@export var fill_color: Color = Color.WHITE:
	set(v):
		fill_color = v
		queue_redraw()
@export var border_color: Color = Color("b20e11"):
	set(v):
		border_color = v
		queue_redraw()
@export var dashed := true:
	set(v):
		dashed = v
		queue_redraw()
@export var corner_radius := 18:
	set(v):
		corner_radius = v
		queue_redraw()
@export var border_width := 5.0:
	set(v):
		border_width = v
		queue_redraw()
@export var dash_length := 19.0:
	set(v):
		dash_length = v
		queue_redraw()
@export var gap_length := 20.0:
	set(v):
		gap_length = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not resized.is_connected(queue_redraw):
		resized.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_color
	sb.set_corner_radius_all(corner_radius)
	sb.anti_aliasing = true
	draw_style_box(sb, Rect2(Vector2.ZERO, size))

	if border_width <= 0.0 or border_color.a <= 0.0:
		return

	if dashed:
		var inset := border_width * 0.5
		var rect := Rect2(Vector2(inset, inset), size - Vector2(inset * 2.0, inset * 2.0))
		var pts := _rounded_rect_points(rect, maxf(corner_radius - inset, 0.0), 10)
		if pts.size() > 1:
			pts.append(pts[0])
			_dashed_polyline(pts, dash_length, gap_length, border_width, border_color)
	else:
		var border := StyleBoxFlat.new()
		border.bg_color = Color(0, 0, 0, 0)
		border.border_color = border_color
		border.set_border_width_all(int(round(border_width)))
		border.set_corner_radius_all(corner_radius)
		border.anti_aliasing = true
		draw_style_box(border, Rect2(Vector2.ZERO, size))


func _rounded_rect_points(rect: Rect2, radius: float, corner_steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var p := rect.position
	var s := rect.size
	var r := minf(radius, minf(s.x, s.y) * 0.5)

	pts.append(Vector2(p.x + r, p.y))
	pts.append(Vector2(p.x + s.x - r, p.y))
	pts.append_array(_arc_points(Vector2(p.x + s.x - r, p.y + r), r, -PI * 0.5, 0.0, corner_steps))

	pts.append(Vector2(p.x + s.x, p.y + s.y - r))
	pts.append_array(_arc_points(Vector2(p.x + s.x - r, p.y + s.y - r), r, 0.0, PI * 0.5, corner_steps))

	pts.append(Vector2(p.x + r, p.y + s.y))
	pts.append_array(_arc_points(Vector2(p.x + r, p.y + s.y - r), r, PI * 0.5, PI, corner_steps))

	pts.append(Vector2(p.x, p.y + r))
	pts.append_array(_arc_points(Vector2(p.x + r, p.y + r), r, PI, PI * 1.5, corner_steps))
	return pts


func _arc_points(center: Vector2, radius: float, from_angle: float,
		to_angle: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a := lerpf(from_angle, to_angle, t)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	return pts


func _dashed_polyline(pts: PackedVector2Array, dash: float, gap: float,
		width: float, color: Color) -> void:
	var drawing := true
	var left := dash
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg := a.distance_to(b)
		if seg <= 0.0001:
			continue
		var t := 0.0
		while t < seg - 0.0001:
			var step := minf(left, seg - t)
			if drawing:
				var p1 := a.lerp(b, t / seg)
				var p2 := a.lerp(b, (t + step) / seg)
				draw_line(p1, p2, color, width, true)
			t += step
			left -= step
			if left <= 0.0001:
				drawing = not drawing
				left = dash if drawing else gap
