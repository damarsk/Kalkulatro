extends Control
## UI sementara (placeholder) dibuat lewat kode supaya langsung bisa dicoba.
## Pasang script ini di node root bertipe Control.
##
## ALUR: Menu -> [Kelas 1: NPC1, NPC2, NPC3, BOSS] -> Naik kelas -> Shop -> ...
##       -> Kelas 4 -> LAST BOSS -> Tamat. Shop muncul setelah tiap musuh (NPC maupun boss).

var gs := GameState.new()

const GAME_SCREEN_SCENE := preload("res://game_screen.tscn")
const DECK_POPUP_SCENE := preload("res://deck_popup.tscn")
const SHOP_SCREEN_SCENE := preload("res://shop_screen.tscn")
const GUIDE_SCREEN_SCENE := preload("res://guide_screen.tscn")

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
@export var boss_names: Array[String] = ["ROWAN", "LINDA", "MR DOOFUS", "MR RECTANGLE"]

@export_group("Hadiah & Bonus")
@export var coins_npc := 6
@export var coins_boss := 10
@export var rounds_for_bonus := 2     # tiap berapa musuh dikalahkan, dapat bonus
@export var bonus_plays := 1          # bonus kesempatan main (sekali pakai)

@export_group("Shop")
@export var shop_card_offers := 3     # jumlah mystery pack yang dijual tiap kunjungan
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
var _setting_from_pause := false   # Setting dibuka dari pause, bukan dari menu

# ===== NODE UI =====
var game_ui: GameScreen
var menu_panel: Control
var guide_panel: GuideScreen
var class_panel: Control
var shop_panel: ShopScreen
var end_panel: Control
var lose_panel: Control

var _message_text := ""          # pesan terakhir untuk panel boss / info

var deck_panel: Control
var deck_popup
var deck_prev: Control         # layar yang dibuka sebelum lihat deck


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_ui()
	menu_panel = preload("res://menu_screen.tscn").instantiate()
	add_child(menu_panel)
	menu_panel.connect("start_pressed", _on_start_pressed)
	menu_panel.connect("quit_pressed", _on_quit_pressed)
	menu_panel.connect("guide_pressed", _open_guide)
	menu_panel.connect("page_closed", _on_menu_page_closed)
	class_panel = $LevelUpScreen
	(class_panel.get_node("AdvanceButton") as Button).pressed.connect(_open_shop)
	end_panel = _make_overlay("SELAMAT! Last Boss kalah, kamu LULUS!", "KEMBALI KE MENU", show_menu)
	lose_panel = $GameOverScreen
	(lose_panel.get_node("BackButton") as Button).pressed.connect(show_menu)
	_build_shop()
	_build_deck_view()
	_build_guide()

	gs.state_changed.connect(_refresh)
	gs.round_won.connect(_on_round_won)
	gs.round_lost.connect(_on_round_lost)

	show_menu()


# Tombol Esc: kembali dari deck / shop-di-field (jalan keluar cadangan)
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if deck_panel.visible:
			_close_deck()
		elif game_ui != null and game_ui.visible and game_ui.is_paused():
			game_ui.set_paused(false)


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
				"target": _round_target(class_boss_targets[c] * stage_multipliers[s] * target_scale * (1.35 if is_boss and c == 3 else 1.0)),
			})
	stages.append({
		"class": class_boss_targets.size(),
		"kind": "last",
		"number": 1,
		"target": _round_target(last_boss_target * target_scale * 1.25),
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
	for p in [game_ui, menu_panel, guide_panel, class_panel, shop_panel, end_panel, lose_panel, deck_panel]:
		p.visible = false


func show_menu() -> void:
	_setting_from_pause = false
	Bgm.play_main()
	_hide_all()
	menu_panel.visible = true


func _on_start_pressed() -> void:
	_setting_from_pause = false
	Bgm.play_main()
	_build_stages()
	_reset_run_state()
	_hide_all()
	game_ui.visible = true
	_begin_stage()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_pause_setting() -> void:
	_setting_from_pause = true
	if game_ui != null:
		game_ui.set_paused(false)
	_hide_all()
	menu_panel.visible = true
	menu_panel.call("open_page", SubPage.Page.SETTING)


func _on_pause_home() -> void:
	_setting_from_pause = false
	if game_ui != null:
		game_ui.set_paused(false)
	_reset_run_state()
	show_menu()


func _on_menu_page_closed() -> void:
	if not _setting_from_pause:
		return
	_setting_from_pause = false
	_hide_all()
	game_ui.visible = true
	game_ui.set_paused(true)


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
	game_ui.set_stage_character(
		String(s.get("kind", "npc")),
		int(s.get("class", 0))
	)
	gs.boss_class = int(s.get("class", 0)) if s.get("kind", "") == "boss" else 0
	gs.boss_is_last = s.get("kind", "") == "last"
	gs.start_round(s["target"])
	if gs.boss_is_last:
		_set_message("LAST BOSS: skor -20%, hanya angka %s, kartu tersembunyi." % ["genap" if gs.boss_parity == 0 else "ganjil"])
	elif gs.boss_class == 1:
		_set_message("ROWAN: semua skor hitungan berkurang 20%.")
	elif gs.boss_class == 2:
		_set_message("LINDA: gunakan hanya angka %s." % ["genap" if gs.boss_parity == 0 else "ganjil"])
	elif gs.boss_class == 3:
		_set_message("MR DOOFUS: kartu angka tersembunyi sebagai ?.")
	elif gs.boss_class == 4:
		_set_message("MR RECTANGLE: target boss lebih tinggi.")
	elif gs.banked_plays > 0:
		_set_message("Kesempatan main TERSIMPAN: +%d (tidak hangus, dipakai kapan saja)." % gs.banked_plays)
	else:
		_set_message("")


# =====================================================
#  EVENT PERMAINAN
# =====================================================
func _on_play_pressed() -> void:
	if busy:
		return
	if gs.debuff_active():
		_set_message("Selesaikan debuff dulu: tekan PAKAI atau BATAL.")
		return
	round_over = false
	var res := gs.play()
	var text := ""
	if res["ok"]:
		text = "Hasil: %s  =>  +%d skor" % [str(snappedf(res["value"], 0.01)), int(res["gained"])]
		if round_over:   # signal menang/kalah sudah mengisi pesan
			text += "  |  " + _message_text
	else:
		text = res["error"]
	_set_message(text)


## Klik kartu angka: kalau sedang mode debuff -> jadi angka debuff,
## kalau tidak -> masuk ke ekspresi skor, atau lepas kalau sudah dipakai.
func _on_hand_pressed(idx: int) -> void:
	if idx < 0 or idx >= gs.hand.size():
		return
	if gs.debuff_active():
		gs.debuff_toggle_card(idx)
	elif gs.used[idx]:
		gs.remove_number(idx)
	else:
		gs.add_number(idx)


## Klik kanan kartu: selalu coba lepas dari ekspresi / pilihan debuff.
func _on_card_right_pressed(idx: int) -> void:
	if idx < 0 or idx >= gs.hand.size():
		return
	if gs.debuff_active():
		gs.debuff_toggle_card(idx)
	else:
		gs.remove_number(idx)


func _on_reroll_pressed() -> void:
	if busy or gs.debuff_active():
		return
	if gs.rerolls_left <= 0 or gs.draw_pile.is_empty():
		return
	gs.reroll()
	_set_message("Angka diganti. Sisa ganti angka: %d." % gs.rerolls_left)


## Operator yang tampil: + / × masuk ekspresi; − / ÷ memicu item debuff.
func _on_operator_pressed(op: String) -> void:
	if busy or gs.debuff_active():
		return
	if op == "+" or op == "×":
		gs.add_operator(op)
		return
	var item_id := "minus_op_item" if op == "−" else "div_op_item"
	if not gs.has_item(item_id):
		_set_message("Item debuff %s belum kamu miliki. Beli di SHOP." % op)
		return
	gs.arm_debuff(op, item_id)
	_set_message("Pilih angka untuk debuff %s, lalu tekan PAKAI." % op)


func _on_debuff_cancel() -> void:
	gs.debuff_cancel()


## Tombol "PAKAI" untuk debuff ( - / ÷ ) yang sedang menunggu angka.
func _on_apply_debuff() -> void:
	if busy:
		return
	var res := gs.apply_debuff()
	if gs.round_active:
		_set_message(String(res["text"]))
	else:
		_set_message("%s  |  %s" % [String(res["text"]), _message_text])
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
		_set_message(String(res["text"]))
	else:
		# Efeknya langsung membuat ronde selesai -> tampilkan keduanya
		_set_message("%s  |  %s" % [String(res["text"]), _message_text])
	_refresh()


func _on_round_won() -> void:
	Bgm.stop()
	Sfx.play("level-complete")
	round_over = true
	busy = true
	rounds_won += 1
	_refresh()
	var s: Dictionary = stages[stage_index]

	# Last boss kalah -> tamat (tidak ada shop lagi)
	if s["kind"] == "last":
		_set_message("LAST BOSS DIKALAHKAN!")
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
	_set_message(text)

	await get_tree().create_timer(1.5).timeout

	if s["kind"] == "boss":
		# Boss kelas kalah -> layar naik kelas -> shop
		_hide_all()
		class_panel.visible = true
	else:
		_open_shop()


func _on_round_lost() -> void:
	Bgm.stop()
	Sfx.play("game-over")
	round_over = true
	busy = true
	_refresh()
	_set_message("KALAH!")
	await get_tree().create_timer(1.5).timeout
	_reset_run_state()
	_hide_all()
	lose_panel.visible = true


# =====================================================
#  SHOP
# =====================================================
# Shop setelah musuh kalah: stok baru, tombol "LANJUT" menuju ronde berikutnya
func _open_shop() -> void:
	# HUD permainan di sisi kanan tetap terlihat; panel shop hanya menutupi
	# sisi kiri layar (lihat shop_screen.gd).
	Bgm.play_shop()
	_hide_all()
	game_ui.visible = true
	_generate_offers()
	_render_shop()
	shop_panel.visible = true
	_refresh()


func _on_shop_next() -> void:
	_close_shop()


func _close_shop() -> void:
	Bgm.play_main()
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
	_refresh()


func _generate_offers() -> void:
	shop_offers.clear()
	for i in shop_card_offers:
		shop_offers.append({"kind": "pack", "price": card_price, "sold": false})
	# Keempat slot operand diundi setiap kunjungan; operator bisa muncul berulang.
	var op_pool: Array[Dictionary] = [
		{"kind":"op", "op":"+", "rarity":"common"},
		{"kind":"op", "op":"×", "rarity":"rare"},
		{"kind":"item", "id":"minus_op_item", "rarity":"uncommon"},
		{"kind":"item", "id":"div_op_item", "rarity":"rare"},
	]
	for offer in _weighted_shop_draw(op_pool, 4, true):
		offer["price"] = op_price if offer["kind"] == "op" else Items.price_for(String(offer["id"]), gs)
		offer["sold"] = false
		shop_offers.append(offer)
	var item_pool: Array[String] = Items.ids()
	item_pool.erase("minus_op_item")
	item_pool.erase("div_op_item")
	var weighted_items: Array[Dictionary] = []
	for iid in item_pool:
		weighted_items.append({"kind":"item", "id":iid, "rarity":Items.rarity(iid)})
	weighted_items.append({"kind":"hand", "rarity":"common"})
	weighted_items.append({"kind":"reroll", "rarity":"common"})
	for offer in _weighted_shop_draw(weighted_items, shop_item_offers + 2):
		if offer["kind"] == "hand":
			offer["price"] = hand_slot_price
		elif offer["kind"] == "reroll":
			offer["price"] = reroll_price
		else:
			var selected_id := String(offer["id"])
			offer["price"] = Items.price_for(selected_id, gs)
		offer["sold"] = false
		shop_offers.append(offer)


func _weighted_shop_draw(pool: Array[Dictionary], amount: int,
		allow_duplicates: bool = false) -> Array[Dictionary]:
	var remaining := pool.duplicate(true)
	var picked: Array[Dictionary] = []
	var weights := {"common": 7, "uncommon": 3, "rare": 1}
	for _i in amount:
		var candidates := pool if allow_duplicates else remaining
		var total := 0
		for entry in candidates:
			total += _shop_offer_weight(entry, weights)
		var roll := randi_range(1, maxi(1, total))
		for j in candidates.size():
			roll -= _shop_offer_weight(candidates[j], weights)
			if roll <= 0:
				picked.append(candidates[j].duplicate(true))
				if not allow_duplicates:
					remaining.remove_at(j)
				break
	return picked


func _shop_offer_weight(offer: Dictionary, rarity_weights: Dictionary) -> int:
	if String(offer.get("id", "")) == "div_op_item":
		return 1
	if String(offer.get("op", "")) == String.chr(0x00D7):
		return 2
	return int(rarity_weights.get(String(offer.get("rarity", "common")), 1))


func _render_shop() -> void:
	if shop_panel == null:
		return
	shop_panel.set_model(_build_shop_model())


## Susun data tampilan untuk shop_screen.gd: 3 pack, 4 operand (+ × ÷ −),
## dan 5 kartu item (3 tawaran item + slot tangan + ganti angka).
func _build_shop_model() -> Dictionary:
	var packs: Array = []
	var operands: Array = []
	var items: Array = []
	for i in shop_offers.size():
		var o: Dictionary = shop_offers[i]
		var kind := String(o["kind"])
		match kind:
			"pack":
				packs.append({
					"index": i,
					"price": int(o["price"]),
					"sold": bool(o["sold"]),
					"disabled": bool(o["sold"]) or gs.coins < int(o["price"]),
				})
			"op":
				operands.append(_operand_model(o, i))
			"item":
				var id := String(o["id"])
				o["price"] = Items.price_for(id, gs)   # harga bisa naik tiap dipakai
				if id == "minus_op_item" or id == "div_op_item":
					operands.append(_operand_model(o, i))
				else:
					items.append(_item_model(o, i, id))
			"hand":
				items.append(_item_model(o, i, ""))
			"reroll":
				items.append(_item_model(o, i, ""))

	return {
		"coins": gs.coins,
		"refresh_price": shop_refresh_price,
		"refresh_disabled": gs.coins < shop_refresh_price,
		"packs": packs,
		"operands": operands,
		"items": items,
	}


func _operand_model(o: Dictionary, index: int) -> Dictionary:
	var glyph := ""
	var id := String(o.get("id", ""))
	var op := String(o.get("op", ""))
	if id == "minus_op_item" or op == "-":
		glyph = "−"
	elif id == "div_op_item" or op == "÷":
		glyph = "÷"
	elif op == "×":
		glyph = "×"
	elif op == "+":
		glyph = "+"
	else:
		glyph = op
	var price := int(o.get("price", op_price))
	return {
		"index": index,
		"glyph": glyph,
		"price": price,
		"sold": bool(o.get("sold", false)),
		"disabled": bool(o.get("sold", false)) or gs.coins < price,
	}


func _item_model(o: Dictionary, index: int, id: String) -> Dictionary:
	var title := ""
	var desc := ""
	var tag := ""
	var owned := false
	var icon: Texture2D = null
	match String(o["kind"]):
		"hand":
			title = "Slot Tangan"
			desc = "Tambah 1 slot kartu angka di tangan (sekarang %d)." % gs.hand_size
			tag = "UPGRADE"
		"reroll":
			title = "Ganti Angka"
			desc = "Tambah 1 kesempatan ganti angka (sekarang %d)." % gs.max_rerolls
			tag = "UPGRADE"
		_:
			title = Items.item_name(id)
			desc = String(Items.get_def(id).get("desc", ""))
			tag = "PERMANEN" if Items.is_permanent(id) else "1× PAKAI"
			owned = Items.is_permanent(id) and gs.has_permanent_item(id)
			icon = Items.item_icon(id)
	var price := int(o.get("price", 0))
	var disabled := bool(o.get("sold", false)) or owned or gs.coins < price
	if String(o["kind"]) == "hand" and gs.hand_size >= max_hand_size:
		disabled = true
	return {
		"index": index,
		"title": title,
		"desc": desc,
		"tag": tag,
		"icon": icon,
		"price": price,
		"sold": bool(o.get("sold", false)),
		"owned": owned,
		"disabled": disabled,
	}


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
	_refresh()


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
	if deck_panel == null or deck_panel.visible:
		return
	# Deck tampil sebagai popup di atas layar yang sedang aktif (game/shop),
	# bukan mengganti halaman.
	_render_deck()
	deck_panel.visible = true


func _close_deck() -> void:
	if deck_panel != null:
		deck_panel.visible = false


func _render_deck() -> void:
	var total := {}
	var pile := {}
	for d in 10:
		total[d] = 0
		pile[d] = 0
	for c in gs.deck:
		total[c] += 1
	for c in gs.draw_pile:
		pile[c] += 1

	if deck_popup != null:
		deck_popup.show_data(
			total,
			pile,
			gs.deck.size(),
			gs.draw_pile.size(),
			gs.discard_pile.size(),
			gs.hand.size()
		)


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


func _build_shop() -> void:
	shop_panel = SHOP_SCREEN_SCENE.instantiate()
	add_child(shop_panel)
	shop_panel.visible = false
	shop_panel.buy_requested.connect(_on_buy)
	shop_panel.refresh_requested.connect(_on_refresh_shop)
	shop_panel.next_requested.connect(_on_shop_next)
	shop_panel.deck_requested.connect(_open_deck)


func _build_deck_view() -> void:
	deck_popup = DECK_POPUP_SCENE.instantiate()
	add_child(deck_popup)
	deck_popup.visible = false
	deck_popup.closed.connect(_close_deck)
	deck_panel = deck_popup


func _build_guide() -> void:
	guide_panel = GUIDE_SCREEN_SCENE.instantiate() as GuideScreen
	add_child(guide_panel)
	guide_panel.visible = false
	guide_panel.back_pressed.connect(_close_guide)


func _open_guide() -> void:
	_hide_all()
	guide_panel.reset_tab()
	guide_panel.visible = true


func _close_guide() -> void:
	show_menu()


func _build_ui() -> void:
	game_ui = GAME_SCREEN_SCENE.instantiate() as GameScreen
	add_child(game_ui)
	game_ui.set_state(gs)
	game_ui.reroll_pressed.connect(_on_reroll_pressed)
	game_ui.play_pressed.connect(_on_play_pressed)
	game_ui.card_pressed.connect(_on_hand_pressed)
	game_ui.card_right_pressed.connect(_on_card_right_pressed)
	game_ui.operator_pressed.connect(_on_operator_pressed)
	game_ui.item_used.connect(_on_use_item)
	game_ui.deck_pressed.connect(_open_deck)
	game_ui.debuff_apply_pressed.connect(_on_apply_debuff)
	game_ui.debuff_cancel_pressed.connect(_on_debuff_cancel)
	game_ui.setting_requested.connect(_on_pause_setting)
	game_ui.home_requested.connect(_on_pause_home)


func _set_message(text: String) -> void:
	_message_text = text
	if game_ui != null:
		game_ui.set_message(text)


# =====================================================
#  REFRESH TAMPILAN
# =====================================================
func _refresh() -> void:
	if game_ui == null or stages.is_empty():
		return
	var s: Dictionary = stages[clampi(stage_index, 0, stages.size() - 1)]
	var class_num := int(s.get("class", 1))
	var kind := String(s.get("kind", "npc"))
	var boss_name := "LAST BOSS"
	if kind != "last" and class_num - 1 < boss_names.size():
		boss_name = boss_names[class_num - 1]
	var enemy_name := "LAST BOSS"
	match kind:
		"npc":
			enemy_name = "NPC %d" % int(s.get("number", 1))
		"boss":
			enemy_name = boss_name
	game_ui.set_view({
		"stage": s,
		"boss_name": boss_name,
		"enemy_name": enemy_name,
		"stage_total": stage_multipliers.size(),
		"npc_total": maxi(1, stage_multipliers.size() - 1),
		"message": _message_text,
		"busy": busy,
		"round_over": round_over,
	})
	game_ui.refresh()
