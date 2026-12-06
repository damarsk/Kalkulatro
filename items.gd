class_name Items
extends RefCounted
## Katalog ITEM (consumable / sekali pakai).
##
## Item dibeli di SHOP seperti operator, lalu dipakai dari layar permainan
## lewat bar "Item (sekali pakai)". Sekali dipakai -> langsung habis.
##
## Tiap item punya "polarity" supaya jelas efeknya ke siapa:
##   buff_kamu    = menguntungkan pemain
##   debuff_musuh = melemahkan musuh (target ronde dipotong / dibagi)
##   buff_musuh   = menguatkan musuh, tapi ada imbalan untuk pemain (risk/reward)
##   util         = utilitas (mis. Combine Card)
##
## Efek dijalankan di sini (bukan di UI) supaya logika game tetap rapi.
## Tambah item baru = tambah entri di catalog() + satu "case" di _apply_effect().

const BUFF_SELF := "buff_kamu"
const DEBUFF_ENEMY := "debuff_musuh"
const BUFF_ENEMY := "buff_musuh"
const UTILITY := "util"
const PERMANENT := "permanent"

const POLARITY_LABEL := {
	BUFF_SELF: "BUFF KAMU",
	DEBUFF_ENEMY: "DEBUFF MUSUH",
	BUFF_ENEMY: "BUFF MUSUH",
	UTILITY: "UTIL",
	PERMANENT: "PERMANEN",
}

## Ikon item: dipakai kartu shop dan slot item di layar permainan.
## Satu tempat saja supaya ikon tidak berbeda antar layar.
const ICON_TEX := {
	"combine_card": preload("res://assets/brkn-calc.png"),
	"minus_op_item": preload("res://assets/dagger.png"),
	"div_op_item": preload("res://assets/brkn-calc.png"),
	"digit_dagger": preload("res://assets/dagger.png"),
	"iron_shield": preload("res://assets/shield.png"),
	"bitter_coffee": preload("res://assets/coffee.png"),
	"fresh_shuffle": preload("res://assets/hands.png"),
	"odd_item": preload("res://assets/voucher.png"),
	"even_item": preload("res://assets/atm.png"),
	"prime_number_item": preload("res://assets/statue.png"),
	"fibonacci_sequence_item": preload("res://assets/1up_logo.png"),
}


## Semua item yang ada di game. "effect" dicocokkan di _apply_effect().
static func catalog() -> Array:
	var list: Array = []

	# ----- Combine Card: item utama, bisa ditumpuk sebanyak yang kamu mau -----
	list.append({
		"id": "combine_card",
		"name": "Broken Calc",
		"polarity": UTILITY,
		"price": 8,
		"price_growth": 0,
		"desc": "Sekali pakai: gabungkan maksimal 2 kartu angka untuk satu operand saja.",
		"effect": "digit_plus",
		"amount": 1,
	})

	# ----- Debuff musuh: operand - dan ÷ (sekali pakai, cuma operand + number) -----
	list.append({
		"id": "minus_op_item",
		"name": "Operand Kurang",
		"polarity": DEBUFF_ENEMY,
		"price": 5,
		"desc": "Pakai lalu pilih 1 angka di tangan: HP musuh dikurangi angka itu (40 - 4 -> 36).",
		"effect": "debuff_arm",
		"op": "-",
	})
	list.append({
		"id": "div_op_item",
		"name": "Operand Bagi",
		"polarity": DEBUFF_ENEMY,
		"price": 12,
		"desc": "Pakai lalu pilih 1 angka di tangan: HP musuh dibagi angka itu (40 ÷ 2 -> 20).",
		"effect": "debuff_arm",
		"op": "÷",
	})
	list.append({
		"id": "digit_dagger",
		"name": "Belati Bilangan",
		"polarity": DEBUFF_ENEMY,
		"price": 6,
		"desc": "Potong target ronde 25% sekarang juga (tanpa pilih angka).",
		"effect": "target_percent",
		"amount": 0.25,
	})

	# ----- Buff musuh (risk/reward) -----
	list.append({
		"id": "iron_shield",
		"name": "Unpolished Shield",
		"polarity": BUFF_ENEMY,
		"price": 5,
		"desc": "Target ronde +30%, tapi kamu dapat +3 koin dan +1 kesempatan main.",
		"effect": "target_up_reward",
		"amount": 0.3,
		"coins": 3,
		"plays": 1,
	})

	# ----- Buff pemain -----
	list.append({
		"id": "bitter_coffee",
		"name": "Wet Coffee Ground",
		"polarity": BUFF_SELF,
		"price": 6,
		"desc": "+1 kesempatan main di ronde ini.",
		"effect": "extra_play",
		"amount": 1,
	})
	list.append({
		"id": "fresh_shuffle",
		"name": "Sleight of Hands",
		"polarity": BUFF_SELF,
		"price": 4,
		"desc": "Ganti semua kartu di tangan dengan kartu baru dari deck (gratis).",
		"effect": "refill_hand",
	})
	list.append({
		"id": "odd_item",
		"name": "Oddity",
		"polarity": PERMANENT,
		"permanent": true,
		"price": 10,
		"desc": "Permanen: setiap operand ganjil mendapat +1 value.",
	})
	list.append({
		"id": "even_item",
		"name": "Evenly Shaped Statue",
		"polarity": PERMANENT,
		"permanent": true,
		"price": 10,
		"desc": "Permanen: setiap operand genap mendapat +1 value.",
	})
	list.append({
		"id": "prime_number_item",
		"name": "Prime Minister Statue",
		"polarity": PERMANENT,
		"permanent": true,
		"price": 14,
		"desc": "Permanen: setiap operand bilangan prima mendapat +1 value.",
	})
	list.append({
		"id": "fibonacci_sequence_item",
		"name": "The Fibonacci Sequence",
		"polarity": PERMANENT,
		"permanent": true,
		"price": 18,
		"desc": "Permanen: bonus sebesar jumlah pasangan Fibonacci valid paling kanan. Maksimal dua pasangan diperiksa.",
	})

	return list


static func get_def(id: String) -> Dictionary:
	for d in catalog():
		if d["id"] == id:
			return d
	return {}


static func ids() -> Array[String]:
	var out: Array[String] = []
	for d in catalog():
		out.append(d["id"])
	return out


static func price(id: String) -> int:
	return int(get_def(id).get("price", 5))


static func rarity(id: String) -> String:
	if is_permanent(id) or id == "combine_card" or id == "div_op_item" or id == "digit_dagger":
		return "rare"
	if id == "minus_op_item" or id == "iron_shield" or id == "bitter_coffee":
		return "uncommon"
	return "common"


## Harga item, dengan kenaikan opsional untuk item yang memiliki "price_growth".
static func price_for(id: String, gs: GameState) -> int:
	var d := get_def(id)
	if d.is_empty():
		return 5
	return int(d.get("price", 5)) + int(d.get("price_growth", 0)) * int(gs.item_uses.get(id, 0))


## Harga makin naik tiap dipakai? (dipakai UI untuk kasih keterangan)
static func price_grows(id: String) -> bool:
	return int(get_def(id).get("price_growth", 0)) > 0


static func is_permanent(id: String) -> bool:
	return bool(get_def(id).get("permanent", false))


static func item_name(id: String) -> String:
	return String(get_def(id).get("name", id))


static func polarity_label(id: String) -> String:
	var d := get_def(id)
	return String(POLARITY_LABEL.get(d.get("polarity", UTILITY), "UTIL"))


## Ikon item; null kalau item belum punya ikon di ICON_TEX.
static func item_icon(id: String) -> Texture2D:
	if ICON_TEX.has(id):
		return ICON_TEX[id] as Texture2D
	return null


## Pakai 1 item milik pemain. Item langsung habis kalau efeknya berhasil.
## Mengembalikan {"ok": bool, "text": String} untuk ditampilkan UI.
static func use(id: String, gs: GameState) -> Dictionary:
	if not gs.has_item(id):
		return {"ok": false, "text": "Kamu tidak punya item %s." % item_name(id)}
	var d := get_def(id)
	if d.is_empty():
		return {"ok": false, "text": "Item tidak dikenal: %s" % id}

	# Item debuff "operand + number" (Operand Kurang / Operand Bagi): masuk mode debuff
	# dulu di GameState. Itemnya baru HABIS saat debuff-nya benar-benar dipakai,
	# jadi kalau dibatalkan itemnya tidak terbuang.
	if String(d["effect"]) == "debuff_arm":
		var op := String(d.get("op", "-"))
		if gs.arm_debuff(op, id):
			return {"ok": true, "text": "Item %s dipakai: klik angka di tangan, lalu tekan PAKAI %s." % [
				item_name(id), op]}
		return {"ok": false, "text": "Masih ada debuff yang menunggu - pakai atau batalkan dulu."}

	var res := _apply_effect(d, gs)
	if not res.get("ok", false):
		return res

	gs.note_item_used(id)   # dicatat: harga item ini bisa naik mulai kunjungan shop berikutnya
	gs.remove_item(id)      # SEKALI PAKAI
	return res


static func _apply_effect(d: Dictionary, gs: GameState) -> Dictionary:
	var amount := float(d.get("amount", 0))
	match String(d["effect"]):
		"digit_plus":
			gs.add_digit_limit(int(amount))
			return {"ok": true, "text": "Combine Card dipakai! Batas digit: %d (%s) - angka kartu bisa digabung sampai %s." % [
				gs.max_digits, gs.digit_word(), gs.digit_word()]}
		"target_percent":
			var before := gs.target_score
			gs.set_target(gs.target_score * (1.0 - amount))
			return {"ok": true, "text": "%s dipakai! Target ronde: %d -> %d." % [
				item_name(String(d["id"])), before, gs.target_score]}
		"target_up_reward":
			var before3 := gs.target_score
			gs.set_target(gs.target_score * (1.0 + amount))
			gs.add_coins(int(d.get("coins", 0)))
			gs.add_plays(int(d.get("plays", 0)))
			return {"ok": true, "text": "%s dipakai! Target ronde: %d -> %d, dapat +%d koin & +%d kesempatan main." % [
				item_name(String(d["id"])), before3, gs.target_score,
				int(d.get("coins", 0)), int(d.get("plays", 0))]}
		"extra_play":
			gs.add_plays(int(amount))
			return {"ok": true, "text": "%s dipakai! Kesempatan main sekarang %d." % [
				item_name(String(d["id"])), gs.plays_left]}
		"extra_op":
			var op := String(d.get("op", "+"))
			gs.add_extra_op(op)
			return {"ok": true, "text": "%s dipakai! Operator %s siap dipakai sekali." % [
				item_name(String(d["id"])), op]}
		"refill_hand":
			var n := gs.refill_hand()
			if n == 0:
				return {"ok": false, "text": "Deck sudah habis, tidak ada kartu pengganti."}
			return {"ok": true, "text": "%s dipakai! %d kartu di tangan diganti." % [
				item_name(String(d["id"])), n]}
		_:
			return {"ok": false, "text": "Efek item tidak dikenal."}
