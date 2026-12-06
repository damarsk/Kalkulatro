extends Control
class_name SubPage
## Halaman Setting / Credit / Collection.
##
## Semuanya digambar native supaya bisa diberi sifat tombol (hover, tekan,
## klik) tanpa menyentuh logic game. Latar memakai assets/Bg Home 2.png
## (pola hati tanpa kartu blur) dan panah kembali memakai assets/Arrow.png.
## Dropdown Display Mode benar-benar mengubah mode jendela lewat DisplayServer.

signal back_pressed

enum Page { SETTING, CREDIT, COLLECTION }

const BG_PATH := "res://assets/Bg Home 2.png"
const ARROW_TEXTURE := preload("res://assets/Arrow.png")
const FONT_BOLD := preload("res://assets/fonts/Poppins-Bold.ttf")
const FONT_SEMI := preload("res://assets/fonts/Poppins-SemiBold.ttf")
const FONT_REG := preload("res://assets/fonts/Poppins-Regular.ttf")

const DESIGN_W := 1600.0
const DESIGN_H := 1200.0

const RED := Color("#b20e11")
const TITLE_RED := Color("#5c0000")
const WHITE := Color("#ffffff")
const LOCKED := Color("#131a16")
const TEAL := Color("#007683")
const DIVIDER := Color("#e9c2c3")
const TRACK_REST := Color("#efd5d6")

const HEADER_RECT := Rect2(60, 65, 1480, 149)
const BACK_RECT := Rect2(96, 84, 312, 108)
const DROPDOWN_RECT := Rect2(613, 949, 449, 60)
const DROPDOWN_LIST_RECT := Rect2(613, 1017, 449, 120)
const DISPLAY_OPTIONS := ["Fullscreen", "Windowed"]
const AUDIO_BUS_NAMES := ["Master", "Sfx", "Music"]
const AUDIO_SETTINGS_PATH := "user://audio_settings.cfg"

const ROW_X := [60.0, 61.0, 60.0]
const ROW_TOPS := [352.0, 545.0, 739.0]
const ROW_HEIGHTS := [99.0, 100.0, 99.0]
const TRACK_XS := [345.0, 346.0, 345.0]
const TRACK_TOPS := [392.0, 585.0, 779.0]
const PERCENT_X := [144.0, 145.0, 144.0]
const PERCENT_BASELINES := [415.0, 608.0, 802.0]
const VOLUME_BASELINES := [420.0, 613.0, 807.0]
const TRACK_X := 345.0
const TRACK_W := 699.0
const TRACK_H := 19.0

const CARD_SIZE := Vector2(200, 199)
const CARD_X := [60.0, 286.0, 512.0]
const CARD_Y := [340.0, 575.0, 810.0]

const TITLE := {
	Page.SETTING: "Setting",
	Page.CREDIT: "Credit",
	Page.COLLECTION: "Collection",
}
const TITLE_RIGHT := {
	Page.SETTING: 1489.0,
	Page.CREDIT: 1457.0,
	Page.COLLECTION: 1484.0,
}

const CREDIT_LINES := [
	[true, "Game Designer", 361.0],
	[false, "Darrell Okttya Ramadhan", 414.0],
	[true, "Game Programmer", 518.0],
	[false, "Damar Syahada Kusuma", 572.0],
	[false, "Muhamad Faiq Muslih", 626.0],
	[true, "UI Designer", 730.0],
	[false, "Daffa Abdillah Oktara", 784.0],
	[true, "Game Artist", 888.0],
	[false, "Jamillurahman", 942.0],
	[false, "Emot aja biar simpel", 1141.0],
]

const DESC_LINES := [
	"Lorem ipsum dolor sit amet, consectetur",
	"adipiscing elit, sed do eiusmod tempor",
	"incididunt ut labore et dolore magna",
	"aliqua. Ut enim ad minim veniam, quis",
	"nostrud exercitation ullamco laboris nisi",
	"ut aliquip ex ea commodo consequat.",
	"Duis aute irure dolor in reprehenderit in",
	"voluptate velit esse cillum dolore eu",
	"fugiat nulla pariatur. Excepteur sint",
	"occaecat cupidatat non proident, sunt in",
	"culpa qui officia deserunt mollit anim id",
	"est laborum.",
]

var page: Page = Page.SETTING

var _bg: Texture2D
var _hover_id := ""
var _pressed_id := ""
var _percent := [100, 100, 100]
var _audio_settings_dirty := false
var _fullscreen := false
var _dropdown_open := false
var _windowed_size := Vector2i(1280, 960)
var _windowed_pos := Vector2i(-1, -1)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = load(BG_PATH)
	_load_audio_settings()
	queue_redraw()


func open(kind: Page) -> void:
	page = kind
	_hover_id = ""
	_pressed_id = ""
	_dropdown_open = false
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_sync_display_mode()
	grab_focus()
	queue_redraw()


func close() -> void:
	visible = false
	_hover_id = ""
	_pressed_id = ""
	_dropdown_open = false


func try_close_dropdown() -> bool:
	if not _dropdown_open:
		return false
	_dropdown_open = false
	queue_redraw()
	return true


# =========================================================
#  MASUKAN
# =========================================================
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var id := _id_at(event.position)
		if id != _hover_id:
			_hover_id = id
			queue_redraw()
		mouse_default_cursor_shape = (
			Control.CURSOR_POINTING_HAND if id != "" else Control.CURSOR_ARROW
		)
		if _pressed_id.begins_with("slider"):
			_set_slider_from_x(int(_pressed_id.substr(6)), event.position.x)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var id := _id_at(event.position)
			if _dropdown_open and id != "dropdown" and not id.begins_with("option"):
				_dropdown_open = false
				_pressed_id = ""
				queue_redraw()
				accept_event()
				return
			_pressed_id = id
			if id.begins_with("slider"):
				_set_slider_from_x(int(id.substr(6)), event.position.x)
			if id != "":
				accept_event()
				queue_redraw()
		else:
			var id := _id_at(event.position)
			var was_pressed := _pressed_id
			_pressed_id = ""
			if id != "" and id == was_pressed:
				_activate(id)
			if was_pressed.begins_with("slider"):
				_save_audio_settings()
			queue_redraw()
			accept_event()
	elif event is InputEventKey and event.pressed:
		if event.is_action_pressed("ui_cancel") and _dropdown_open:
			_dropdown_open = false
			queue_redraw()
			accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		if _hover_id != "":
			_hover_id = ""
			queue_redraw()


func _id_at(p: Vector2) -> String:
	if BACK_RECT.has_point(p):
		return "back"

	match page:
		Page.SETTING:
			if _dropdown_open:
				for i in DISPLAY_OPTIONS.size():
					if _option_rect(i).has_point(p):
						return "option%d" % i
			if DROPDOWN_RECT.has_point(p):
				return "dropdown"
			for i in 3:
				var hit := Rect2(
					TRACK_X - 8.0,
					TRACK_TOPS[i] - 14.0,
					TRACK_W + 16.0,
					TRACK_H + 28.0
				)
				if hit.has_point(p):
					return "slider%d" % i
		Page.COLLECTION:
			for r in 3:
				for c in 3:
					var rect := Rect2(
						CARD_X[c], CARD_Y[r], CARD_SIZE.x, CARD_SIZE.y
					)
					if rect.has_point(p):
						return "card%d" % (r * 3 + c)
	return ""


func _activate(id: String) -> void:
	if id == "back":
		back_pressed.emit()
	elif id == "dropdown":
		_dropdown_open = not _dropdown_open
		queue_redraw()
	elif id.begins_with("option"):
		var index := int(id.substr(6))
		_apply_display_mode(index == 0)
		_dropdown_open = false
		queue_redraw()


func _set_slider_from_x(index: int, x: float) -> void:
	if index < 0 or index > 2:
		return
	var value := clampf((x - TRACK_X) / TRACK_W, 0.0, 1.0)
	var percent := int(round(value * 100.0))
	if percent != _percent[index]:
		_percent[index] = percent
		_apply_audio_percent(index, percent)
		_audio_settings_dirty = true
		queue_redraw()


func _load_audio_settings() -> void:
	var config := ConfigFile.new()
	var loaded := config.load(AUDIO_SETTINGS_PATH) == OK
	for i in AUDIO_BUS_NAMES.size():
		var default_percent := _get_audio_bus_percent(i)
		var percent := default_percent
		if loaded:
			percent = clampi(
				int(config.get_value("audio", AUDIO_BUS_NAMES[i], default_percent)),
				0,
				100
			)
		_percent[i] = percent
		_apply_audio_percent(i, percent)
	_audio_settings_dirty = false


func _get_audio_bus_percent(index: int) -> int:
	var bus_index := AudioServer.get_bus_index(AUDIO_BUS_NAMES[index])
	if bus_index < 0:
		return 100
	if AudioServer.is_bus_mute(bus_index):
		return 0
	var linear := db_to_linear(AudioServer.get_bus_volume_db(bus_index))
	return clampi(int(round(linear * 100.0)), 0, 100)


func _apply_audio_percent(index: int, percent: int) -> void:
	var bus_index := AudioServer.get_bus_index(AUDIO_BUS_NAMES[index])
	if bus_index < 0:
		return
	if percent <= 0:
		AudioServer.set_bus_mute(bus_index, true)
		return
	AudioServer.set_bus_mute(bus_index, false)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(float(percent) / 100.0))


func _save_audio_settings() -> void:
	if not _audio_settings_dirty:
		return
	var config := ConfigFile.new()
	for i in AUDIO_BUS_NAMES.size():
		config.set_value("audio", AUDIO_BUS_NAMES[i], _percent[i])
	var error := config.save(AUDIO_SETTINGS_PATH)
	if error != OK:
		push_warning("Pengaturan volume tidak bisa disimpan: %s" % error_string(error))
	else:
		_audio_settings_dirty = false


# =========================================================
#  GAMBAR
# =========================================================
func _draw() -> void:
	if _bg != null:
		draw_texture_rect(_bg, Rect2(0, 0, DESIGN_W, DESIGN_H), false)

	match page:
		Page.SETTING:
			_draw_setting()
		Page.CREDIT:
			_draw_credit()
		Page.COLLECTION:
			_draw_collection()

	_draw_header()
	_draw_back()


func _draw_header() -> void:
	_round_rect(HEADER_RECT, 24.0, WHITE)
	_dashed_rounded_rect(HEADER_RECT.grow(-2.5), 21.5, 5.0, 14.0, 16.0, RED)

	var right: float = TITLE_RIGHT[page]
	_string(
		FONT_BOLD,
		TITLE[page],
		Vector2(60.0, 162.0),
		64,
		TITLE_RED,
		HORIZONTAL_ALIGNMENT_RIGHT,
		right - 60.0
	)


func _draw_back() -> void:
	if _hover_id == "back" or _pressed_id == "back":
		var alpha := 0.13 if _pressed_id == "back" else 0.07
		_round_rect(Rect2(102, 92, 302, 94), 18.0, Color(RED, alpha))

	var shade := Color(1, 1, 1)
	if _pressed_id == "back":
		shade = Color(0.82, 0.82, 0.82)
	draw_texture_rect(ARROW_TEXTURE, Rect2(112, 97, 75, 86), false, shade)
	_string(
		FONT_BOLD,
		"Kembali",
		Vector2(229.0, 153.0),
		36,
		RED
	)


func _draw_setting() -> void:
	var labels := ["Master", "Sfx", "Musik"]
	var label_baselines := [337.0, 530.0, 723.0]

	for i in 3:
		_round_rect(
			Rect2(ROW_X[i], ROW_TOPS[i], 1024.0, ROW_HEIGHTS[i]),
			18.0,
			WHITE
		)

		var label_x := 61.0 if i == 1 else 60.0
		_string(
			FONT_BOLD,
			labels[i],
			Vector2(label_x, label_baselines[i]),
			36,
			WHITE
		)
		_string(
			FONT_BOLD,
			"%d%%" % _percent[i],
			Vector2(PERCENT_X[i], PERCENT_BASELINES[i]),
			36,
			RED
		)

		var hovering := _hover_id == "slider%d" % i
		var pressed := _pressed_id == "slider%d" % i
		var fill_ratio: float = _percent[i] / 100.0
		var top: float = TRACK_TOPS[i]
		var track_x: float = TRACK_XS[i]
		_round_rect(
			Rect2(track_x, top, TRACK_W, TRACK_H), 9.0, TRACK_REST
		)
		var fill_w: float = TRACK_W * fill_ratio
		if fill_w > 1.0:
			var fill_color := RED
			if pressed:
				fill_color = RED.darkened(0.12)
			elif hovering:
				fill_color = RED.lightened(0.06)
			_round_rect(
				Rect2(track_x, top, maxf(fill_w, TRACK_H), TRACK_H),
				minf(fill_w * 0.5, 9.0),
				fill_color
			)

		_string(
			FONT_BOLD,
			"Volume",
			Vector2(1253.0, VOLUME_BASELINES[i]),
			36,
			WHITE
		)

	_round_rect(Rect2(60.0, 929.0, 1024.0, 100.0), 18.0, WHITE)

	_string(FONT_BOLD, "Mode", Vector2(60.0, 916.0), 36, WHITE)
	_string(FONT_BOLD, "Display mode", Vector2(118.0, 992.0), 36, RED)
	_string(
		FONT_BOLD,
		"Display mode",
		Vector2(1252.0, 995.0),
		36,
		WHITE
	)

	var pill_color := RED
	if _pressed_id == "dropdown":
		pill_color = RED.darkened(0.10)
	elif _hover_id == "dropdown":
		pill_color = RED.lightened(0.07)
	_round_rect(DROPDOWN_RECT, 18.0, pill_color)

	var mode_text := "Fullscreen" if _fullscreen else "Windowed"
	_string(
		FONT_REG,
		mode_text,
		Vector2(657.0, 992.0),
		36,
		WHITE
	)

	if _dropdown_open:
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(1022, 991),
				Vector2(1041, 991),
				Vector2(1031.5, 973),
			]),
			WHITE
		)
		_draw_dropdown_list()
	else:
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(1022, 973),
				Vector2(1041, 973),
				Vector2(1031.5, 991),
			]),
			WHITE
		)


func _draw_dropdown_list() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED
	sb.set_corner_radius_all(16)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(1, 1, 1, 0.9)
	sb.anti_aliasing = true
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 5)
	draw_style_box(sb, DROPDOWN_LIST_RECT)

	for i in DISPLAY_OPTIONS.size():
		var rect := _option_rect(i)
		var selected := (_fullscreen and i == 0) or (not _fullscreen and i == 1)
		if selected:
			_round_rect(rect, 12.0, Color(1, 1, 1, 0.10))
		if _hover_id == "option%d" % i:
			_round_rect(rect, 12.0, Color(1, 1, 1, 0.14))

		_string(
			FONT_REG,
			DISPLAY_OPTIONS[i],
			Vector2(660.0, rect.position.y + 40.0),
			34,
			WHITE
		)

		if selected:
			var cy := rect.position.y + rect.size.y * 0.5
			draw_line(Vector2(1022, cy), Vector2(1030, cy + 8), WHITE, 4, true)
			draw_line(Vector2(1030, cy + 8), Vector2(1046, cy - 8), WHITE, 4, true)


func _option_rect(index: int) -> Rect2:
	return Rect2(619, 1023 + 52 * index, 437, 52)


func _sync_display_mode() -> void:
	var mode := DisplayServer.window_get_mode()
	_fullscreen = (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)
	# Jangan simpan ukuran window saat maximized: kalau disimpan, tombol
	# "Windowed" akan mengembalikan window selebar layar, bukan window 4:3.
	if not _fullscreen and mode != DisplayServer.WINDOW_MODE_MAXIMIZED:
		_windowed_size = DisplayServer.window_get_size()
		_windowed_pos = DisplayServer.window_get_position()


func _apply_display_mode(want_fullscreen: bool) -> void:
	var mode := DisplayServer.window_get_mode()
	var currently_fullscreen := (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)
	var currently_maximized := mode == DisplayServer.WINDOW_MODE_MAXIMIZED
	if want_fullscreen == currently_fullscreen \
			and not (not want_fullscreen and currently_maximized):
		_fullscreen = want_fullscreen
		return

	_fullscreen = want_fullscreen
	if want_fullscreen:
		# Dari maximized, pertahankan ukuran windowed terakhir (4:3) supaya
		# saat kembali ke Windowed layarnya tidak ikut selebar monitor.
		if not currently_maximized:
			_windowed_size = DisplayServer.window_get_size()
			_windowed_pos = DisplayServer.window_get_position()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		# Tunggu window manager selesai keluar dari fullscreen/maximized
		# sebelum mengatur posisi, kalau tidak ukurannya bisa terpotong.
		_restore_windowed_geometry.call_deferred()


func _restore_windowed_geometry() -> void:
	# Ukuran window dipulihkan sendiri oleh window manager / Godot. Jangan
	# memanggil window_set_size di sini: kalau dilakukan saat transisi dari
	# fullscreen, ukurannya bisa terpotong oleh window manager.
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var target_pos := _windowed_pos
	if target_pos.x < 0 or target_pos.y < 0:
		var window_size := _windowed_size
		if window_size.x <= 0 or window_size.y <= 0:
			window_size = DisplayServer.window_get_size()
		var screen := DisplayServer.window_get_current_screen()
		var screen_pos := DisplayServer.screen_get_position(screen)
		var screen_size := DisplayServer.screen_get_size(screen)
		target_pos = screen_pos + Vector2i((screen_size - window_size) / 2.0)
	DisplayServer.window_set_position(target_pos)


func _draw_credit() -> void:
	for line in CREDIT_LINES:
		var heading: bool = line[0]
		var text: String = line[1]
		var baseline: float = line[2]
		_string(
			FONT_BOLD if heading else FONT_REG,
			text,
			Vector2(0.0, baseline),
			36,
			WHITE,
			HORIZONTAL_ALIGNMENT_CENTER,
			DESIGN_W
		)


func _draw_collection() -> void:
	_string(FONT_BOLD, "Koleksi", Vector2(59.0, 290.0), 36, WHITE)

	draw_rect(
		Rect2(903.0, 285.0, 1.0, 1131.0 - 285.0), DIVIDER
	)

	for r in 3:
		for c in 3:
			var idx := r * 3 + c
			var rect := Rect2(CARD_X[c], CARD_Y[r], CARD_SIZE.x, CARD_SIZE.y)
			var hovering := _hover_id == "card%d" % idx
			var pressed := _pressed_id == "card%d" % idx

			if hovering:
				_round_rect(rect.grow(5.0), 29.0, Color(1, 1, 1, 0.10))
			var color := WHITE if idx <= 3 else LOCKED
			if idx > 3 and pressed:
				color = LOCKED.lightened(0.16)
			elif idx > 3 and hovering:
				color = LOCKED.lightened(0.10)
			_round_rect(rect, 24.0, color)

			if idx > 3:
				_draw_lock(CARD_X[c] + CARD_SIZE.x * 0.5, CARD_Y[r])

	_round_rect(Rect2(1038, 277, 499, 850), 10.0, RED)
	_round_rect(Rect2(1188, 318, 199, 199), 22.0, WHITE)

	_string(
		FONT_SEMI,
		"ODD",
		Vector2(1188.0, 579.0),
		36,
		WHITE,
		HORIZONTAL_ALIGNMENT_CENTER,
		199.0
	)
	_string(
		FONT_BOLD,
		"Deskripsi Item",
		Vector2(1067.0, 673.0),
		24,
		WHITE
	)
	for i in DESC_LINES.size():
		_string(
			FONT_REG,
			DESC_LINES[i],
			Vector2(1067.0, 724.0 + 30.0 * i),
			20,
			WHITE
		)


func _draw_lock(cx: float, card_top: float) -> void:
	draw_arc(
		Vector2(cx, card_top + 77.0),
		25.0,
		PI,
		TAU,
		48,
		TEAL,
		10.0,
		true
	)
	_round_rect(
		Rect2(cx - 50.0, card_top + 81.0, 100.0, 86.0),
		12.0,
		TEAL
	)


# =========================================================
#  ALAT GAMBAR
# =========================================================
func _string(
	font: Font,
	text: String,
	pos: Vector2,
	font_size: int,
	color: Color,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	width: float = -1.0
) -> void:
	draw_string(font, pos, text, align, width, font_size, color)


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
