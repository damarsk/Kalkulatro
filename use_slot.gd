extends Control
class_name UseSlot
## Slot item sekali pakai (3 buah). Tampilan ada di use_slot.tscn;
## data dan status tombol PAKAI diatur GameScreen.

signal use_requested(id: String)

@onready var ready_group: Control = %ReadyGroup
@onready var use_button: Button = %UseButton
@onready var item_name: Label = %ItemName
@onready var count_label: Label = %CountLabel
@onready var item_desc: Label = %ItemDesc
@onready var empty_panel: Panel = %EmptyPanel
@onready var empty_label: Label = %EmptyLabel

var item_id := ""


func _ready() -> void:
	use_button.pressed.connect(_on_use)
	set_item("", 0, false)


func set_item(id: String, count: int, enabled: bool) -> void:
	item_id = id
	var has_item := id != ""
	ready_group.visible = has_item
	if not has_item:
		use_button.visible = false
		empty_panel.visible = true
		empty_label.visible = true
		item_name.text = ""
		item_desc.text = ""
		count_label.text = ""
		return

	empty_panel.visible = false
	empty_label.visible = false
	use_button.visible = true
	use_button.disabled = not enabled
	item_name.text = Items.item_name(id)
	count_label.text = "x%d" % count
	item_desc.text = String(Items.get_def(id).get("desc", ""))
	_fit_name()


func _fit_name() -> void:
	var font := item_name.get_theme_font("font")
	var font_size := item_name.get_theme_font_size("font_size")
	var limit := item_name.size.x
	while font_size > 7 and font.get_string_size(
		item_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x > limit:
		font_size -= 1
	item_name.add_theme_font_size_override("font_size", font_size)


func _on_use() -> void:
	if item_id != "":
		use_requested.emit(item_id)
