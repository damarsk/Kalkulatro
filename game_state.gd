class_name GameState
extends RefCounted
## Logika inti game. Tidak tahu apa-apa soal tampilan (UI).
## UI cukup memanggil fungsi di sini dan mendengarkan signal.

signal state_changed          # dipancarkan tiap ada perubahan -> UI refresh
signal round_won
signal round_lost

# ---------- PENGATURAN (diisi dari main.gd / Inspector) ----------
var hand_size := 5            # jumlah kartu angka di tangan
var max_plays := 2            # "Kesempatan main" dasar
var max_rerolls := 3          # "Kesempatan ganti angka"
var max_digits := 1           # batas digit operand saat ini; Combine Card memberi satu digit ekstra

# ---------- DEBUFF - dan ÷ : SEKARANG ITEM SEKALI PAKAI, BUKAN OPERATOR EKSPRESI ----------
# Cara pakai: pakai item "Operand Kurang" / "Operand Bagi", lalu pilih angka dari kartu
# di tangan. Efeknya cuma operand + number:
#     musuh 40, pakai "-" dengan angka 4  -> musuh 36
#     musuh 40, pakai "÷" dengan angka 2  -> musuh 20
var sub_debuff_multiplier := 1.0   # HP musuh - (angka yang dipilih x ini)

# Operator EKSPRESI SKOR (yang tampil di field). "-" dan "÷" tidak di sini lagi,
# keduanya jadi item debuff. "%" hanya muncul kalau dibeli di shop.
var all_operators: Array[String] = ["+", "×"]
# Ekspresi dimulai dengan dua pemakaian penjumlahan; perkalian hanya dari shop.
var base_operators: Array[String] = ["+", "+"]

# ---------- STATUS RUN ----------
var coins := 999999
var deck: Array[int] = []         # SEMUA kartu milik pemain (bertambah lewat shop)
var extra_ops := {}               # operator dari shop, SEKALI PAKAI. contoh {"×": 1, "%": 2}
var items: Array[String] = []     # item consumable yang dimiliki (bisa menumpuk)
var permanent_items: Array[String] = [] # item permanen unik, tidak bisa ditumpuk
var item_uses := {}               # berapa kali tiap item sudah dipakai (buat harga yang naik)

# ---------- STATUS RONDE ----------
var total_score := 0
var target_score := 0
var round_start_target := 0       # HP musuh di awal ronde (batas debuff pembagian)
var plays_left := 0
var rerolls_left := 0
var round_active := false         # true selama ronde masih berjalan
var banked_plays := 0             # kesempatan main ekstra yang DISIMPAN (dipakai kapan saja)
var plays_used := 0               # berapa kali main sudah dipakai di ronde ini
var draw_pile: Array[int] = []    # sisa kartu di deck (belum ditarik) pada ronde ini
var discard_pile: Array[int] = [] # kartu yang sudah terpakai/dibuang (TIDAK kembali di ronde ini)
var hand: Array[int] = []         # kartu di tangan, contoh [3, 7, 0, 5, 2]
var used: Array[bool] = []        # apakah kartu ke-i sedang dipilih di ekspresi
var tokens: Array = []            # ekspresi saat ini
# isi tokens: {"type": "num", "idx": 0, "value": 3}  atau  {"type": "op", "value": "+"}

# ---------- MODE DEBUFF ITEM ( - dan ÷ ) ----------
var debuff_op := ""               # "" = tidak sedang debuff; "-" / "÷" = lagi pilih angka
var debuff_cards: Array[int] = [] # indeks kartu di tangan yang dipilih untuk debuff
var debuff_item_id := ""          # item yang HABIS kalau debuff-nya jadi dipakai
var boss_class := 0
var boss_is_last := false
var boss_parity := -1 # -1 bebas, 0 genap, 1 ganjil
var boss_value_penalty := 0.8
var boss_hide_cards := false


# =====================================================
#  RUN BARU, DECK, OPERATOR
# =====================================================
## Dipanggil saat pemain menekan MULAI. Deck default: angka 0-9 masing-masing 1 kartu.
func new_run() -> void:
	coins = 999999
	extra_ops = {}
	items.clear()
	permanent_items.clear()
	item_uses.clear()
	banked_plays = 0
	total_score = 0
	target_score = 0
	round_start_target = 0
	plays_left = 0
	rerolls_left = 0
	plays_used = 0
	round_active = false
	draw_pile.clear()
	discard_pile.clear()
	hand.clear()
	used.clear()
	tokens.clear()
	debuff_op = ""
	debuff_cards.clear()
	debuff_item_id = ""
	deck.clear()
	for d in 10:
		deck.append(d)


func add_card_to_deck(digit: int) -> void:
	deck.append(digit)    # masuk ke deck mulai ronde berikutnya


## +1 slot kartu. Kalau sedang di tengah ronde, langsung dapat 1 kartu dari deck (jika masih ada).
func add_hand_slot() -> void:
	hand_size += 1
	if not hand.is_empty():
		var c := _draw_card()
		if c >= 0:
			hand.append(c)
			used.append(false)
	state_changed.emit()


## +1 kesempatan ganti angka (permanen, dan langsung bisa dipakai).
func add_reroll() -> void:
	max_rerolls += 1
	rerolls_left += 1
	state_changed.emit()


## Beli operator dari shop: SEKALI PAKAI (habis setelah dipakai di hitungan).
func add_extra_op(op: String) -> void:
	extra_ops[op] = int(extra_ops.get(op, 0)) + 1
	state_changed.emit()


func owns_operator(op: String) -> bool:
	return base_operators.has(op) or int(extra_ops.get(op, 0)) > 0


# Berapa kali operator ini sudah dipakai di ekspresi saat ini
func _used_count(op: String) -> int:
	var n := 0
	for t in tokens:
		if t["type"] == "op" and t["value"] == op:
			n += 1
	return n


## Sisa pemakaian operator ini di ekspresi saat ini.
## (1 jika operator bawaan) + (jumlah operator sekali-pakai dari shop) - (yang sudah dipakai)
func ops_available(op: String) -> int:
	var total := base_operators.count(op) + int(extra_ops.get(op, 0))
	return total - _used_count(op)


# =====================================================
#  BATAS DIGIT & ITEM
# =====================================================
## Combine Card memberi izin memakai satu digit tambahan pada satu operand.
func add_digit_limit(n: int) -> void:
	max_digits = maxi(1, 1 + n)
	state_changed.emit()


## Nama batas digit sekarang, buat ditampilkan ke pemain.
func digit_word() -> String:
	match max_digits:
		1:
			return "satuan"
		2:
			return "puluhan"
		3:
			return "ratusan"
		4:
			return "ribuan"
		_:
			return "%d digit" % max_digits


func add_item(id: String) -> void:
	items.append(id)      # consumable: 1 entri = 1 pemakaian
	state_changed.emit()


func add_permanent_item(id: String) -> bool:
	if permanent_items.has(id):
		return false
	permanent_items.append(id)
	state_changed.emit()
	return true


func has_permanent_item(id: String) -> bool:
	return permanent_items.has(id)


func remove_permanent_item(id: String) -> bool:
	var i := permanent_items.find(id)
	if i < 0:
		return false
	permanent_items.remove_at(i)
	state_changed.emit()
	return true


## Catat berapa kali sebuah item sudah dipakai (dipakai untuk harga yang naik,
## mis. Combine Card makin mahal tiap kali dipakai).
func note_item_used(id: String) -> void:
	item_uses[id] = int(item_uses.get(id, 0)) + 1


func remove_item(id: String) -> bool:
	var i := items.find(id)
	if i < 0:
		return false
	items.remove_at(i)
	state_changed.emit()
	return true


func item_count(id: String) -> int:
	var n := 0
	for it in items:
		if it == id:
			n += 1
	return n


func has_item(id: String) -> bool:
	return items.has(id)


func add_coins(n: int) -> void:
	coins += n
	state_changed.emit()


# =====================================================
#  RONDE
# =====================================================
func start_round(new_target: int, bonus_plays: int = 0) -> void:
	target_score = new_target
	round_start_target = new_target
	total_score = 0
	# Kesempatan main = dasar + yang TERSIMPAN dari ronde/kelas sebelumnya + bonus ronde ini
	plays_left = max_plays + banked_plays + bonus_plays
	plays_used = 0
	rerolls_left = max_rerolls
	debuff_op = ""                    # mode debuff tidak dibawa ke ronde berikutnya
	debuff_cards.clear()
	debuff_item_id = ""
	round_active = true
	boss_parity = -1
	boss_hide_cards = boss_is_last or boss_class == 3
	if boss_class == 2 or boss_is_last:
		boss_parity = randi_range(0, 1)
	_draw_hand()
	state_changed.emit()


## Ubah target ronde di tengah permainan (dipakai item debuff/buff musuh).
## Target tidak pernah turun di bawah 10, dan kalau skormu sudah cukup -> ronde langsung menang.
func set_target(v: float) -> void:
	target_score = maxi(10, roundi(v))
	state_changed.emit()
	_check_round_end()


func add_plays(n: int) -> void:
	plays_left += n
	state_changed.emit()


## Simpan kesempatan main ekstra (mis. hadiah tiap 2 musuh). Tersimpan sampai dipakai,
## walau ronde/kelas sudah ganti.
func add_banked_play(n: int) -> void:
	banked_plays += n
	state_changed.emit()


## Hitung sisa kesempatan main ekstra yang BELUM dipakai, biar dibawa ke ronde berikutnya.
## Kesempatan dasar (max_plays) tetap hilang tiap ronde; yang sama-sama ekstra ikut tersimpan.
func _charge_banked_play() -> void:
	# Kesempatan dasar dipakai lebih dulu; selebihnya diambil dari simpanan.
	if plays_used > max_plays and banked_plays > 0:
		banked_plays -= 1


## Cek menang/kalah. Dipanggil setelah skor, jatah main, atau target berubah.
func _check_round_end() -> void:
	if not round_active:
		return
	if total_score >= target_score:
		round_active = false
		round_won.emit()
	elif plays_left <= 0 or hand.is_empty():
		round_active = false
		round_lost.emit()


func _draw_hand() -> void:
	hand.clear()
	used.clear()
	tokens.clear()
	draw_pile = deck.duplicate()
	draw_pile.shuffle()
	discard_pile.clear()
	for i in hand_size:
		var c := _draw_card()
		if c < 0:
			break
		hand.append(c)
		used.append(false)


## Ambil 1 kartu dari deck. Kartu terbuang TIDAK dikocok ulang: kalau deck habis, tidak ada kartu lagi.
func _draw_card() -> int:
	if draw_pile.is_empty():
		return -1
	return draw_pile.pop_back()


# =====================================================
#  AKSI PEMAIN
# =====================================================
## Ganti kartu yang TIDAK dipilih dengan kartu baru dari deck.
## Kalau sisa deck lebih sedikit dari kartu yang mau diganti, sebagian saja yang terganti.
func reroll() -> bool:
	if rerolls_left <= 0:
		return false
	var olds: Array[int] = []
	for i in hand.size():
		if not used[i]:
			var c := _draw_card()
			if c < 0:
				break         # deck habis
			olds.append(hand[i])
			hand[i] = c
	if olds.is_empty():
		return false          # tidak ada yang terganti, kesempatan tidak terpakai
	discard_pile.append_array(olds)
	rerolls_left -= 1
	state_changed.emit()
	return true


## Ganti SELURUH kartu di tangan dengan kartu baru dari deck, TANPA memakai kesempatan ganti.
## Dipakai item (mis. "Kocok Tangan"). Mengembalikan jumlah kartu yang terganti.
func refill_hand() -> int:
	var olds: Array[int] = []
	for i in hand.size():
		var c := _draw_card()
		if c < 0:
			break
		olds.append(hand[i])
		hand[i] = c
		used[i] = false
	if olds.is_empty():
		return 0
	discard_pile.append_array(olds)
	tokens.clear()
	state_changed.emit()
	return olds.size()


# =====================================================
#  DEBUFF ITEM ( - dan ÷ ): cuma operand + number dari kartu tangan
# =====================================================
## Dipanggil saat item debuff dipakai. Itemnya BELUM habis di sini - baru habis kalau
## debuff-nya benar-benar di-PAKAI, jadi batal tidak membuang item.
func arm_debuff(op: String, item_id: String) -> bool:
	if not round_active or debuff_op != "" or not has_item(item_id):
		return false
	debuff_op = op
	debuff_item_id = item_id
	debuff_cards.clear()
	state_changed.emit()
	return true


func debuff_active() -> bool:
	return debuff_op != ""


## Pilih / lepas kartu angka buat debuff (boleh beberapa kartu, dibatasi max_digits).
func debuff_toggle_card(idx: int) -> void:
	if debuff_op == "" or idx < 0 or idx >= hand.size():
		return
	if boss_parity >= 0 and hand[idx] % 2 != boss_parity:
		return
	if debuff_cards.has(idx):
		debuff_cards.erase(idx)
	elif debuff_cards.size() < max_digits:
		debuff_cards.append(idx)
	state_changed.emit()


## Angka yang sedang dipilih (0 kalau belum ada kartu yang dipilih)
func debuff_value() -> int:
	if debuff_cards.is_empty():
		return 0
	var s := ""
	for idx in debuff_cards:
		s += str(hand[idx])
	return int(s)


func debuff_label() -> String:
	if debuff_op == "":
		return ""
	if debuff_cards.is_empty():
		return "%s ?" % debuff_op
	return "%s %d" % [debuff_op, debuff_value()]


func debuff_cancel() -> void:
	debuff_op = ""
	debuff_item_id = ""
	debuff_cards.clear()
	state_changed.emit()


## PAKAI debuff: HP musuh dipotong ( - ) atau dibagi ( ÷ ) sesuai angka yang dipilih.
## Item yang dipakai HABIS. Kalau HP musuh jadi <= skormu, ronde langsung menang.
func apply_debuff() -> Dictionary:
	if debuff_op == "":
		return {"ok": false, "text": "Tidak ada debuff yang menunggu."}
	if not round_active:
		return {"ok": false, "text": "Ronde sudah selesai."}
	var value := debuff_value()
	if value <= 0:
		return {"ok": false, "text": "Klik kartu angka di tangan dulu."}

	var hp_before := target_score
	var hp_new := float(target_score)
	if debuff_op == "÷":
		hp_new = hp_new / float(value)
	else:
		hp_new -= float(value) * sub_debuff_multiplier
	target_score = maxi(1, roundi(hp_new))

	var note := "DEBUFF %s%d: HP musuh %d -> %d" % [debuff_op, value, hp_before, target_score]
	note_item_used(debuff_item_id)
	remove_item(debuff_item_id)
	debuff_op = ""
	debuff_item_id = ""
	debuff_cards.clear()
	state_changed.emit()
	_check_round_end()
	return {"ok": true, "text": note, "hp_before": hp_before, "hp_after": target_score}


func add_number(idx: int) -> void:
	if idx < 0 or idx >= hand.size() or used[idx]:
		return
	if boss_parity >= 0 and hand[idx] % 2 != boss_parity:
		return
	# Kartu bertumpuk jadi satu bilangan (1 lalu 2 -> 12), dibatasi max_digits
	var n := _trailing_digits()
	if n >= max_digits:
		return
	# Cegah "0" diikuti digit lain (05 tidak ada gunanya)
	if n == 1 and tokens.back()["value"] == 0:
		return
	used[idx] = true
	tokens.append({"type": "num", "idx": idx, "value": hand[idx]})
	if _trailing_digits() >= max_digits:
		max_digits = 1
	state_changed.emit()


func add_operator(op: String) -> void:
	if tokens.is_empty() or tokens.back()["type"] == "op":
		return
	if ops_available(op) <= 0:
		return
	tokens.append({"type": "op", "value": op})
	max_digits = 1
	state_changed.emit()


func backspace() -> void:
	if tokens.is_empty():
		return
	var last = tokens.pop_back()
	if last["type"] == "num":
		used[last["idx"]] = false
	state_changed.emit()


## Lepas satu kartu tertentu dari ekspresi (klik kartu yang sudah dipakai).
## Token dirapikan supaya tidak menyisakan operator menggantung.
func remove_number(idx: int) -> bool:
	for i in range(tokens.size() - 1, -1, -1):
		var t = tokens[i]
		if t["type"] == "num" and int(t["idx"]) == idx:
			tokens.remove_at(i)
			if idx >= 0 and idx < used.size():
				used[idx] = false
			_sanitize_tokens()
			state_changed.emit()
			return true
	return false


func _sanitize_tokens() -> void:
	while not tokens.is_empty() and tokens[0]["type"] == "op":
		tokens.remove_at(0)
	var i := 1
	while i < tokens.size():
		if tokens[i]["type"] == "op" and tokens[i - 1]["type"] == "op":
			tokens.remove_at(i)
		else:
			i += 1
	if not tokens.is_empty() and tokens[tokens.size() - 1]["type"] == "op":
		tokens.remove_at(tokens.size() - 1)


func clear_expression() -> void:
	for t in tokens:
		if t["type"] == "num":
			used[t["idx"]] = false
	tokens.clear()
	state_changed.emit()


# Berapa kartu angka berurutan di ujung ekspresi
func _trailing_digits() -> int:
	var n := 0
	for i in range(tokens.size() - 1, -1, -1):
		if tokens[i]["type"] == "num":
			n += 1
		else:
			break
	return n


# Gabungkan kartu berurutan jadi satu bilangan. Hasil: [12, "+", 3, "×", 5]
func _build_parts() -> Array:
	var parts: Array = []
	var digits := ""
	for t in tokens:
		if t["type"] == "num":
			digits += str(t["value"])
		else:
			parts.append(int(digits))
			digits = ""
			parts.append(t["value"])
	if digits != "":
		parts.append(int(digits))
	return parts


func get_expression_text() -> String:
	var display := PackedStringArray()
	for part in _build_parts():
		display.append(str(part))
	return " ".join(display)


# =====================================================
#  HITUNG
# =====================================================
## Mengembalikan {"ok": bool, "value": float, "error": String}
## Urutan: × ÷ % dihitung lebih dulu daripada + -  (seperti matematika biasa)
func evaluate() -> Dictionary:
	if tokens.is_empty():
		return {"ok": false, "error": "Ekspresi masih kosong."}
	if tokens.back()["type"] != "num":
		return {"ok": false, "error": "Ekspresi harus diakhiri angka."}

	var original_parts := _build_parts()
	var fibonacci_bonus := _fibonacci_bonus(original_parts)
	var parts := _apply_permanent_operand_bonuses(original_parts)
	var nums: Array[float] = [float(parts[0])]
	var low_ops: Array[String] = []        # operator + atau - yang menunggu

	var i := 1
	while i < parts.size():
		var op: String = parts[i]
		var rhs := float(parts[i + 1])
		if op == "+" or op == "-":
			low_ops.append(op)
			nums.append(rhs)
		else:
			var lhs: float = nums.pop_back()
			if op == "×":
				nums.append(lhs * rhs)
			else:
				if rhs == 0.0:
					return {"ok": false, "error": "Tidak bisa dibagi dengan 0!"}
				if op == "÷":
					nums.append(lhs / rhs)
				else:  # "%"  sisa bagi
					nums.append(fmod(lhs, rhs))
		i += 2

	var result := nums[0]
	for k in low_ops.size():
		if low_ops[k] == "+":
			result += nums[k + 1]
		else:
			result -= nums[k + 1]
	result += fibonacci_bonus

	return {"ok": true, "value": result, "error": "", "fibonacci_bonus": fibonacci_bonus}


func _apply_permanent_operand_bonuses(source_parts: Array) -> Array:
	var adjusted := source_parts.duplicate()
	for i in range(0, adjusted.size(), 2):
		var original_value := int(adjusted[i])
		var value := original_value
		if permanent_items.has("odd_item") and original_value % 2 != 0:
			value += 1
		if permanent_items.has("even_item") and original_value % 2 == 0:
			value += 1
		if permanent_items.has("prime_number_item") and _is_prime(original_value):
			value += 1
		adjusted[i] = value
	return adjusted


func _is_prime(value: int) -> bool:
	if value < 2:
		return false
	for divisor in range(2, int(sqrt(float(value))) + 1):
		if value % divisor == 0:
			return false
	return true


func _fibonacci_bonus(parts: Array) -> int:
	if not permanent_items.has("fibonacci_sequence_item"):
		return 0
	const FIBONACCI_VALUES: Array[int] = [0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144]
	var bonus := 0
	# Periksa maksimal dua pasangan terakhir; pasangan valid paling kanan yang dipilih.
	var pair_count := maxi(0, floori(float(parts.size() - 1) / 2.0))
	var first_pair := maxi(0, pair_count - 2) * 2
	for i in range(first_pair, parts.size() - 2, 2):
		if String(parts[i + 1]) != "+":
			continue
		var left := int(parts[i])
		var right := int(parts[i + 2])
		var sum := left + right
		if FIBONACCI_VALUES.has(left) and FIBONACCI_VALUES.has(right) and FIBONACCI_VALUES.has(sum):
			bonus = sum
	return bonus


## Dipanggil tombol "MULAI HITUNG"
func play() -> Dictionary:
	if not round_active or plays_left <= 0:
		return {"ok": false, "error": "Ronde sudah selesai."}
	var res := evaluate()
	if not res["ok"]:
		return res

	var gained := roundi(res["value"])   # skor = hasil ekspresi
	if boss_class == 1 or boss_is_last:
		gained = roundi(float(gained) * boss_value_penalty)

	total_score = maxi(0, total_score + gained)   # skor tidak pernah minus
	plays_left -= 1
	plays_used += 1
	_charge_banked_play()                          # kesempatan ekstra yang dipakai dipotong dari simpanan

	# Catatan: "-" dan "÷" BUKAN bagian dari hitungan skor. Keduanya jadi item debuff
	# sekali pakai (lihat arm_debuff() / apply_debuff() di bagian bawah file).

	# Operator dari shop yang terpakai HABIS (operator bawaan tidak berkurang)
	for op in extra_ops.keys():
		var spend := maxi(0, _used_count(String(op)) - base_operators.count(String(op)))
		if spend > 0:
			extra_ops[op] = maxi(0, int(extra_ops.get(op, 0)) - spend)

	# Kartu yang dipakai dibuang, lalu diganti kartu dari deck (kalau deck sudah habis, slotnya hilang)
	var spent: Array[int] = []
	var slots: Array[int] = []
	for t in tokens:
		if t["type"] == "num":
			spent.append(hand[t["idx"]])
			slots.append(t["idx"])
	discard_pile.append_array(spent)

	var gone: Array[int] = []
	for idx in slots:
		var c := _draw_card()
		if c >= 0:
			hand[idx] = c
			used[idx] = false
		else:
			gone.append(idx)
	gone.sort()
	gone.reverse()
	for idx in gone:
		hand.remove_at(idx)
		used.remove_at(idx)
	tokens.clear()

	res["base"] = gained
	res["gained"] = gained
	state_changed.emit()

	# Pemberian koin diurus main.gd (beda NPC / boss)
	_check_round_end()
	return res
