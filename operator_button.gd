extends TextureButton
class_name OperatorButton
## Tombol operator (÷ − + ×). Posisi/ukuran/gambar diatur dari scene,
## status aktif dan jumlah item diatur oleh GameScreen.

signal op_pressed(key: String)

@onready var disabled_panel: Panel = %DisabledPanel
@onready var hover_panel: Panel = %HoverPanel
@onready var press_panel: Panel = %PressPanel
@onready var badge: Control = %Badge
@onready var badge_label: Label = %BadgeLabel

var op_key := "+"
var _hover := false
var _enabled := true


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_on_pressed)
	button_down.connect(func() -> void: press_panel.visible = true)
	button_up.connect(func() -> void: press_panel.visible = false)
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)


func setup(key: String, texture: Texture2D) -> void:
	op_key = key
	texture_normal = texture


func set_state(enabled: bool, count: int) -> void:
	_enabled = enabled
	disabled_panel.visible = not enabled
	hover_panel.visible = enabled and _hover
	badge_label.text = str(count)
	badge.visible = count >= 0


func _on_pressed() -> void:
	op_pressed.emit(op_key)


func _on_enter() -> void:
	_hover = true
	if _enabled:
		hover_panel.visible = true


func _on_exit() -> void:
	_hover = false
	hover_panel.visible = false
