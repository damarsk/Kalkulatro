extends Control
class_name ShopScreen
## Layar SHOP yang digambar native mengikuti referensi "UI SHOP.png".
##
## Panel merah hanya menutupi sisi kiri layar; HUD permainan (koin, item,
## kesempatan main, dan panel boss) di sisi kanan tetap terlihat di belakang.
## Data kartu dikirim lewat set_model() supaya script ini murni tampilan.

signal buy_requested(index: int)
signal refresh_requested
signal next_requested
signal deck_requested

const FONT_PIXEL := preload("res://assets/fonts/ApexMk3-Medium.otf")
const FONT_BOLD := preload("res://assets/fonts/Poppins-Bold.ttf")
const FONT_SEMI := preload("res://assets/fonts/Poppins-SemiBold.ttf")
const FONT_REG := preload("res://assets/fonts/Poppins-Regular.ttf")

const CHAR_TEX := preload("res://assets/shop-keeper.png")
const COIN_TEX := preload("res://assets/Coin.png")
const PACK_TEXTURES: Array[Texture2D] = [
	preload("res://assets/bronze-pack.png"),
	preload("res://assets/silver-pack.png"),
	preload("res://assets/diamond-pack.png"),
]
const OP_TEX := {
	"+": preload("res://assets/Plus.png"),
	"×": preload("res://assets/Kali.png"),
	"÷": preload("res://assets/Bagi.png"),
	"−": preload("res://assets/Kurang.png"),
}

const RED := Color("b20e11")
const DARK_RED := Color("5c0000")
const WHITE := Color(1, 1, 1, 1)
const PURPLE := Color("94029c")
const TEAL := Color("0ea2b2")
const OLIVE := Color("b2b00e")

# --- Tata letak acuan 1600x1200 (UI SHOP.png) ---
const PANEL_RECT := Rect2(65, 57, 940, 1093)
const BANNER_RECT := Rect2(121, 115, 838, 99)
const CHAR_RECT := Rect2(121, 258, 279, 419)

const PACK_X := [489.0, 639.0, 789.0, 939.0]
const PACK_Y := 302.0
const PACK_W := 134.0
const PACK_H := 209.0

const OP_X := [489.0, 616.0, 742.0, 869.0]
const OP_Y := 607.0
const OP_W := 104.0
const OP_H := 50.0

const ITEM_X := [95.0, 276.0, 457.0, 638.0, 819.0]
const ITEM_Y := 750.0
const ITEM_W := 164.0
const ITEM_H := 265.0
const ITEM_BAR_Y := 225.0     # posisi bar harga di kartu item (dari atas kartu)
const ICON_CHIP_W := 44.0     # ukuran chip ikon item di pojok kanan atas

const REFRESH_RECT := Rect2(118, 1053, 356, 70)
const DECK_RECT := Rect2(496, 1053, 200, 70)
const LANJUT_RECT := Rect2(768, 1053, 200, 70)

const CHAR_SRC := Rect2(226, 364, 751, 1195)

var _model: Dictionary = {}
var _regions: Array[Dictionary] = []
var _hot := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	queue_redraw()


func set_model(model: Dictionary) -> void:
	_model = model
	_hot = ""
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hot != "":
		_hot = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		queue_redraw()


# =====================================================
#  INPUT
# =====================================================
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var found := _region_at(event.position)
		var new_hot := ""
		if not found.is_empty() and bool(found["enabled"]):
			new_hot = String(found["id"])
		if new_hot != _hot:
			_hot = new_hot
			queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND \
			if new_hot != "" else Control.CURSOR_ARROW
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed:
		var hit := _region_at(event.position)
		if hit.is_empty():
			return
		accept_event()
		if not bool(hit["enabled"]):
			return
		Sfx.play_click()   # region di sini digambar manual, jadi bukan BaseButton
		match String(hit["type"]):
			"buy":
				buy_requested.emit(int(hit["index"]))
			"refresh":
				refresh_requested.emit()
			"next":
				next_requested.emit()
			"deck":
				deck_requested.emit()


func _region_at(pos: Vector2) -> Dictionary:
	for r in _regions:
		if (r["rect"] as Rect2).has_point(pos):
			return r
	return {}


# =====================================================
#  GAMBAR
# =====================================================
func _draw() -> void:
	_regions.clear()
	_draw_panel()
	_draw_banner()
	_draw_character()
	_draw_packs()
	_draw_operands()
	_draw_items()
	_draw_bottom()


func _draw_panel() -> void:
	# Bayangan tipis + panel merah membulat.
	_rr(Rect2(PANEL_RECT.position + Vector2(9, 11), PANEL_RECT.size),
		Color(0, 0, 0, 0.30), 30)
	_rr(PANEL_RECT, RED, 30)


func _draw_banner() -> void:
	_rr(BANNER_RECT, WHITE, 8)
	_dash_rect(BANNER_RECT.grow(-3), DARK_RED, 4.0, 16.0, 10.0)
	draw_string(FONT_PIXEL, Vector2(BANNER_RECT.position.x, BANNER_RECT.position.y + 81),
		"SHOP", HORIZONTAL_ALIGNMENT_CENTER, BANNER_RECT.size.x, 88, RED)


func _draw_character() -> void:
	_rr(CHAR_RECT, DARK_RED, 14)
	var character_scale := CHAR_RECT.size.y / CHAR_SRC.size.y
	var dw := CHAR_SRC.size.x * character_scale
	var dest := Rect2(
		CHAR_RECT.position.x + (CHAR_RECT.size.x - dw) * 0.5,
		CHAR_RECT.position.y,
		dw,
		CHAR_RECT.size.y)
	draw_texture_rect_region(CHAR_TEX, dest, CHAR_SRC)


func _draw_packs() -> void:
	draw_string(FONT_BOLD, Vector2(486, 288), "Pack",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 34, WHITE)
	var packs: Array = _model.get("packs", [])
	for i in mini(packs.size(), PACK_X.size()):
		var p: Dictionary = packs[i]
		var rect := Rect2(PACK_X[i], PACK_Y, PACK_W, PACK_H)
		var rid := "pack:%d" % int(p.get("index", -1))
		var hovered := _hot == rid
		_rr(rect, PURPLE.lightened(0.08) if hovered else PURPLE, 14)
		var pack_texture := PACK_TEXTURES[i % PACK_TEXTURES.size()]
		draw_texture_rect(pack_texture, _fit_rect(pack_texture.get_size(), rect), false)
		var sold := bool(p.get("sold", false))
		if sold:
			_rr(rect, Color(0, 0, 0, 0.48), 14)
		elif bool(p.get("disabled", false)):
			_rr(rect, Color(0, 0, 0, 0.22), 14)
		var bar := Rect2(rect.position.x + 17, rect.position.y + 167, 100, 29)
		_draw_price_bar(bar, p, 19)
		_regions.append({
			"rect": rect,
			"type": "buy",
			"index": int(p.get("index", -1)),
			"enabled": not bool(p.get("disabled", false)),
			"id": rid,
		})


func _draw_operands() -> void:
	draw_string(FONT_BOLD, Vector2(486, 595), "Operand",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 34, WHITE)
	var ops: Array = _model.get("operands", [])
	for i in mini(ops.size(), OP_X.size()):
		var o: Dictionary = ops[i]
		var glyph := String(o.get("glyph", "+"))
		var rect := Rect2(OP_X[i], OP_Y, OP_W, OP_H)
		var rid := "op:%d" % int(o.get("index", -1))
		var hovered := _hot == rid
		if OP_TEX.has(glyph):
			draw_texture_rect(OP_TEX[glyph], rect, false)
		else:
			_rr(rect, RED, 10)
			draw_string(FONT_BOLD, Vector2(rect.position.x, rect.position.y + 38),
				glyph, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 30, WHITE)
		if hovered:
			_rr(rect, Color(1, 1, 1, 0.12), 10)
		var sold := bool(o.get("sold", false))
		if sold:
			_rr(rect, Color(0, 0, 0, 0.45), 10)
		elif bool(o.get("disabled", false)):
			_rr(rect, Color(0, 0, 0, 0.20), 10)
		var bar := Rect2(rect.position.x + 2, OP_Y + 51, OP_W - 5, 34)
		_draw_price_bar(bar, o, 17)
		_regions.append({
			"rect": Rect2(rect.position.x, rect.position.y, rect.size.x, bar.position.y + bar.size.y - rect.position.y),
			"type": "buy",
			"index": int(o.get("index", -1)),
			"enabled": not bool(o.get("disabled", false)),
			"id": rid,
		})


func _draw_items() -> void:
	draw_string(FONT_BOLD, Vector2(120, 734), "Item",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 34, WHITE)
	var items: Array = _model.get("items", [])
	for i in mini(items.size(), ITEM_X.size()):
		var it: Dictionary = items[i]
		var rect := Rect2(ITEM_X[i], ITEM_Y, ITEM_W, ITEM_H)
		var rid := "item:%d" % int(it.get("index", -1))
		var hovered := _hot == rid
		_rr(rect, TEAL.lightened(0.06) if hovered else TEAL, 16)
		if hovered:
			_rr(rect, Color(1, 1, 1, 0.08), 16)

		var tx := rect.position.x + 12
		var tw := rect.size.x - 24
		var ty := rect.position.y + 27

		# Ikon item di pojok kanan atas: judul dirapatkan supaya tidak bertabrakan.
		var icon := it.get("icon") as Texture2D
		var title_w := (tw - ICON_CHIP_W - 2.0) if icon != null else tw
		var title_lines := _wrap_lines(String(it.get("title", "")), FONT_BOLD, 16, title_w)
		for line in title_lines:
			draw_string(FONT_BOLD, Vector2(tx, ty), line,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, WHITE)
			ty += 19

		if icon != null:
			var chip := Rect2(rect.position.x + rect.size.x - 12.0 - ICON_CHIP_W,
				rect.position.y + 11.0, ICON_CHIP_W, ICON_CHIP_W)
			_rr(chip, Color(1, 1, 1, 0.16), 10)
			draw_texture_rect(icon, _fit_rect(icon.get_size(), chip.grow(-4.0)), false)

		var tag := String(it.get("tag", ""))
		if tag != "":
			draw_string(FONT_SEMI, Vector2(tx, ty + 3), tag,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.72))
			ty += 18

		var desc_lines := _wrap_lines(String(it.get("desc", "")), FONT_REG, 12, tw)
		# Deskripsi mengisi sisa ruang sampai bar harga (bukan jumlah baris tetap),
		# supaya judul yang panjang tidak menabrak harganya.
		var bar_top := rect.position.y + ITEM_BAR_Y
		var max_lines := maxi(1, int((bar_top - 6.0 - (ty + 6.0)) / 14.0))
		for li in mini(desc_lines.size(), max_lines):
			draw_string(FONT_REG, Vector2(tx, ty + 6), desc_lines[li],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.92))
			ty += 14

		var sold := bool(it.get("sold", false))
		var bar := Rect2(rect.position.x + 18, rect.position.y + ITEM_BAR_Y,
			rect.size.x - 36, 20)
		_draw_price_bar(bar, it, 14)
		if sold:
			_rr(rect, Color(0, 0, 0, 0.48), 16)
		elif bool(it.get("disabled", false)):
			_rr(rect, Color(0, 0, 0, 0.18), 16)

		_regions.append({
			"rect": rect,
			"type": "buy",
			"index": int(it.get("index", -1)),
			"enabled": not bool(it.get("disabled", false)),
			"id": rid,
		})


func _draw_bottom() -> void:
	# Ganti tawaran + harga
	var refresh_disabled := bool(_model.get("refresh_disabled", false))
	var refresh_price := int(_model.get("refresh_price", 0))
	var r_hot := _hot == "refresh" and not refresh_disabled
	_rr_bordered(REFRESH_RECT, Color("8f0a0c") if not r_hot else Color("a51215"),
		12, WHITE, 2)
	if refresh_disabled:
		_rr(REFRESH_RECT, Color(0, 0, 0, 0.35), 12)
	var txt_col := WHITE if not refresh_disabled else Color(1, 1, 1, 0.55)
	var baseline := REFRESH_RECT.position.y + 43
	draw_string(FONT_BOLD, Vector2(REFRESH_RECT.position.x + 22, baseline),
		"GANTI TAWARAN", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, txt_col)
	var group_w := 26.0 + 6.0 + FONT_BOLD.get_string_size(
		"%d koin" % refresh_price, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var gx := REFRESH_RECT.position.x + REFRESH_RECT.size.x - 22 - group_w
	draw_texture_rect(COIN_TEX, Rect2(gx, REFRESH_RECT.position.y + 22, 26, 26), false)
	draw_string(FONT_BOLD, Vector2(gx + 32, baseline),
		"%d koin" % refresh_price, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, txt_col)
	_regions.append({
		"rect": REFRESH_RECT,
		"type": "refresh",
		"index": -1,
		"enabled": not refresh_disabled,
		"id": "refresh",
	})

	# Lihat deck
	var d_hot := _hot == "deck"
	_rr_bordered(DECK_RECT, Color("8f0a0c") if not d_hot else Color("a51215"),
		12, WHITE, 2)
	draw_string(FONT_BOLD, Vector2(DECK_RECT.position.x, DECK_RECT.position.y + 45),
		"LIHAT DECK", HORIZONTAL_ALIGNMENT_CENTER, DECK_RECT.size.x, 18, WHITE)
	_regions.append({
		"rect": DECK_RECT, "type": "deck", "index": -1,
		"enabled": true, "id": "deck",
	})

	# Lanjut
	var n_hot := _hot == "next"
	_rr(LANJUT_RECT, Color(1, 1, 1, 0.94) if n_hot else WHITE, 14)
	draw_string(FONT_BOLD, Vector2(LANJUT_RECT.position.x + 22, LANJUT_RECT.position.y + 47),
		"Lanjut", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, RED)
	var arrow_tip := Vector2(LANJUT_RECT.position.x + LANJUT_RECT.size.x - 38,
		LANJUT_RECT.position.y + LANJUT_RECT.size.y * 0.5)
	var arrow_pts := PackedVector2Array([
		Vector2(arrow_tip.x - 14, arrow_tip.y - 15),
		arrow_tip,
		Vector2(arrow_tip.x - 14, arrow_tip.y + 15),
	])
	draw_polyline(arrow_pts, RED, 9.0, true)
	_regions.append({
		"rect": LANJUT_RECT, "type": "next", "index": -1,
		"enabled": true, "id": "next",
	})


# =====================================================
#  HELPER GAMBAR
# =====================================================
func _draw_price_bar(bar: Rect2, item: Dictionary, font_size: int) -> void:
	_rr(bar, WHITE, maxi(6, int(bar.size.y * 0.22)))
	var sold := bool(item.get("sold", false))
	var owned := bool(item.get("owned", false))
	var disabled := bool(item.get("disabled", false))
	var text := ""
	var col := DARK_RED
	if sold:
		text = "TERJUAL"
	elif owned:
		text = "DIMILIKI"
	else:
		text = str(int(item.get("price", 0)))
	if sold or owned:
		draw_string(FONT_BOLD,
			Vector2(bar.position.x, bar.position.y + bar.size.y * 0.72),
			text, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x,
			mini(font_size, int(bar.size.y * 0.62)), Color(0.45, 0.05, 0.05, 0.85))
		return

	if disabled:
		col = Color(0.55, 0.10, 0.10)
	var icon := clampf(bar.size.y * 0.62, 10.0, 24.0)
	var fsize := mini(font_size, int(bar.size.y * 0.66))
	var num_w := FONT_BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var total := icon + 4.0 + num_w
	var x := bar.position.x + (bar.size.x - total) * 0.5
	var iy := bar.position.y + (bar.size.y - icon) * 0.5
	draw_texture_rect(COIN_TEX, Rect2(x, iy, icon, icon), false)
	draw_string(FONT_BOLD, Vector2(x + icon + 4.0, bar.position.y + bar.size.y * 0.72),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


func _wrap_lines(text: String, font: Font, font_size: int, max_width: float) -> Array:
	var out: Array = []
	if text.strip_edges() == "":
		return out
	var words := text.split(" ", false)
	var cur := ""
	for w in words:
		var probe := w if cur == "" else cur + " " + w
		if font.get_string_size(probe, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
			cur = probe
		else:
			if cur != "":
				out.append(cur)
			cur = w
	if cur != "":
		out.append(cur)
	return out


## Skalakan gambar supaya muat (fit) di dalam kotak tanpa gepeng -
## rasio ikon item berbeda-beda (statue 291x600, shield 554x554, dst).
func _fit_rect(src: Vector2, box: Rect2) -> Rect2:
	if src.x <= 0.0 or src.y <= 0.0:
		return box
	var s := minf(box.size.x / src.x, box.size.y / src.y)
	var fitted := src * s
	return Rect2(box.position + (box.size - fitted) * 0.5, fitted)


func _rr(rect: Rect2, color: Color, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, rect)


func _rr_bordered(rect: Rect2, color: Color, radius: int,
		border: Color, border_w: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(border_w)
	draw_style_box(sb, rect)


func _dash_rect(rect: Rect2, color: Color, width: float,
		dash: float, gap: float) -> void:
	var step := dash + gap
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.position.x + rect.size.x
	var y1 := rect.position.y + rect.size.y
	var x := x0
	while x < x1:
		draw_line(Vector2(x, y0), Vector2(minf(x + dash, x1), y0), color, width)
		draw_line(Vector2(x, y1), Vector2(minf(x + dash, x1), y1), color, width)
		x += step
	var y := y0
	while y < y1:
		draw_line(Vector2(x0, y), Vector2(x0, minf(y + dash, y1)), color, width)
		draw_line(Vector2(x1, y), Vector2(x1, minf(y + dash, y1)), color, width)
		y += step
