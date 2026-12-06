extends Control
class_name GuideScreen
## Layar GUIDE yang dibuka dari tombol GUIDE di menu awal.
##
## Semua panel, tab, kartu, dan teks adalah node di guide_screen.tscn sehingga
## posisi/ukurannya bisa diubah langsung lewat 2D Layout. Script ini hanya
## menangani perpindahan tab dan tombol Kembali.

signal back_pressed

const RED := Color("b20e11")
const WHITE := Color.WHITE

@onready var tabs: Array[Button] = [
	$Tabs/TabBilangan,
	$Tabs/TabFungsi,
	$Tabs/TabResolve,
	$Tabs/TabShop,
	$Tabs/TabRonde,
]
@onready var pages: Array[Control] = [
	$Pages/PageBilangan,
	$Pages/PageFungsi,
	$Pages/PageResolve,
	$Pages/PageShop,
	$Pages/PageRonde,
]
@onready var back_button: Button = $Header/BackButton

var current_tab := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in tabs.size():
		tabs[i].pressed.connect(_select_tab.bind(i))
	back_button.pressed.connect(_on_back)
	_select_tab(0)


func _on_back() -> void:
	back_pressed.emit()


## Kembali ke tab pertama tiap kali guide dibuka dari menu.
func reset_tab() -> void:
	_select_tab(0)


func _select_tab(index: int) -> void:
	current_tab = clampi(index, 0, tabs.size() - 1)
	for i in tabs.size():
		var active := i == current_tab
		pages[i].visible = active
		_style_tab(tabs[i], active)


func _style_tab(btn: Button, active: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = RED if active else WHITE
	normal.set_corner_radius_all(12)
	normal.anti_aliasing = true

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = RED.lightened(0.08) if active else Color(0.95, 0.93, 0.93)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = RED.darkened(0.10) if active else Color(0.88, 0.84, 0.84)

	for state in ["normal", "hover", "pressed", "focus"]:
		var sb: StyleBoxFlat = normal
		if state == "hover":
			sb = hover
		elif state == "pressed":
			sb = pressed
		btn.add_theme_stylebox_override(state, sb)

	var col := WHITE if active else RED
	btn.add_theme_color_override("font_color", col)
	btn.add_theme_color_override("font_hover_color", col)
	btn.add_theme_color_override("font_pressed_color", col)
	btn.add_theme_color_override("font_focus_color", col)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		back_pressed.emit()
		get_viewport().set_input_as_handled()
