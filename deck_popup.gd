extends Control
## Popup "Deck Kamu".
##
## Menampilkan semua kartu angka milik pemain beserta jumlah yang masih
## tersisa di deck. Semuanya digambar native memakai Bg Home 2.png dan
## tekstur No0.png - No9.png supaya tampilannya sama dengan referensi.
## Hanya tombol TUTUP yang berupa node Button (perlu hover/tekan).

signal closed

const BG_PATH := "res://assets/Bg Home 2.png"
const FONT_BOLD := preload("res://assets/fonts/Poppins-Bold.ttf")
const FONT_TITLE := preload("res://assets/fonts/Poppins-ExtraBold.ttf")
const DIGITS := [
	preload("res://assets/No0.png"),
	preload("res://assets/No1.png"),
	preload("res://assets/No2.png"),
	preload("res://assets/No3.png"),
	preload("res://assets/No4.png"),
	preload("res://assets/No5.png"),
	preload("res://assets/No6.png"),
	preload("res://assets/No7.png"),
	preload("res://assets/No8.png"),
	preload("res://assets/No9.png"),
]

const DESIGN_W := 1600.0
const DESIGN_H := 1200.0

## Skala popup terhadap kanvas desain. Popup digambar di tengah layar,
## di atas game yang tetap terlihat dan diredupkan.
const POPUP_SCALE := 0.72

const WHITE := Color(1, 1, 1, 1)
const CYAN := Color("#0ea2b2")
const RED := Color("#b20e11")
const RED_HOVER := Color("#c81f22")
const RED_PRESS := Color("#8f0a0c")

const BORDER_RECT := Rect2(12, 12, 1576, 1176)
const TITLE_BASELINE := 210.0
const TITLE_SIZE := 96
const BAR_RECT := Rect2(192, 262, 1216, 82)
const BAR_BASELINE := 316.0
const BAR_FONT_SIZE := 25

const GRID_X := 230.0
const CARD_W := 168.0
const CARD_H := 172.0
const CARD_GAP := 76.0
const ROW_TOPS := [372.0, 648.0]
const CARD_LABEL_SIZE := 22

const TUTUP_RECT := Rect2(630, 924, 340, 78)

var _bg: Texture2D = null
var _close_btn: Button = null

var _deck_counts: Dictionary = {}
var _pile_counts: Dictionary = {}
var _total_cards := 0
var _remaining := 0
var _discarded := 0
var _in_hand := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_bg = load(BG_PATH)
	_build_close_button()
	_layout_close_button()
	queue_redraw()


func _popup_rect() -> Rect2:
	var w := DESIGN_W * POPUP_SCALE
	var h := DESIGN_H * POPUP_SCALE
	return Rect2((DESIGN_W - w) * 0.5, (DESIGN_H - h) * 0.5, w, h)


## Dipanggil main.gd sebelum popup ditampilkan.
func show_data(
	total: Dictionary,
	pile: Dictionary,
	total_cards: int,
	remaining: int,
	discarded: int,
	in_hand: int
) -> void:
	_deck_counts = total
	_pile_counts = pile
	_total_cards = total_cards
	_remaining = remaining
	_discarded = discarded
	_in_hand = in_hand
	visible = true
	queue_redraw()


func _build_close_button() -> void:
	_close_btn = Button.new()
	_close_btn.name = "TutupButton"
	_close_btn.text = "TUTUP"
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_btn.add_theme_font_override("font", FONT_BOLD)
	_close_btn.add_theme_font_size_override("font_size", 34)
	_close_btn.add_theme_color_override("font_color", WHITE)
	_close_btn.add_theme_color_override("font_hover_color", WHITE)
	_close_btn.add_theme_color_override("font_pressed_color", WHITE)
	_close_btn.add_theme_stylebox_override("normal", _button_style(RED))
	_close_btn.add_theme_stylebox_override("hover", _button_style(RED_HOVER))
	_close_btn.add_theme_stylebox_override("pressed", _button_style(RED_PRESS))
	_close_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_close_btn.pressed.connect(_on_close_pressed)
	add_child(_close_btn)


func _layout_close_button() -> void:
	if _close_btn == null:
		return
	var origin := _popup_rect().position
	_close_btn.position = origin + TUTUP_RECT.position * POPUP_SCALE
	_close_btn.size = TUTUP_RECT.size * POPUP_SCALE
	_close_btn.add_theme_font_size_override(
		"font_size", int(round(34.0 * POPUP_SCALE))
	)


func _button_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(14)
	sb.anti_aliasing = true
	return sb


func _on_close_pressed() -> void:
	closed.emit()


# =========================================================
#  GAMBAR
# =========================================================
func _draw() -> void:
	var rect := _popup_rect()

	# Latar game tetap terlihat, hanya diredupkan (bukan pindah halaman).
	draw_rect(Rect2(0, 0, DESIGN_W, DESIGN_H), Color(0, 0, 0, 0.55))

	# Bayangan lembut supaya popup terlihat mengambang di atas game.
	_round_rect(
		Rect2(rect.position + Vector2(0, 14), rect.size),
		30.0,
		Color(0, 0, 0, 0.35)
	)

	# Semua isi popup digambar memakai koordinat desain 1600x1200, lalu
	# diskalakan ke ukuran popup di tengah layar.
	draw_set_transform(rect.position, 0.0, Vector2(POPUP_SCALE, POPUP_SCALE))
	if _bg != null:
		draw_texture_rect(_bg, Rect2(0, 0, DESIGN_W, DESIGN_H), false)

	_dashed_rounded_rect(BORDER_RECT, 28.0, 5.0, 16.0, 18.0, WHITE)
	_draw_title()
	_draw_summary()
	_draw_cards()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_title() -> void:
	draw_string(
		FONT_TITLE,
		Vector2(0, TITLE_BASELINE),
		"Deck Kamu",
		HORIZONTAL_ALIGNMENT_CENTER,
		DESIGN_W,
		TITLE_SIZE,
		WHITE
	)


func _draw_summary() -> void:
	_round_rect(BAR_RECT, 18.0, CYAN)

	var cells := 4
	var cell_w := BAR_RECT.size.x / float(cells)
	for i in range(1, cells):
		var x := BAR_RECT.position.x + cell_w * float(i)
		draw_line(
			Vector2(x, BAR_RECT.position.y + 18),
			Vector2(x, BAR_RECT.end.y - 18),
			RED,
			4.0,
			true
		)

	var texts := [
		"Total %d kartu" % _total_cards,
		"Sisa di deck: %d" % _remaining,
		"Terpakai/dibuang: %d" % _discarded,
		"Di tangan: %d" % _in_hand,
	]
	for i in cells:
		draw_string(
			FONT_BOLD,
			Vector2(BAR_RECT.position.x + cell_w * float(i), BAR_BASELINE),
			texts[i],
			HORIZONTAL_ALIGNMENT_CENTER,
			cell_w,
			BAR_FONT_SIZE,
			WHITE
		)


func _draw_cards() -> void:
	for d in 10:
		var col := d % 5
		var row := floori(float(d) / 5.0)
		var x := GRID_X + float(col) * (CARD_W + CARD_GAP)
		var y: float = ROW_TOPS[row]
		var tex: Texture2D = DIGITS[d]
		var src := Rect2(0, 0, tex.get_width(), minf(125.0, tex.get_height()))
		# Bayangan lembut di bawah kartu supaya terlihat terangkat seperti referensi.
		_round_rect(
			Rect2(x + 4, y + 8, CARD_W, CARD_H),
			16.0,
			Color(0, 0, 0, 0.22)
		)
		draw_texture_rect_region(tex, Rect2(x, y, CARD_W, CARD_H), src)

		var total := int(_deck_counts.get(d, 0))
		var pile := int(_pile_counts.get(d, 0))
		draw_string(
			FONT_BOLD,
			Vector2(x - 20, y + CARD_H + 27),
			"Punya: %d" % total,
			HORIZONTAL_ALIGNMENT_CENTER,
			CARD_W + 40,
			CARD_LABEL_SIZE,
			WHITE
		)
		draw_string(
			FONT_BOLD,
			Vector2(x - 20, y + CARD_H + 58),
			"Sisa di deck: %d" % pile,
			HORIZONTAL_ALIGNMENT_CENTER,
			CARD_W + 40,
			CARD_LABEL_SIZE,
			WHITE
		)


# =========================================================
#  BANTUAN GAMBAR
# =========================================================
func _round_rect(rect: Rect2, radius: float, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(round(radius)))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)


func _dashed_rounded_rect(
	rect: Rect2,
	radius: float,
	width: float,
	dash: float,
	gap: float,
	color: Color
) -> void:
	var pts := _rounded_rect_points(rect, radius, 14)
	if pts.size() < 2:
		return
	pts.append(pts[0])
	_dashed_polyline(pts, dash, gap, width, color)


func _rounded_rect_points(
	rect: Rect2, radius: float, corner_steps: int
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var p := rect.position
	var s := rect.size
	var r := minf(radius, minf(s.x, s.y) * 0.5)

	pts.append(Vector2(p.x + r, p.y))
	pts.append(Vector2(p.x + s.x - r, p.y))
	pts.append_array(
		_arc_points(Vector2(p.x + s.x - r, p.y + r), r, -PI * 0.5, 0.0, corner_steps)
	)
	pts.append(Vector2(p.x + s.x, p.y + s.y - r))
	pts.append_array(
		_arc_points(Vector2(p.x + s.x - r, p.y + s.y - r), r, 0.0, PI * 0.5, corner_steps)
	)
	pts.append(Vector2(p.x + r, p.y + s.y))
	pts.append_array(
		_arc_points(Vector2(p.x + r, p.y + s.y - r), r, PI * 0.5, PI, corner_steps)
	)
	pts.append(Vector2(p.x, p.y + r))
	pts.append_array(
		_arc_points(Vector2(p.x + r, p.y + r), r, PI, PI * 1.5, corner_steps)
	)
	return pts


func _arc_points(
	center: Vector2, radius: float, from_angle: float, to_angle: float, steps: int
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a := lerpf(from_angle, to_angle, t)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	return pts


func _dashed_polyline(
	pts: PackedVector2Array,
	dash: float,
	gap: float,
	width: float,
	color: Color
) -> void:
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
