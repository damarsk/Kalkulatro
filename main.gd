extends Control
## UI sementara (placeholder) dibuat lewat kode supaya langsung bisa dicoba.
## Pasang script ini di node root bertipe Control.
##
## ALUR: Menu -> [Kelas 1: NPC1, NPC2, NPC3, BOSS] -> Naik kelas -> Shop -> ...
##       -> Kelas 4 -> LAST BOSS -> Tamat. Shop muncul setelah tiap musuh (NPC maupun boss).

var gs := GameState.new()

# ===== PENGATURAN: bisa diubah di panel Inspector (klik node Control) =====
@export_group("Dasar")
@export var game_title := "BALATRO KATANYA"
@export var hand_size := 5            # jumlah kartu angka di tangan
@export var max_plays := 2            # kesempatan main dasar tiap ronde
@export var max_rerolls := 3          # kesempatan ganti angka
@export var max_digits := 1           # 2 = sampai puluhan, 3 = sampai ratusan

@export_group("Kesulitan (HP musuh)")
## Target disetel untuk dua kesempatan main dan tiga operand dasar per ekspresi.
## NPC awal masih bisa dikalahkan dengan deck dasar; kelas berikutnya menuntut
## pemakaian stok operator dan item permanen secara lebih terencana.
@export var class_boss_targets: Array[int] = [55, 88, 125, 190]
## Pengali per musuh dalam 1 kelas: NPC1, NPC2, NPC3, lalu BOSS (elemen terakhir).
## NPC1 sengaja jauh lebih ringan = pemanasan (jangan sampai pemain baru mati di stage 1),
## lalu naik terus sampai boss yang jadi "dinding" di tiap kelas.
@export var stage_multipliers: Array[float] = [0.6, 0.75, 0.88, 1.0]
@export var last_boss_target := 250
@export var target_scale := 1.0
@export var boss_names: Array[String] = ["FEMBOY AKUNTANSI", "DOM MOMMY TEACHER", "FLAT EARTHER", "RECTANGLE"]

@export_group("Hadiah & Bonus")
@export var coins_npc := 6
@export var coins_boss := 10
@export var rounds_for_bonus := 2     # tiap berapa musuh dikalahkan, dapat bonus
@export var bonus_plays := 1          # bonus kesempatan main (sekali pakai)

@export_group("Shop")
@export var shop_card_offers := 4     # jumlah mystery pack yang dijual tiap kunjungan
@export var card_price := 6           # tiap pack berisi 2 kartu acak
@export var hand_slot_price := 10
@export var reroll_price := 6
@export var shop_op_offers := 2       # jumlah operator; operand × selalu ditawarkan
@export var op_price := 5             # operator dari shop: SEKALI PAKAI
@export var max_hand_size := 8
@export var shop_item_offers := 3     # jumlah ITEM (consumable) yang dijual tiap kunjungan
@export var shop_refresh_price := 2   # harga ganti tawaran shop (refresh stok)
@export var always_offer_combine_card := true   # Combine Card selalu tersedia di shop

@export_group("Debuff Musuh (item - dan ÷)")
## Item "Operand Kurang": HP musuh - (angka yang dipilih x multiplier ini).
## contoh: HP musuh 40, pakai "-" dengan angka 4 -> HP musuh 36.
@export var sub_debuff_multiplier := 1.0
## Item "Operand Bagi": HP musuh ÷ (angka yang dipilih). contoh: HP 40 pakai "÷" angka 2 -> HP 20.

# ===== STATUS =====
var stages: Array[Dictionary] = []
var stage_index := 0
var rounds_won := 0
var busy := false          # true saat jeda (tombol main dikunci)
var round_over := false
var shop_offers: Array[Dictionary] = []

# ===== NODE UI =====
var game_ui: MarginContainer
var menu_panel: Control
var class_panel: Control
var shop_panel: Control
var end_panel: Control
var lose_panel: Control

var boss_label: Label
var score_label: Label
var target_label: Label
var expr_label: Label
var info_label: Label
var message_label: Label
var hand_box: HBoxContainer
var op_box: HBoxContainer
var op_buttons := {}
var reroll_btn: Button
var play_btn: Button
var item_box: VBoxContainer      # katalog item di sisi layar permainan

var shop_coin_label: Label
var shop_deck_label: Label
var shop_list: VBoxContainer
var shop_next_btn: Button
var shop_refresh_btn: Button

var deck_panel: Control
var deck_grid: GridContainer
var deck_info_label: Label
var deck_prev: Control         # layar yang dibuka sebelum lihat deck


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_ui()
	menu_panel = preload("res://menu_screen.tscn").instantiate()
	add_child(menu_panel)
	menu_panel.connect("start_pressed", _on_start_pressed)
	menu_panel.connect("quit_pressed", _on_quit_pressed)
	class_panel = _make_overlay("Selamat kamu telah naik kelas !!!", "LANJUT KE SHOP", _open_shop)
	end_panel = _make_overlay("SELAMAT! Last Boss kalah, kamu LULUS!", "KEMBALI KE MENU", show_menu)
	lose_panel = _make_overlay("GAME OVER", "KEMBALI KE MENU", show_menu)
	_build_shop()
	_build_deck_view()

	gs.state_changed.connect(_refresh)
	gs.round_won.connect(_on_round_won)
	gs.round_lost.connect(_on_round_lost)

	show_menu()


# Tombol Esc: kembali dari deck / shop-di-field (jalan keluar cadangan)
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if deck_panel.visible:
			_close_deck()


# =====================================================
#  DATA TAHAP (STAGE)
# =====================================================
func _build_stages() -> void:
	stages.clear()
	for c in class_boss_targets.size():
		for s in stage_multipliers.size():
			var is_boss := s == stage_multipliers.size() - 1
			stages.append({
				"class": c + 1,
				"kind": "boss" if is_boss else "npc",
				"number": s + 1,
				"target": _round_target(class_boss_targets[c] * stage_multipliers[s] * target_scale),
			})
	stages.append({
		"class": class_boss_targets.size(),
		"kind": "last",
		"number": 1,
		"target": _round_target(last_boss_target * target_scale),
	})


## Bulatkan HP ke angka yang enak dibaca, menyesuaikan besarnya angka.
func _round_target(v: float) -> int:
	var step := 1.0
	if v >= 300000.0:
		step = 10000.0
	elif v >= 30000.0:
		step = 1000.0
	elif v >= 3000.0:
		step = 100.0
	elif v >= 300.0:
		step = 50.0
	elif v >= 100.0:
		step = 10.0
	return maxi(1, int(roundf(v / step) * step))


func _stage_title() -> String:
	var s: Dictionary = stages[stage_index]
	match s["kind"]:
		"npc":
			return "Kelas %d  |  NPC %d / %d" % [s["class"], s["number"], stage_multipliers.size() - 1]
		"boss":
			var nm := "BOSS"
			if s["class"] - 1 < boss_names.size():
				nm = "BOSS: " + boss_names[s["class"] - 1]
			return "Kelas %d  |  %s" % [s["class"], nm]
		_:
			return "LAST BOSS"


# =====================================================
#  ALUR LAYAR
# =====================================================
func _hide_all() -> void:
	for p in [game_ui, menu_panel, class_panel, shop_panel, end_panel, lose_panel, deck_panel]:
		p.visible = false


func show_menu() -> void:
	_hide_all()
	menu_panel.visible = true


func _on_start_pressed() -> void:
	_build_stages()
	_reset_run_state()
	_hide_all()
	game_ui.visible = true
	_begin_stage()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _reset_run_state() -> void:
	gs.hand_size = hand_size
	gs.max_plays = max_plays
	gs.max_rerolls = max_rerolls
	gs.max_digits = max_digits
	gs.sub_debuff_multiplier = sub_debuff_multiplier
	gs.new_run() # stats, item, deck, dan kesempatan mulai dari awal
	stage_index = 0
	rounds_won = 0
	busy = false
	round_over = false
	shop_offers.clear()


func _begin_stage() -> void:
	busy = false
	var s: Dictionary = stages[stage_index]
	gs.start_round(s["target"])
	if gs.banked_plays > 0:
		message_label.text = "Kesempatan main TERSIMPAN: +%d (tidak hangus, dipakai kapan saja)." % gs.banked_plays
	else:
		message_label.text = ""


# =====================================================
#  EVENT PERMAINAN
# =====================================================
func _on_play_pressed() -> void:
	if busy:
		return
	if gs.debuff_active():
		message_label.text = "Selesaikan debuff dulu: tekan PAKAI atau BATAL."
		return
	round_over = false
	var res := gs.play()
	var text := ""
	if res["ok"]:
		text = "Hasil: %s  =>  +%d skor" % [str(snappedf(res["value"], 0.01)), int(res["gained"])]
		if round_over:   # signal menang/kalah sudah mengisi message_label
			text += "  |  " + message_label.text
	else:
		text = res["error"]
	message_label.text = text


## Klik kartu angka: kalau sedang mode debuff -> jadi angka debuff,
## kalau tidak -> masuk ke ekspresi skor (+ dan ×).
func _on_hand_pressed(idx: int) -> void:
	if gs.debuff_active():
		gs.debuff_toggle_card(idx)
	else:
		gs.add_number(idx)


## Tombol "PAKAI" untuk debuff ( - / ÷ ) yang sedang menunggu angka.
func _on_apply_debuff() -> void:
	if busy:
		return
	var res := gs.apply_debuff()
	if gs.round_active:
		message_label.text = String(res["text"])
	else:
		message_label.text = "%s  |  %s" % [String(res["text"]), message_label.text]
	_refresh()


## Angka rapi buat ditampilkan: 2.0 -> "2", 2.5 -> "2.5"
func _fmt_num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(v))
	return str(snappedf(v, 0.01))


## Pakai 1 ITEM dari bar item. Item consumable: habis setelah dipakai.
func _on_use_item(id: String) -> void:
	if busy or not gs.round_active or gs.debuff_active():
		return
	var res := Items.use(id, gs)
	if gs.round_active:
		message_label.text = String(res["text"])
	else:
		# Efeknya langsung membuat ronde selesai -> tampilkan keduanya
		message_label.text = "%s  |  %s" % [String(res["text"]), message_label.text]
	_refresh()


func _on_round_won() -> void:
	round_over = true
	busy = true
	rounds_won += 1
	var s: Dictionary = stages[stage_index]

	# Last boss kalah -> tamat (tidak ada shop lagi)
	if s["kind"] == "last":
		message_label.text = "LAST BOSS DIKALAHKAN!"
		await get_tree().create_timer(1.5).timeout
		_reset_run_state()
		_hide_all()
		end_panel.visible = true
		return

	var reward := coins_boss if s["kind"] == "boss" else coins_npc
	gs.coins += reward
	var text := "Musuh dikalahkan! (+%d koin)" % reward
	if rounds_for_bonus > 0 and rounds_won % rounds_for_bonus == 0:
		gs.add_banked_play(bonus_plays)      # DISIMPAN: tidak hangus walau tidak dipakai
		text += " Bonus +%d kesempatan main (tersimpan sampai dipakai)." % bonus_plays
	message_label.text = text

	await get_tree().create_timer(1.5).timeout

	if s["kind"] == "boss":
		# Boss kelas kalah -> layar naik kelas -> shop
		var title := class_panel.get_meta("title") as Label
		title.text = "Selamat kamu telah naik kelas !!!\n(Kelas %d selesai)" % s["class"]
		_hide_all()
		class_panel.visible = true
	else:
		_open_shop()


func _on_round_lost() -> void:
	round_over = true
	busy = true
	message_label.text = "KALAH!"
	await get_tree().create_timer(1.5).timeout
	_reset_run_state()
	_hide_all()
	lose_panel.visible = true


# =====================================================
#  SHOP
# =====================================================
# Shop setelah musuh kalah: stok baru, tombol "LANJUT" menuju ronde berikutnya
func _open_shop() -> void:
	shop_next_btn.text = "LANJUT"
	_hide_all()
	_generate_offers()
	_render_shop()
	shop_panel.visible = true


func _on_shop_next() -> void:
	_close_shop()


func _close_shop() -> void:
	stage_index += 1
	_hide_all()
	game_ui.visible = true
	_begin_stage()


## GANTI TAWARAN: bayar koin untuk dapat stok shop yang baru (item yang sudah dibeli tetap milikmu).
func _on_refresh_shop() -> void:
	if gs.coins < shop_refresh_price:
		return
	gs.coins -= shop_refresh_price
	_generate_offers()
	_render_shop()


func _generate_offers() -> void:
	shop_offers.clear()
	for i in shop_card_offers:
		shop_offers.append({"kind": "pack", "price": card_price, "sold": false})
	# Operand kali selalu tersedia dan stok yang dibeli bisa disimpan sampai run berakhir.
	shop_offers.append({"kind": "op", "op": "×", "price": op_price, "sold": false})
	var ops: Array = ["+"]
	ops.shuffle()
	for i in mini(maxi(0, shop_op_offers - 1), ops.size()):
		shop_offers.append({"kind": "op", "op": ops[i], "price": op_price, "sold": false})
	# ITEM consumable: 1 entri = 1 pemakaian, dipakai dari bar item di layar permainan.
	# Combine Card selalu ada, plus 1 item operand ( - / ÷ ) supaya debuff selalu bisa
	# didapat, sisanya acak.
	var item_pool: Array[String] = Items.ids()
	item_pool.shuffle()
	var chosen_items: Array[String] = []
	if always_offer_combine_card and shop_item_offers > 0 and item_pool.has("combine_card"):
		chosen_items.append("combine_card")     # item kunci, jangan sampai tidak muncul
		item_pool.erase("combine_card")
	if chosen_items.size() < shop_item_offers:
		var op_ids: Array[String] = ["minus_op_item", "div_op_item"]
		op_ids.shuffle()
		for oid in op_ids:
			if item_pool.has(oid):
				chosen_items.append(oid)        # 1 item debuff operand per kunjungan
				item_pool.erase(oid)
				break
	for i in mini(shop_item_offers - chosen_items.size(), item_pool.size()):
		chosen_items.append(item_pool[i])
	for iid in chosen_items:
		shop_offers.append({"kind": "item", "id": iid, "price": Items.price_for(iid, gs), "sold": false})
	shop_offers.append({"kind": "hand", "price": hand_slot_price, "sold": false})
	shop_offers.append({"kind": "reroll", "price": reroll_price, "sold": false})


func _offer_text(o: Dictionary) -> String:
	match o["kind"]:
		"pack":
			return "Mystery Pack  (2 kartu acak dari angka 0-9)"
		"op":
			var note := "  - sisa bagi" if o["op"] == "%" else ""
			if o["op"] == "×":
				return "Operand Kali × (bisa disimpan sampai run berakhir; sekali pakai)"
			return "Operator %s  (sekali pakai)%s" % [o["op"], note]
		"item":
			var note := ""
			if Items.price_grows(o["id"]):
				note = "  (harga naik tiap dipakai - sekarang %d)" % int(o["price"])
			var usage := "permanen" if Items.is_permanent(String(o["id"])) else "sekali pakai"
			return "[%s] %s  (%s)  - %s%s" % [
				Items.polarity_label(o["id"]), Items.item_name(o["id"]),
				usage, String(Items.get_def(o["id"])["desc"]), note]
		"hand":
			return "+1 slot kartu di tangan  (sekarang %d)" % gs.hand_size
		_:
			return "+1 kesempatan ganti angka  (sekarang %d)" % gs.max_rerolls


## Perkiraan skor terbaik yang bisa dicapai dengan batas digit sekarang (kasar):
## digit 1 -> 9×8 = 72, digit 2 -> 99×98 = 9702, digit 3 -> 999×998, dst.
func _max_plausible_score() -> int:
	var hi := 0
	for i in gs.max_digits:
		hi = hi * 10 + 9
	return hi * maxi(1, hi - 1)


func _deck_summary() -> String:
	var counts := {}
	for d in 10:
		counts[d] = 0
	for c in gs.deck:
		counts[c] += 1
	var parts := PackedStringArray()
	for d in 10:
		parts.append("%d:%d" % [d, counts[d]])
	return "  ".join(parts)


func _extras_summary() -> String:
	var parts := PackedStringArray()
	for op in gs.all_operators:
		var n := int(gs.extra_ops.get(op, 0))
		if n > 0:
			parts.append("%s: %d" % [op, n])
	if parts.is_empty():
		return "(kosong)"
	return "  ".join(parts)


## Ringkasan item consumable milik pemain, contoh: "Combine Card x2  Kopi Pahit x1"
func _items_summary() -> String:
	if gs.items.is_empty():
		return "(kosong)"
	var counts := {}
	for id in gs.items:
		counts[id] = int(counts.get(id, 0)) + 1
	var keys: Array = counts.keys()
	keys.sort()
	var parts := PackedStringArray()
	for id in keys:
		parts.append("%s x%d" % [Items.item_name(String(id)), int(counts[id])])
	return "  ".join(parts)


func _permanent_items_summary() -> String:
	if gs.permanent_items.is_empty():
		return "(belum ada)"
	var names := PackedStringArray()
	for id in gs.permanent_items:
		names.append(Items.item_name(id))
	return ", ".join(names)


func _render_shop() -> void:
	shop_coin_label.text = "Koin kamu: %d" % gs.coins
	# Tombol ganti tawaran: mati kalau koin tidak cukup
	shop_refresh_btn.text = "⟳”„ GANTI TAWARAN (%d)" % shop_refresh_price
	shop_refresh_btn.disabled = gs.coins < shop_refresh_price
	shop_deck_label.text = "Deck (%d kartu)  [angka:jumlah]  |  Batas digit: %d (%s)\n%s\nOperator sekali-pakai milikmu: %s\nItem permanen: %s\nItem milikmu (sekali pakai): %s" % [
		gs.deck.size(), gs.max_digits, gs.digit_word(), _deck_summary(),
		_extras_summary(), _permanent_items_summary(), _items_summary()]

	for c in shop_list.get_children():
		shop_list.remove_child(c)
		c.queue_free()

	for i in shop_offers.size():
		var o: Dictionary = shop_offers[i]
		if o["kind"] == "item":
			o["price"] = Items.price_for(o["id"], gs)   # harga item bisa naik tiap dipakai
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)

		var lbl := Label.new()
		lbl.text = _offer_text(o)
		# Autowrap WAJIB di sini: tanpa ini, teks item yang panjang membuat seluruh
		# daftar lebih lebar dari layar dan semua tombol "Beli" terjepit keluar tampilan.
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.custom_minimum_size = Vector2(0, 0)
		row.add_child(lbl)

		var btn := Button.new()
		var owned_permanent: bool = String(o["kind"]) == "item" and Items.is_permanent(String(o["id"])) \
			and gs.has_permanent_item(String(o["id"]))
		btn.text = "DIMILIKI" if owned_permanent else ("TERJUAL" if o["sold"] else "Beli (%d)" % o["price"])
		btn.custom_minimum_size = Vector2(130, 44)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.disabled = o["sold"] or owned_permanent or gs.coins < o["price"] \
			or (o["kind"] == "hand" and gs.hand_size >= max_hand_size)
		btn.pressed.connect(_on_buy.bind(i))
		row.add_child(btn)

		shop_list.add_child(row)


func _on_buy(i: int) -> void:
	var o: Dictionary = shop_offers[i]
	if o["sold"] or gs.coins < o["price"]:
		return
	if o["kind"] == "item" and Items.is_permanent(String(o["id"])) \
		and gs.has_permanent_item(String(o["id"])):
		return
	gs.coins -= o["price"]
	match o["kind"]:
		"pack":
			gs.add_card_to_deck(randi_range(0, 9))
			gs.add_card_to_deck(randi_range(0, 9))
		"op":
			gs.add_extra_op(o["op"])
		"item":
			var id := String(o["id"])
			if Items.is_permanent(id):
				gs.add_permanent_item(id)
			else:
				gs.add_item(id)
		"hand":
			gs.add_hand_slot()
		"reroll":
			gs.add_reroll()
	o["sold"] = true
	_render_shop()


func _sell_value(id: String) -> int:
	return maxi(1, int(ceil(float(Items.price(id)) / 2.0)))


func _on_sell_item(id: String, permanent: bool = false) -> void:
	if busy or not gs.round_active or gs.debuff_active():
		return
	var removed := gs.remove_permanent_item(id) if permanent else gs.remove_item(id)
	if not removed:
		return
	gs.add_coins(_sell_value(id))
	_render_shop()
	_refresh()


# =====================================================
#  LIHAT DECK
# =====================================================
func _open_deck() -> void:
	if game_ui.visible:
		deck_prev = game_ui
	else:
		deck_prev = shop_panel
	deck_prev.visible = false
	_render_deck()
	deck_panel.visible = true


func _close_deck() -> void:
	deck_panel.visible = false
	if deck_prev != null:
		deck_prev.visible = true
	else:
		game_ui.visible = true


func _render_deck() -> void:
	var in_game := deck_prev == game_ui
	var total := {}
	var pile := {}
	for d in 10:
		total[d] = 0
		pile[d] = 0
	for c in gs.deck:
		total[c] += 1
	for c in gs.draw_pile:
		pile[c] += 1

	if in_game:
		deck_info_label.text = "Total %d kartu   |   Sisa di deck: %d   |   Terpakai/dibuang: %d   |   Di tangan: %d" % [
			gs.deck.size(), gs.draw_pile.size(), gs.discard_pile.size(), gs.hand.size()]
	else:
		deck_info_label.text = "Total %d kartu" % gs.deck.size()

	for c in deck_grid.get_children():
		deck_grid.remove_child(c)
		c.queue_free()

	for d in 10:
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(110, 120)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_child(v)

		var big := Label.new()
		big.text = str(d)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		big.add_theme_font_size_override("font_size", 40)
		v.add_child(big)

		var cnt := Label.new()
		cnt.text = "Punya: %d" % total[d]
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cnt)

		if in_game:
			var left := Label.new()
			left.text = "Sisa di deck: %d" % pile[d]
			left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(left)

		deck_grid.add_child(cell)


# =====================================================
#  MEMBANGUN UI
# =====================================================
# Layar penuh dengan judul + satu tombol di tengah
func _make_overlay(title_text: String, button_text: String, callback: Callable) -> Control:
	var panel := Control.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	box.add_child(title)
	panel.set_meta("title", title)

	var btn := Button.new()
	btn.text = button_text
	btn.custom_minimum_size = Vector2(240, 60)
	btn.pressed.connect(callback)
	box.add_child(btn)
	return panel


# Pola layar shop/deck: judul di atas, isi di tengah (bisa digulir),
# tombol navigasi SELALU menempel di bawah layar supaya tidak pernah keluar layar.
func _make_screen(margin_x: int) -> Dictionary:
	var panel := Control.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	panel.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", margin_x)
	margin.add_theme_constant_override("margin_right", margin_x)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	return {"panel": panel, "box": box}


func _build_shop() -> void:
	var scr := _make_screen(120)
	shop_panel = scr["panel"]
	var box: VBoxContainer = scr["box"]

	var title := Label.new()
	title.text = "SHOP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)

	shop_coin_label = Label.new()
	box.add_child(shop_coin_label)

	# Bagian tengah: bisa digulir kalau isinya panjang
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# AUTO (bukan DISABLED): jaring pengaman supaya isi shop yang terlalu lebar
	# masih bisa digeser, tidak tersembunyi di luar layar seperti sebelumnya.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)

	shop_deck_label = Label.new()
	shop_deck_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(shop_deck_label)

	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", 8)
	content.add_child(shop_list)

	# Tombol bawah: selalu terlihat
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 16)
	box.add_child(bottom)

	var deck_btn := Button.new()
	deck_btn.text = "LIHAT DECK"
	deck_btn.custom_minimum_size = Vector2(200, 50)
	deck_btn.pressed.connect(_open_deck)
	bottom.add_child(deck_btn)

	# Ganti tawaran (refresh stok) dengan beberapa koin
	shop_refresh_btn = Button.new()
	shop_refresh_btn.text = "🔄 GANTI TAWARAN (%d)" % shop_refresh_price
	shop_refresh_btn.custom_minimum_size = Vector2(240, 50)
	shop_refresh_btn.pressed.connect(_on_refresh_shop)
	bottom.add_child(shop_refresh_btn)

	shop_next_btn = Button.new()
	shop_next_btn.text = "LANJUT"
	shop_next_btn.custom_minimum_size = Vector2(260, 50)
	shop_next_btn.pressed.connect(_on_shop_next)
	bottom.add_child(shop_next_btn)


func _build_deck_view() -> void:
	var scr := _make_screen(60)
	deck_panel = scr["panel"]
	var box: VBoxContainer = scr["box"]

	var title := Label.new()
	title.text = "DECK KAMU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)

	deck_info_label = Label.new()
	deck_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(deck_info_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	deck_grid = GridContainer.new()
	deck_grid.columns = 5
	deck_grid.add_theme_constant_override("h_separation", 14)
	deck_grid.add_theme_constant_override("v_separation", 14)
	center.add_child(deck_grid)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(bottom)

	var close_btn := Button.new()
	close_btn.text = "TUTUP"
	close_btn.custom_minimum_size = Vector2(260, 50)
	close_btn.pressed.connect(_close_deck)
	bottom.add_child(close_btn)


func _build_ui() -> void:
	game_ui = MarginContainer.new()
	add_child(game_ui)
	game_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_ui.add_theme_constant_override("margin_left", 40)
	game_ui.add_theme_constant_override("margin_right", 40)
	game_ui.add_theme_constant_override("margin_top", 30)
	game_ui.add_theme_constant_override("margin_bottom", 30)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	game_ui.add_child(columns)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 14)
	columns.add_child(vbox)
	var item_side := PanelContainer.new()
	item_side.custom_minimum_size.x = 300
	item_side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(item_side)
	var item_scroll := ScrollContainer.new()
	item_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	item_side.add_child(item_scroll)
	var item_content := VBoxContainer.new()
	item_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_content.add_theme_constant_override("separation", 8)
	item_scroll.add_child(item_content)
	var item_title := Label.new()
	item_title.text = "KATALOG ITEM"
	item_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_content.add_child(item_title)
	item_box = VBoxContainer.new()
	item_box.add_theme_constant_override("separation", 8)
	item_content.add_child(item_box)

	boss_label = Label.new()
	score_label = Label.new()
	target_label = Label.new()
	expr_label = Label.new()
	info_label = Label.new()
	message_label = Label.new()
	for l in [boss_label, score_label, target_label, info_label]:
		vbox.add_child(l)

	expr_label.add_theme_font_size_override("font_size", 32)
	vbox.add_child(expr_label)
	vbox.add_child(message_label)

	# Tombol operator (tiap operator sekali pakai per ekspresi)
	op_box = HBoxContainer.new()
	vbox.add_child(op_box)
	for op in gs.all_operators:
		var b := Button.new()
		b.text = op
		b.custom_minimum_size = Vector2(80, 50)
		b.pressed.connect(gs.add_operator.bind(op))
		op_box.add_child(b)
		op_buttons[op] = b

	# Tombol angka (diisi ulang di _refresh)
	hand_box = HBoxContainer.new()
	hand_box.add_theme_constant_override("separation", 10)
	vbox.add_child(hand_box)

	# Tombol aksi
	var actions := HBoxContainer.new()
	vbox.add_child(actions)

	reroll_btn = Button.new()
	reroll_btn.pressed.connect(gs.reroll)
	actions.add_child(reroll_btn)

	var back_btn := Button.new()
	back_btn.text = "Hapus"
	back_btn.pressed.connect(gs.backspace)
	actions.add_child(back_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Bersihkan"
	clear_btn.pressed.connect(gs.clear_expression)
	actions.add_child(clear_btn)

	play_btn = Button.new()
	play_btn.text = "MULAI HITUNG ="
	play_btn.pressed.connect(_on_play_pressed)
	actions.add_child(play_btn)

	# Tombol di field: buka shop & lihat deck
	var field_btns := HBoxContainer.new()
	vbox.add_child(field_btns)

	var deck_btn := Button.new()
	deck_btn.text = "LIHAT DECK"
	deck_btn.custom_minimum_size = Vector2(140, 44)
	deck_btn.pressed.connect(_open_deck)
	field_btns.add_child(deck_btn)


# =====================================================
#  REFRESH TAMPILAN
# =====================================================
func _refresh() -> void:
	if stages.is_empty():
		return
	boss_label.text = _stage_title()
	score_label.text = "Skor kamu: %d" % gs.total_score
	# HP musuh = skor yang harus dikumpulkan. Kalau HP-nya di luar jangkauan batas
	# digit sekarang, kasih peringatan (ini hasil analisis keseimbangan).
	var warn := ""
	if gs.target_score > _max_plausible_score():
		warn = ""
	target_label.text = "HP musuh: %d    (sisa %d lagi)%s" % [
		gs.target_score, maxi(0, gs.target_score - gs.total_score), warn]
	var bank := "  (+%d tersimpan)" % gs.banked_plays if gs.banked_plays > 0 else ""
	info_label.text = "Koin: %d    Kesempatan main: %d%s    Ganti angka: %d    Batas digit: %d (%s)    Deck: %d (sisa di deck %d)\nItem permanen: %s" % [
		gs.coins, gs.plays_left, bank, gs.rerolls_left, gs.max_digits, gs.digit_word(),
		gs.deck.size(), gs.draw_pile.size(), _permanent_items_summary()]

	var txt := gs.get_expression_text()
	if gs.debuff_active():
		expr_label.text = "MODE DEBUFF: %s   (klik angka di tangan, lalu tekan PAKAI)" % gs.debuff_label()
	elif txt != "":
		expr_label.text = txt
	else:
		expr_label.text = "Susun angka.. (batas %d digit per bilangan)" % gs.max_digits

	# Di mode debuff, aksi lain dikunci dulu supaya pilihan angkanya tidak kacau.
	reroll_btn.text = "GANTI ANGKA (%d)" % gs.rerolls_left
	if gs.draw_pile.is_empty():
		reroll_btn.text += " - deck habis"
	reroll_btn.disabled = gs.debuff_active() or gs.rerolls_left <= 0 or gs.draw_pile.is_empty()
	play_btn.disabled = gs.debuff_active()

	# Operator: tampil kalau dimiliki, mati kalau jatahnya di ekspresi ini habis.
	# "(+n)" = n operator sekali-pakai dari shop yang masih kamu simpan
	# Di field cuma ada + dan ×; "-" dan "÷" sudah jadi item debuff.
	for op in op_buttons:
		var ob := op_buttons[op] as Button
		ob.visible = gs.owns_operator(op)
		var extra := int(gs.extra_ops.get(op, 0))
		if op == "+":
			ob.text = "+ (sisa: %d)" % maxi(0, gs.ops_available(op))
		else:
			ob.text = "× (stok: %d, sisa ekspresi: %d)" % [extra, maxi(0, gs.ops_available(op))]
		ob.disabled = gs.debuff_active() or gs.ops_available(op) <= 0

	# Bangun ulang tombol angka. Di mode debuff, kartu jadi pilihan ANGKA untuk debuff.
	var in_debuff := gs.debuff_active()
	for c in hand_box.get_children():
		hand_box.remove_child(c)
		c.queue_free()
	for i in gs.hand.size():
		var b := Button.new()
		var picked := in_debuff and gs.debuff_cards.has(i)
		b.text = ("✓ " if picked else "") + str(gs.hand[i])
		b.custom_minimum_size = Vector2(70, 90)
		b.add_theme_font_size_override("font_size", 32)
		if picked:
			b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
		b.disabled = (not in_debuff) and gs.used[i]
		b.pressed.connect(_on_hand_pressed.bind(i))
		hand_box.add_child(b)

	# Bangun ulang bar item (consumable). Tombol mati saat jeda / ronde sudah selesai.
	for c in item_box.get_children():
		item_box.remove_child(c)
		c.queue_free()
	if in_debuff:
		var active_card := _new_item_card("Debuff %s" % gs.debuff_label())
		var active_row := HBoxContainer.new()
		active_card.add_child(active_row)
		var use_btn := Button.new()
		use_btn.text = "PAKAI"
		use_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		use_btn.disabled = busy or not gs.round_active or gs.debuff_cards.is_empty()
		use_btn.pressed.connect(_on_apply_debuff)
		active_row.add_child(use_btn)
		var cancel_btn := Button.new()
		cancel_btn.text = "BATAL"
		cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cancel_btn.disabled = busy or not gs.round_active
		cancel_btn.pressed.connect(gs.debuff_cancel)
		active_row.add_child(cancel_btn)
	if gs.items.is_empty() and gs.permanent_items.is_empty():
		var none := Label.new()
		none.text = "Belum ada item. Beli di SHOP."
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_box.add_child(none)
	var counts := {}
	for id in gs.items:
		counts[id] = int(counts.get(id, 0)) + 1
	var keys: Array = counts.keys()
	keys.sort()
	for id in keys:
		var iid := String(id)
		var desc := String(Items.get_def(iid).get("desc", ""))
		var card := _new_item_card("%s x%d" % [Items.item_name(iid), int(counts[id])], desc)
		var row := HBoxContainer.new()
		card.add_child(row)
		var use_item_btn := Button.new()
		use_item_btn.text = "Pakai"
		use_item_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		use_item_btn.disabled = in_debuff or busy or not gs.round_active
		use_item_btn.pressed.connect(_on_use_item.bind(iid))
		row.add_child(use_item_btn)
		var sell_btn := Button.new()
		sell_btn.text = "Jual 1\n%d koin" % _sell_value(iid)
		sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell_btn.disabled = in_debuff or busy or not gs.round_active
		sell_btn.pressed.connect(_on_sell_item.bind(iid, false))
		row.add_child(sell_btn)
	for permanent_id in gs.permanent_items:
		var permanent_card := _new_item_card(
			Items.item_name(permanent_id),
			String(Items.get_def(permanent_id).get("desc", ""))
		)
		var permanent_row := HBoxContainer.new()
		permanent_card.add_child(permanent_row)
		var passive_label := Label.new()
		passive_label.text = "Aktif"
		passive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		passive_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		permanent_row.add_child(passive_label)
		var sell_permanent_btn := Button.new()
		sell_permanent_btn.text = "Jual\n%d koin" % _sell_value(permanent_id)
		sell_permanent_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell_permanent_btn.disabled = in_debuff or busy or not gs.round_active
		sell_permanent_btn.pressed.connect(_on_sell_item.bind(permanent_id, true))
		permanent_row.add_child(sell_permanent_btn)


func _new_item_card(item_name: String, description: String = "") -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.tooltip_text = description
	item_box.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)
	var title := Label.new()
	title.text = item_name
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	return content
