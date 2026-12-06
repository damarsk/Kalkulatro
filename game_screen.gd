extends Control
class_name GameScreen
## Layar permainan utama versi hybrid.
##
## Semua elemen statis (panel, karakter, label, tombol, bar, boss) adalah node
## di game_screen.tscn sehingga bisa digeser/diubah di 2D Layout. Script ini
## hanya mengisi data dinamis: kartu angka, item, operator, skor, pesan.
## Logic tetap sepenuhnya di GameState + Items.

signal reroll_pressed
signal play_pressed
signal card_pressed(index: int)
signal card_right_pressed(index: int)
signal operator_pressed(op: String)
signal item_used(id: String)
signal deck_pressed
signal debuff_apply_pressed
signal debuff_cancel_pressed
signal setting_requested
signal home_requested

const CARD_SCENE := preload("res://number_card.tscn")
const PAUSE_POPUP_SCENE := preload("res://pause_popup.tscn")
const NPC_TEXTURES: Array[Texture2D] = [
	preload("res://assets/NPC.png"),
	preload("res://assets/NPC-2.png"),
]
const BOSS_I_TEXTURE := preload("res://assets/boss.png")
const BOSS_II_TEXTURE := preload("res://assets/boss-2.png")
const LAST_BOSS_TEXTURE := preload("res://assets/last_boss.png")
const BOSS_III_TINT := Color("#78e6ff")
const BOSS_IV_TINT := Color("#ffd27a")

const FONT_PIXEL := preload("res://assets/fonts/ApexMk3-Medium.otf")
const FONT_BOLD := preload("res://assets/fonts/Poppins-Bold.ttf")
const FONT_SEMI := preload("res://assets/fonts/Poppins-SemiBold.ttf")

const DARK_RED := Color("5c0000")
const INK := Color("5c0000")
const PINK := Color("c98a8a")
const WHITE := Color.WHITE

const OP_KEYS := ["÷", "−", "+", "×"]
const ROMAN := ["I", "II", "III", "IV", "V", "VI"]

const CARD_ROW_RECT := Rect2(188, 934, 641, 185)
const CARD_TOP := 969.0

var gs: GameState = null
var _view: Dictionary = {}
var _message := ""
var _paused := false
var _page := 0
var _default_character_texture: Texture2D
var _boss_i_portrait: AtlasTexture
var _boss_ii_portrait: AtlasTexture
var _last_boss_portrait: AtlasTexture

var _perm_nodes: Array[PermanentSlot] = []
var _use_nodes: Array[UseSlot] = []
var _op_nodes: Array[OperatorButton] = []
var _card_nodes: Array[NumberCard] = []

# ---------- panel skor ----------
@onready var score_value: Label = %ScoreValue
@onready var boss_pill: Label = %BossPill
@onready var boss_name: Label = %BossName
@onready var target_value: Label = %TargetValue
@onready var character: TextureRect = $Character

# ---------- panel input ----------
@onready var expression: Label = %Expression
@onready var preview_value: Label = %PreviewValue

# ---------- panel kanan ----------
@onready var coin_value: Label = %CoinValue
@onready var deck_count_label: Label = %DeckCountLabel
@onready var deck_button: Button = get_node_or_null("%DeckButton")
@onready var deck_hover: Panel = get_node_or_null("%DeckHover")
@onready var pause_button: Button = %PauseButton
@onready var pause_hover: Panel = %PauseHover
@onready var pause_glyph: Glyph = %PauseGlyph
@onready var perm_slots: Control = %PermanentSlots
@onready var use_slots: Control = %UseSlots
@onready var page_label: Label = %PageLabel
@onready var prev_page: Button = %PrevPage
@onready var next_page: Button = %NextPage
@onready var plays_value: Label = %PlaysValue
@onready var rerolls_value: Label = %RerollsValue

# ---------- aksi ----------
@onready var operators: Control = %Operators
@onready var reroll_button: TextureButton = %RerollButton
@onready var reroll_hover: Panel = %RerollHover
@onready var reroll_press: Panel = %RerollPress
@onready var reroll_dim: Panel = %RerollDim
@onready var reroll_pill: Panel = %RerollPill
@onready var reroll_label: Label = %RerollLabel
@onready var play_button: TextureButton = %PlayButton
@onready var play_hover: Panel = %PlayHover
@onready var play_press: Panel = %PlayPress
@onready var play_dim: Panel = %PlayDim
@onready var play_pill: Panel = %PlayDebuffPill
@onready var play_label: Label = %PlayDebuffLabel

# ---------- kartu & boss ----------
@onready var card_layer: Control = %CardLayer
@onready var boss_round: Label = %BossRound
@onready var enemy_pill: Label = %EnemyPill
@onready var npc_count: Label = %NpcCount
@onready var stage_pill: Label = %StagePill
@onready var stage_count: Label = %StageCount
@onready var boss_message: Label = %BossMessage

# ---------- pause ----------
@onready var pause_overlay: Control = %PauseOverlay
@onready var pause_resume: Button = get_node_or_null("%PauseResume")
@onready var pause_setting: Button = get_node_or_null("%PauseSetting")
@onready var pause_home: Button = get_node_or_null("%PauseHome")
@onready var pause_exit: Button = get_node_or_null("%PauseExit")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL

	_default_character_texture = character.texture
	_boss_i_portrait = _make_boss_portrait(BOSS_I_TEXTURE)
	_boss_ii_portrait = _make_boss_portrait(BOSS_II_TEXTURE)
	_last_boss_portrait = _make_boss_portrait(LAST_BOSS_TEXTURE)
	_apply_reference_fonts()

	for i in perm_slots.get_child_count():
		var slot := perm_slots.get_child(i) as PermanentSlot
		if slot != null:
			_perm_nodes.append(slot)
	for i in use_slots.get_child_count():
		var slot := use_slots.get_child(i) as UseSlot
		if slot != null:
			slot.use_requested.connect(_on_use_slot)
			_use_nodes.append(slot)
	for i in operators.get_child_count():
		var op := operators.get_child(i) as OperatorButton
		if op != null:
			op.setup(OP_KEYS[i], op.texture_normal)
			op.op_pressed.connect(_on_operator_clicked)
			_op_nodes.append(op)

	reroll_button.pressed.connect(_on_reroll_clicked)
	reroll_button.mouse_entered.connect(_on_reroll_hover.bind(true))
	reroll_button.mouse_exited.connect(_on_reroll_hover.bind(false))
	reroll_button.button_down.connect(_on_reroll_down.bind(true))
	reroll_button.button_up.connect(_on_reroll_down.bind(false))

	play_button.pressed.connect(_on_play_clicked)
	play_button.mouse_entered.connect(_on_play_hover.bind(true))
	play_button.mouse_exited.connect(_on_play_hover.bind(false))
	play_button.button_down.connect(_on_play_down.bind(true))
	play_button.button_up.connect(_on_play_down.bind(false))

	_ensure_deck_controls()

	if deck_button != null:
		deck_button.pressed.connect(_emit_deck_pressed)
		deck_button.mouse_entered.connect(_on_deck_hover.bind(true))
		deck_button.mouse_exited.connect(_on_deck_hover.bind(false))

	_ensure_pause_popup()
	pause_button.pressed.connect(_toggle_pause)
	pause_resume.pressed.connect(_on_resume_pressed)
	pause_setting.pressed.connect(_on_setting_pressed)
	pause_home.pressed.connect(_on_home_pressed)
	pause_exit.pressed.connect(_on_exit_pressed)

	prev_page.pressed.connect(_on_page.bind(-1))
	next_page.pressed.connect(_on_page.bind(1))

	_refresh_nodes()


func set_state(state: GameState) -> void:
	gs = state
	_refresh_nodes()


func set_view(view: Dictionary) -> void:
	_view = view
	_refresh_nodes()


## Pilih potret dan filter warna sesuai jenis stage.
func set_stage_character(kind: String, boss_class: int = 0) -> void:
	character.modulate = Color.WHITE
	if kind == "npc":
		character.texture = NPC_TEXTURES.pick_random()
	elif kind == "boss" and boss_class == 1:
		character.texture = _boss_i_portrait
	elif kind == "boss" and boss_class == 2:
		character.texture = _boss_ii_portrait
	elif kind == "boss" and boss_class == 3:
		character.texture = _boss_ii_portrait
		character.modulate = BOSS_III_TINT
	elif kind == "boss" and boss_class == 4:
		character.texture = _boss_ii_portrait
		character.modulate = BOSS_IV_TINT
	elif kind == "last":
		character.texture = _last_boss_portrait
	else:
		character.texture = _default_character_texture


func _make_boss_portrait(source: Texture2D) -> AtlasTexture:
	# Gambar boss berupa portrait panjang; ambil bagian atas berbentuk kotak
	# agar proporsinya cocok dengan frame karakter di layar game.
	var portrait := AtlasTexture.new()
	portrait.atlas = source
	var side := minf(source.get_width(), source.get_height())
	portrait.region = Rect2(0, 0, side, side)
	return portrait


func set_message(text: String) -> void:
	_message = text
	if gs != null:
		_update_boss_panel()


func refresh() -> void:
	_refresh_nodes()


func is_paused() -> bool:
	return _paused


func set_paused(value: bool) -> bool:
	_paused = value
	_clear_hover()
	_refresh_nodes()
	return _paused


# =========================================================
#  TOMBOL
# =========================================================
func _on_reroll_clicked() -> void:
	if gs == null:
		return
	if gs.debuff_active():
		debuff_cancel_pressed.emit()
	else:
		reroll_pressed.emit()


func _on_play_clicked() -> void:
	if gs == null:
		return
	if gs.debuff_active():
		debuff_apply_pressed.emit()
	else:
		play_pressed.emit()


func _emit_deck_pressed() -> void:
	if _paused or bool(_view.get("busy", false)):
		return
	deck_pressed.emit()


## Panel deck di scene bisa tersimpan ulang tanpa node tombol. Buat tombol
## transparan + lapisan hover saat runtime supaya "OPEN DECK" tetap bisa diklik.
func _ensure_deck_controls() -> void:
	if deck_count_label == null:
		return
	var holder := deck_count_label.get_parent() as Control
	if holder == null:
		return

	deck_count_label.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4
	)

	if deck_hover == null:
		deck_hover = Panel.new()
		deck_hover.name = "DeckHover"
		deck_hover.unique_name_in_owner = true
		deck_hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		deck_hover.visible = false
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.16)
		sb.set_corner_radius_all(8)
		deck_hover.add_theme_stylebox_override("panel", sb)
		holder.add_child(deck_hover)
		deck_hover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.move_child(deck_hover, 0)

	if deck_button == null:
		deck_button = Button.new()
		deck_button.name = "DeckButton"
		deck_button.unique_name_in_owner = true
		deck_button.focus_mode = Control.FOCUS_NONE
		deck_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		deck_button.flat = true
		deck_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		deck_button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		deck_button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		deck_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		holder.add_child(deck_button)
		deck_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _apply_reference_fonts() -> void:
	boss_pill.add_theme_font_override("font", FONT_PIXEL)
	boss_name.add_theme_font_override("font", FONT_PIXEL)
	boss_name.add_theme_color_override("font_color", Color("b20e11"))
	var header_sizes := {
		"RightPanel/CoinPanel/CoinLabel": 14,
		"RightPanel/ItemHeader": 16,
		"RightPanel/UseHeader": 16,
		"BossPanel/BossMessage": 14,
	}
	for path in header_sizes:
		var label := get_node_or_null(path) as Label
		if label != null:
			label.add_theme_font_size_override("font_size", header_sizes[path])


func _on_operator_clicked(op: String) -> void:
	operator_pressed.emit(op)


func _on_card_clicked(index: int) -> void:
	card_pressed.emit(index)


func _on_card_right(index: int) -> void:
	card_right_pressed.emit(index)


func _on_use_slot(id: String) -> void:
	if _can_use_items():
		item_used.emit(id)


func _on_page(delta: int) -> void:
	var groups := _consumable_groups()
	var pages := maxi(1, ceili(float(groups.size()) / 3.0))
	_page = clampi(_page + delta, 0, pages - 1)
	_refresh_nodes()


func _ensure_pause_popup() -> void:
	if pause_resume != null and pause_setting != null \
			and pause_home != null and pause_exit != null:
		return
	var panel := PAUSE_POPUP_SCENE.instantiate() as TextureRect
	if panel == null:
		return
	panel.name = "PausePanelFallback"
	pause_overlay.add_child(panel)
	for old_name in ["PauseShadow", "PauseInner", "PauseTitle", "PauseHint"]:
		var old := pause_overlay.get_node_or_null(old_name)
		if old != null:
			old.visible = false
	var existing := pause_overlay.get_node_or_null("PausePanel")
	if existing != null:
		existing.visible = false
	pause_resume = panel.get_node("%PauseResume") as Button
	pause_setting = panel.get_node("%PauseSetting") as Button
	pause_home = panel.get_node("%PauseHome") as Button
	pause_exit = panel.get_node("%PauseExit") as Button


func _toggle_pause() -> void:
	_paused = not _paused
	_clear_hover()
	_refresh_nodes()


func _on_resume_pressed() -> void:
	if _paused:
		_toggle_pause()


func _on_setting_pressed() -> void:
	setting_requested.emit()


func _on_home_pressed() -> void:
	home_requested.emit()


func _on_exit_pressed() -> void:
	get_tree().quit()


# =========================================================
#  HOVER / TEKAN
# =========================================================
func _on_reroll_hover(inside: bool) -> void:
	reroll_hover.visible = inside and not _paused


func _on_reroll_down(down: bool) -> void:
	reroll_press.visible = down and not _paused


func _on_play_hover(inside: bool) -> void:
	play_hover.visible = inside and not _paused


func _on_play_down(down: bool) -> void:
	play_press.visible = down and not _paused


func _on_deck_hover(inside: bool) -> void:
	if deck_hover != null:
		deck_hover.visible = inside and not _paused


func _clear_hover() -> void:
	reroll_hover.visible = false
	reroll_press.visible = false
	play_hover.visible = false
	play_press.visible = false
	if deck_hover != null:
		deck_hover.visible = false
	pause_hover.visible = false


# =========================================================
#  REFRESH
# =========================================================
func _refresh_nodes() -> void:
	if gs == null:
		return
	_update_score()
	_update_input()
	_update_coin()
	_update_deck_controls()
	_update_permanent_items()
	_update_use_items()
	_update_operators()
	_update_action_buttons()
	_update_cards()
	_update_boss_panel()
	pause_overlay.visible = _paused
	if _paused:
		pause_overlay.move_to_front()


func _update_score() -> void:
	score_value.text = str(gs.total_score)
	_fit_label(score_value, score_value.text, 21, 10, 190.0)

	var stage: Dictionary = _view.get("stage", {})
	var class_num := int(stage.get("class", 1))
	var kind := String(stage.get("kind", "npc"))
	var number := int(stage.get("number", 1))
	match kind:
		"npc":
			boss_pill.text = "NPC %s" % ROMAN[clampi(number - 1, 0, ROMAN.size() - 1)]
		"last":
			boss_pill.text = "LAST BOSS"
		_:
			boss_pill.text = "BOSS %s" % ROMAN[clampi(class_num - 1, 0, ROMAN.size() - 1)]
	_fit_label(boss_pill, boss_pill.text, 15, 9, 70.0)

	boss_name.text = String(_view.get("boss_name", "BOSS"))
	_fit_label(boss_name, boss_name.text, 13, 8, 168.0)

	target_value.text = str(gs.target_score)
	_fit_label(target_value, target_value.text, 24, 10, 70.0)


func _update_input() -> void:
	var text := ""
	var color := INK
	var font: Font = FONT_PIXEL
	var font_size := 27
	if gs.debuff_active():
		font = FONT_SEMI
		font_size = 24
		if gs.debuff_cards.is_empty():
			text = "Pilih angka untuk debuff %s" % gs.debuff_op
		else:
			text = "Debuff %s%s  -  tekan PAKAI" % [gs.debuff_op, gs.debuff_value()]
		color = DARK_RED
	elif gs.tokens.is_empty():
		text = "Pilih Angka"
		color = PINK
	else:
		text = gs.get_expression_text()

	expression.text = text
	expression.add_theme_font_override("font", font)
	expression.add_theme_color_override("font_color", color)
	_fit_label(expression, text, font_size, 12, 470.0)

	preview_value.text = _preview_value()
	_fit_label(preview_value, preview_value.text, 32, 12, 95.0)


func _update_coin() -> void:
	coin_value.text = str(gs.coins)
	_fit_label(coin_value, coin_value.text, 24, 14, 290.0)


func _update_deck_controls() -> void:
	deck_count_label.text = "OPEN DECK (%d)" % gs.draw_pile.size()
	var limit := deck_count_label.size.x - 6.0
	if limit <= 0.0:
		limit = 129.0
	_fit_label(deck_count_label, deck_count_label.text, 19, 10, limit)
	pause_glyph.set_kind(Glyph.Kind.PLAY if _paused else Glyph.Kind.PAUSE)


func _update_permanent_items() -> void:
	for i in _perm_nodes.size():
		var id := ""
		if i < gs.permanent_items.size():
			id = String(gs.permanent_items[i])
		_perm_nodes[i].set_item(id)


func _update_use_items() -> void:
	var groups := _consumable_groups()
	var pages := maxi(1, ceili(float(groups.size()) / 3.0))
	_page = clampi(_page, 0, pages - 1)

	page_label.text = "%d/%d" % [_page + 1, pages]
	page_label.visible = pages > 1
	prev_page.visible = pages > 1
	next_page.visible = pages > 1

	var enabled := _can_use_items()
	for slot in _use_nodes.size():
		var idx := _page * 3 + slot
		if idx < groups.size():
			_use_nodes[slot].set_item(
				String(groups[idx]["id"]), int(groups[idx]["count"]), enabled
			)
		else:
			_use_nodes[slot].set_item("", 0, false)

	plays_value.text = str(gs.plays_left)
	_fit_label(plays_value, plays_value.text, 25, 16, 400.0)
	rerolls_value.text = str(gs.rerolls_left)
	_fit_label(rerolls_value, rerolls_value.text, 25, 16, 400.0)


func _update_operators() -> void:
	var active := gs.round_active and not bool(_view.get("busy", false)) \
		and not gs.debuff_active() and not _paused
	for i in _op_nodes.size():
		var count := 0
		match OP_KEYS[i]:
			"+":
				count = gs.ops_available("+")
			"×":
				count = gs.ops_available("×")
			"−":
				count = gs.item_count("minus_op_item")
			"÷":
				count = gs.item_count("div_op_item")
		_op_nodes[i].set_state(active and count > 0, count)


func _update_action_buttons() -> void:
	var debuff := gs.debuff_active()
	reroll_pill.visible = debuff
	reroll_label.visible = debuff
	play_pill.visible = debuff
	play_label.visible = debuff

	var active := gs.round_active and not bool(_view.get("busy", false)) and not _paused
	var can_reroll: bool = active and not debuff \
		and gs.rerolls_left > 0 and not gs.draw_pile.is_empty()
	reroll_dim.visible = not debuff and not can_reroll
	play_dim.visible = not active


func _update_cards() -> void:
	var rects := _card_rects()
	while _card_nodes.size() < gs.hand.size():
		var card := CARD_SCENE.instantiate() as NumberCard
		card_layer.add_child(card)
		card.card_pressed.connect(_on_card_clicked)
		card.card_right_pressed.connect(_on_card_right)
		_card_nodes.append(card)

	var debuff := gs.debuff_active()
	for i in _card_nodes.size():
		var card := _card_nodes[i]
		if i >= gs.hand.size():
			card.visible = false
			continue
		card.visible = true
		card.setup(i, -1 if gs.boss_hide_cards else int(gs.hand[i]))
		var rect: Rect2 = rects[i]
		card.position = rect.position - card_layer.position
		card.size = rect.size
		var selected := debuff and gs.debuff_cards.has(i)
		var used := not debuff and i < gs.used.size() and gs.used[i]
		card.set_visual(selected, used)


func _update_boss_panel() -> void:
	var stage: Dictionary = _view.get("stage", {})
	var class_num := int(stage.get("class", 1))
	var kind := String(stage.get("kind", "npc"))
	var number := int(stage.get("number", 1))
	var npc_total := int(_view.get("npc_total", 3))
	var stage_total := int(_view.get("stage_total", 4))
	var enemy := String(_view.get("enemy_name", "MUSUH"))

	var roman_idx := clampi(class_num - 1, 0, ROMAN.size() - 1)
	boss_round.text = "BOSS RONDE %s" % ROMAN[roman_idx]
	_fit_label(boss_round, boss_round.text, 14, 10, 122.0)

	enemy_pill.text = enemy.to_upper()
	_fit_label(enemy_pill, enemy_pill.text, 14, 8, 66.0)

	npc_count.text = "BOSS" if kind != "npc" else "%d/%d" % [number, npc_total]
	_fit_label(npc_count, npc_count.text, 19, 8, 30.0)
	stage_pill.text = "STAGE %d" % mini(number, stage_total)
	_fit_label(stage_pill, stage_pill.text, 13, 8, 88.0)
	stage_count.text = "%d/%d" % [mini(number, stage_total), stage_total]
	_fit_label(stage_count, stage_count.text, 19, 8, 30.0)

	var body := _message
	if body == "":
		body = String(_view.get("message", ""))
	if body == "":
		body = _objective_text(stage, enemy)
	boss_message.text = body


func _fit_label(label: Label, text: String, base: int, min_size: int,
		limit: float) -> void:
	var font := label.get_theme_font("font")
	var fs := base
	while fs > min_size and font.get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs
	).x > limit:
		fs -= 1
	label.add_theme_font_size_override("font_size", fs)


# =========================================================
#  DATA TAMPILAN
# =========================================================
func _can_use_items() -> bool:
	if gs == null:
		return false
	var busy: bool = bool(_view.get("busy", false))
	return not busy and gs.round_active and not gs.debuff_active() and not _paused


func _preview_value() -> String:
	if gs.debuff_active():
		if gs.debuff_cards.is_empty():
			return "?"
		return str(gs.debuff_value())
	if gs.tokens.is_empty():
		return "0"
	var res := gs.evaluate()
	if bool(res.get("ok", false)):
		return _fmt_num(float(res.get("value", 0.0)))
	return "?"


func _fmt_num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return str(snappedf(v, 0.01))


func _objective_text(stage: Dictionary, enemy: String) -> String:
	var kind := String(stage.get("kind", "npc"))
	var target := gs.target_score
	if kind == "last":
		return "Kalahkan LAST BOSS dengan skor %d sebelum kesempatan habis!" % target
	if kind == "boss":
		return "Kalahkan boss %s dengan skor %d sebelum kesempatan habis!" % [
			enemy, target
		]
	return "Kalahkan %s dengan skor %d sebelum kesempatan habis!" % [enemy, target]


func _consumable_groups() -> Array:
	var counts := {}
	for id in gs.items:
		counts[id] = int(counts.get(id, 0)) + 1
	var out: Array = []
	for id in Items.ids():
		if counts.has(id):
			out.append({"id": String(id), "count": int(counts[id])})
			counts.erase(id)
	for id in counts.keys():
		out.append({"id": String(id), "count": int(counts[id])})
	return out


func _card_rects() -> Array:
	var n := maxi(1, gs.hand.size())
	var gap := 6.0 if n <= 5 else 8.0
	var inner := CARD_ROW_RECT.size.x - 36.0
	var cw := minf(115.0, (inner - gap * (n - 1)) / n)
	var ch := cw * 125.0 / 115.0
	var total := cw * n + gap * (n - 1)
	var start := CARD_ROW_RECT.position.x + (CARD_ROW_RECT.size.x - total) * 0.5
	var top := CARD_TOP + maxf(0.0, (115.0 - ch) * 0.5)
	var out: Array = []
	for i in n:
		out.append(Rect2(start + i * (cw + gap), top, cw, ch))
	return out
