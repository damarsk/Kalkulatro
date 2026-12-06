extends Node
## Autoload "Sfx": semua bunyi efek di satu tempat.
##
## Cara pakai dari script mana saja:
##     Sfx.play_click()          # bunyi klik tombol
##     Sfx.play("click")         # bunyi lain dari tabel SFX
##
## Tombol tidak perlu disambung satu per satu: setiap node yang masuk ke scene
## tree dan punya signal "pressed" tanpa argumen otomatis diberi bunyi klik.
## Ini mencakup Button, TextureButton, dan tombol yang digambar manual seperti
## MenuCardButton di menu_screen.gd. Tombol yang dibuat saat runtime
## (mis. tombol deck di game_screen.gd) juga ikut terpasang sendiri.
##
## Tombol yang digambar sendiri dan TIDAK memakai signal "pressed"
## (mis. region di shop_screen.gd) harus memanggil Sfx.play_click() manual.

## Ganti path ini dengan suara klik yang lebih pendek kalau sudah ada.
const CLICK := preload("res://audio/sfx/click.wav")
const LEVEL_COMPLETE := preload("res://audio/sfx/level-complete.wav")
const GAME_OVER := preload("res://audio/sfx/game-over.wav")

## Daftar semua sfx proyek. Tambah entri baru di sini.
const SFX := {
	"click": CLICK,
	"level-complete": LEVEL_COMPLETE,
	"game-over": GAME_OVER,
}

const POOL_SIZE := 8        # klik beruntun tidak saling memotong
const CLICK_DB := -6.0      # volume klik (0 dB = sekeras file aslinya)

var _pool: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	_ensure_audio_bus("Sfx")
	_ensure_audio_bus("Music")
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		player.bus = "Sfx"
		add_child(player)
		_pool.append(player)
	get_tree().node_added.connect(_on_node_added)


func _ensure_audio_bus(bus_name: String) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		AudioServer.add_bus()
		bus_index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_index, bus_name)
	AudioServer.set_bus_send(bus_index, "Master")


func play_click() -> void:
	play("click")


## Putar sfx dari tabel SFX. Nama yang tidak ada hanya memunculkan warning,
## jadi sfx yang hilang tidak pernah menghentikan permainan.
func play(id: String, volume_db: float = CLICK_DB) -> void:
	var stream: AudioStream = SFX.get(id, null)
	if stream == null:
		push_warning("Sfx: tidak ada suara bernama '%s'." % id)
		return
	var player := _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = stream
	player.volume_db = volume_db
	player.play()


## Setiap node baru yang punya signal "pressed" tanpa argumen diberi bunyi klik.
func _on_node_added(node: Node) -> void:
	if not _wants_click(node):
		return
	var cb := Callable(self, "play_click")
	if not node.is_connected("pressed", cb):
		node.connect("pressed", cb)


func _wants_click(node: Node) -> bool:
	if not node.has_signal("pressed"):
		return false
	for s in node.get_signal_list():
		if String(s["name"]) == "pressed":
			# Hanya signal tanpa argumen, supaya connect() tidak pernah gagal.
			return (s["args"] as Array).is_empty()
	return false
