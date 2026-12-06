extends TextureButton
class_name NumberCard
## Satu kartu angka di tangan. Node-nya ada di scene (bisa diatur di 2D Layout),
## isi/keadaan kartu diatur oleh GameScreen lewat set_digit() dan set_visual().

signal card_pressed(index: int)
signal card_right_pressed(index: int)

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
const SELECT_COLOR := Color(1.0, 0.88, 0.25)

@onready var hover_outline: Panel = %HoverOutline
@onready var press_panel: Panel = %PressPanel
@onready var dim_panel: Panel = %DimPanel
@onready var select_panel: Panel = %SelectPanel
@onready var select_outline: Panel = %SelectOutline
@onready var check: Control = %Check

var index := 0
var digit := 0
var _hover := false
var unknown_label: Label


func _ready() -> void:
	unknown_label = Label.new()
	unknown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	unknown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	unknown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	unknown_label.add_theme_font_size_override("font_size", 54)
	unknown_label.add_theme_color_override("font_color", Color.WHITE)
	unknown_label.text = "?"
	unknown_label.visible = false
	add_child(unknown_label)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_on_pressed)
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)


func setup(new_index: int, new_digit: int) -> void:
	index = new_index
	set_digit(new_digit)


func set_digit(new_digit: int) -> void:
	unknown_label.visible = new_digit < 0
	if new_digit < 0:
		texture_normal = null
		return
	digit = clampi(new_digit, 0, 9)
	var atlas := AtlasTexture.new()
	atlas.atlas = DIGITS[digit]
	atlas.region = Rect2(5.0 if digit == 0 else 0.0, 0.0, 115.0, 125.0)
	texture_normal = atlas


## selected = dipilih untuk debuff, used = sudah dipakai di ekspresi.
func set_visual(selected: bool, used: bool) -> void:
	select_panel.visible = selected
	select_outline.visible = selected
	dim_panel.visible = used and not selected
	check.visible = selected or used
	check.set_mark_color(SELECT_COLOR if selected else Color.WHITE)
	hover_outline.visible = _hover and not selected and not used


func _on_pressed() -> void:
	card_pressed.emit(index)


func _on_down() -> void:
	press_panel.visible = true


func _on_up() -> void:
	press_panel.visible = false


func _on_enter() -> void:
	_hover = true
	if not select_panel.visible and not dim_panel.visible:
		hover_outline.visible = true


func _on_exit() -> void:
	_hover = false
	hover_outline.visible = false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
		and event.button_index == MOUSE_BUTTON_RIGHT:
		card_right_pressed.emit(index)
		accept_event()
