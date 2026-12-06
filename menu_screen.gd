extends Control
## Layar awal KALKULATRO.
## Background memakai assets/Bg Home.png (pola hati + kartu blur + glow),
## sedangkan judul dan semua tombol dibangun native supaya bisa diklik.
##
## Tombol mengirim sinyal:
##   start_pressed -> main.gd memulai permainan
##   quit_pressed  -> main.gd keluar dari game

signal start_pressed
signal quit_pressed
signal guide_pressed
signal page_closed

const BG_PATH := "res://assets/Bg Home.png"
const TITLE_FONT := preload("res://assets/fonts/Poppins-ExtraBold.ttf")
const BODY_FONT := preload("res://assets/fonts/Poppins-Medium.ttf")
const BUTTON_FONT := preload("res://assets/fonts/ApexMk3-Medium.otf")

const RED := Color("#b20e11")
const OLIVE := Color("#b2af0e")
const CYAN := Color("#0ea2b2")
const PURPLE := Color("#94029c")

const DESIGN_W := 1600.0
const DESIGN_H := 1200.0

var modal: Control
var modal_title: Label
var pages: Array[SubPage] = []
var current_page: SubPage = null


# =========================================================
#  DASAR GAMBAR (dipakai tombol & panel)
# =========================================================
class CardControl extends Control:
	var fill_color := Color.WHITE
	var corner_radius := 0.0
	var dashed := false
	var dash_length := 19.0
	var gap_length := 20.0
	var border_width := 5.0

	func draw_card(col: Color) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(int(round(corner_radius)))
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))

		if dashed:
			var inset := border_width * 0.5
			var rect := Rect2(Vector2(inset, inset), size - Vector2(inset * 2.0, inset * 2.0))
			var pts := _rounded_rect_points(rect, maxf(corner_radius - inset, 0.0), 10)
			if pts.size() > 1:
				pts.append(pts[0])
				_dashed_polyline(pts, dash_length, gap_length, border_width, Color.WHITE)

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

	func _arc_points(center: Vector2, radius: float, from_angle: float, to_angle: float, steps: int) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(steps + 1):
			var t := float(i) / float(steps)
			var a := lerpf(from_angle, to_angle, t)
			pts.append(center + Vector2(cos(a), sin(a)) * radius)
		return pts

	func _dashed_polyline(pts: PackedVector2Array, dash: float, gap: float, width: float, color: Color) -> void:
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


# =========================================================
#  TOMBOL
# =========================================================
class MenuCardButton extends CardControl:
	signal pressed

	var label_text := ""
	var font: Font
	var font_size := 36
	var cap_ratio := 0.71
	var _hover := false
	var _held := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)

	func _on_mouse_entered() -> void:
		_hover = true
		queue_redraw()

	func _on_mouse_exited() -> void:
		_hover = false
		_held = false
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_held = true
				grab_focus()
				queue_redraw()
				accept_event()
			else:
				if _held and Rect2(Vector2.ZERO, size).has_point(event.position):
					_held = false
					queue_redraw()
					pressed.emit()
				else:
					_held = false
					queue_redraw()
				accept_event()
		elif event is InputEventKey and event.pressed:
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				pressed.emit()
				accept_event()

	func _draw() -> void:
		var col := fill_color
		if _held:
			col = col.darkened(0.14)
		elif _hover:
			col = col.lightened(0.10)
		draw_card(col)

		if font != null:
			var baseline := size.y * 0.5 + font_size * cap_ratio * 0.5 + (1.5 if size.y >= 90.0 else 0.5)
			draw_string(font, Vector2(0.0, baseline), label_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(font_size), Color.WHITE)


class DashedPanel extends CardControl:
	func _draw() -> void:
		draw_card(fill_color)


class TitleDraw extends Control:
	var font: Font
	var text := ""
	var font_size := 94
	var baseline := 250.0
	var draw_width := 1600.0

	func _draw() -> void:
		if font != null:
			draw_string(font, Vector2(0.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, draw_width, int(font_size), Color.WHITE)


# =========================================================
#  BUILD
# =========================================================
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_background()
	_add_title()
	_add_buttons()
	_build_modal()
	_build_pages()


func _add_background() -> void:
	var bg := TextureRect.new()
	bg.texture = load(BG_PATH)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)


func _add_title() -> void:
	var t := TitleDraw.new()
	t.font = TITLE_FONT
	t.text = "KALKULATRO"
	t.font_size = 94
	t.baseline = 250.5
	t.draw_width = DESIGN_W
	t.position = Vector2.ZERO
	t.size = Vector2(DESIGN_W, DESIGN_H)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)


func _add_buttons() -> void:
	var main_btn := _add_button("MAIN SEKARANG", Vector2(500, 457), Vector2(600, 150), 24.0, true, RED)
	main_btn.pressed.connect(_on_main)

	var setting_btn := _add_button("SETTING", Vector2(500, 645), Vector2(600, 149), 24.0, true, OLIVE)
	setting_btn.pressed.connect(_open_page.bind(SubPage.Page.SETTING))

	var guide_btn := _add_button("GUIDE", Vector2(488, 832), Vector2(174, 70), 6.0, false, CYAN)
	guide_btn.pressed.connect(_on_guide)

	var credit_btn := _add_button("CREDIT", Vector2(713, 832), Vector2(174, 70), 6.0, false, PURPLE)
	credit_btn.pressed.connect(_open_page.bind(SubPage.Page.CREDIT))

	var collect_btn := _add_button("COLLECT", Vector2(938, 832), Vector2(174, 70), 6.0, false, OLIVE)
	collect_btn.pressed.connect(_open_page.bind(SubPage.Page.COLLECTION))

	var quit_btn := _add_button("KELUAR", Vector2(578, 1008), Vector2(450, 99), 22.0, false, RED)
	quit_btn.pressed.connect(_on_quit)


func _add_button(text: String, pos: Vector2, sz: Vector2, radius: float, dashed: bool, color: Color) -> MenuCardButton:
	var b := MenuCardButton.new()
	b.label_text = text
	b.fill_color = color
	b.corner_radius = radius
	b.dashed = dashed
	b.font = BUTTON_FONT
	b.font_size = 36
	b.position = pos
	b.size = sz
	add_child(b)
	return b


func _build_modal() -> void:
	modal = Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	modal.visible = false
	add_child(modal)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(dim)

	var panel := DashedPanel.new()
	panel.fill_color = Color("#4a0506")
	panel.corner_radius = 24.0
	panel.dashed = true
	panel.position = Vector2(390, 340)
	panel.size = Vector2(820, 520)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	modal.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 45)
	margin.add_theme_constant_override("margin_bottom", 45)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	margin.add_child(box)

	modal_title = Label.new()
	modal_title.text = "SETTING"
	modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_title.add_theme_font_override("font", BUTTON_FONT)
	modal_title.add_theme_font_size_override("font_size", 58)
	modal_title.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(modal_title)

	var body := Label.new()
	body.text = "SEGERA HADIR"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_override("font", BUTTON_FONT)
	body.add_theme_font_size_override("font_size", 40)
	body.add_theme_color_override("font_color", Color("#ffe9a8"))
	box.add_child(body)

	var note := Label.new()
	note.text = "Fitur ini akan segera tersedia."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_override("font", BODY_FONT)
	note.add_theme_font_size_override("font_size", 28)
	note.add_theme_color_override("font_color", Color("#f2d7d7"))
	box.add_child(note)

	var back := MenuCardButton.new()
	back.label_text = "KEMBALI"
	back.fill_color = RED
	back.corner_radius = 22.0
	back.dashed = false
	back.font = BUTTON_FONT
	back.font_size = 36
	back.custom_minimum_size = Vector2(280, 80)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_close_modal)
	box.add_child(back)


func _build_pages() -> void:
	for kind in [SubPage.Page.SETTING, SubPage.Page.CREDIT, SubPage.Page.COLLECTION]:
		var p := SubPage.new()
		p.visible = false
		p.back_pressed.connect(_close_page)
		add_child(p)
		pages.append(p)


# =========================================================
#  AKSI
# =========================================================
func _on_main() -> void:
	start_pressed.emit()


func _on_quit() -> void:
	quit_pressed.emit()


func _on_guide() -> void:
	guide_pressed.emit()


func open_page(kind: SubPage.Page) -> void:
	_open_page(kind)


func _open_page(kind: SubPage.Page) -> void:
	_close_modal()
	if current_page != null:
		current_page.close()
	current_page = pages[kind]
	current_page.open(kind)
	move_child(current_page, get_child_count() - 1)


func _close_page() -> void:
	if current_page != null:
		current_page.close()
		current_page = null
	page_closed.emit()


func _open_modal(title: String) -> void:
	modal_title.text = title
	modal.visible = true


func _close_modal() -> void:
	modal.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if current_page != null:
			if not current_page.try_close_dropdown():
				_close_page()
			get_viewport().set_input_as_handled()
		elif modal.visible:
			_close_modal()
			get_viewport().set_input_as_handled()
