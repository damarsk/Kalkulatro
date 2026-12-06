extends Control
class_name PermanentSlot
## Slot item permanen (4 buah). Semua bagian tampilan adalah node di
## permanent_slot.tscn, jadi posisi/ukuran bisa diatur di 2D Layout.

const ICON_TEX := {
	"combine_card": preload("res://assets/hands.png"),
	"minus_op_item": preload("res://assets/dagger.png"),
	"div_op_item": preload("res://assets/brkn-calc.png"),
	"digit_dagger": preload("res://assets/dagger.png"),
	"iron_shield": preload("res://assets/shield.png"),
	"bitter_coffee": preload("res://assets/coffee.png"),
	"fresh_shuffle": preload("res://assets/hands.png"),
	"odd_item": preload("res://assets/voucher.png"),
	"even_item": preload("res://assets/voucher.png"),
	"prime_number_item": preload("res://assets/1up_logo.png"),
	"fibonacci_sequence_item": preload("res://assets/1up_logo.png"),
}

@onready var icon: TextureRect = %Icon
@onready var item_name: Label = %ItemName
@onready var item_desc: Label = %ItemDesc
@onready var ready_group: Control = %ReadyGroup
@onready var empty_panel: Panel = %EmptyPanel
@onready var empty_label: Label = %EmptyLabel


func _ready() -> void:
	set_item("")


func set_item(id: String) -> void:
	var has_item := id != ""
	ready_group.visible = has_item
	empty_panel.visible = not has_item
	empty_label.visible = not has_item
	if not has_item:
		icon.texture = null
		item_name.text = ""
		item_desc.text = ""
		return

	icon.texture = ICON_TEX.get(id, null)
	item_name.text = Items.item_name(id)
	item_desc.text = String(Items.get_def(id).get("desc", ""))
	_fit_name()


func _fit_name() -> void:
	var font := item_name.get_theme_font("font")
	var font_size := item_name.get_theme_font_size("font_size")
	var limit := item_name.size.x
	while font_size > 8 and font.get_string_size(
		item_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x > limit:
		font_size -= 1
	item_name.add_theme_font_size_override("font_size", font_size)
