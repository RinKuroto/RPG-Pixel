extends Node
## Cơ sở dữ liệu game: đọc toàn bộ file JSON trong res://data/
## Muốn thêm quái / vật phẩm / kỹ năng / NPC / nhiệm vụ / bản đồ: chỉ cần sửa file JSON.

var config: Dictionary = {}
var classes: Dictionary = {}
var skills: Dictionary = {}
var items: Dictionary = {}
var monsters: Dictionary = {}
var monster_skills: Dictionary = {}  ## kỹ năng của Boss / quái Tinh Anh: id -> định nghĩa
var npcs: Dictionary = {}
var quests: Dictionary = {}
var maps: Dictionary = {}
var qualities: Dictionary = {}  ## phẩm chất trang bị: id -> {name, color, rank}
var stat_rules: Dictionary = {}  ## luật chỉ số trang bị (data/stat_rules.json), xem ItemGen
var forge: Dictionary = {}  ## luật cường hóa + đục lỗ / khảm đá (data/forge.json), xem Forge
var wings: Dictionary = {}  ## Cánh: chế tạo, cường hóa, 6 loại (data/wings.json), xem Wings
var forge_ui: Dictionary = {}  ## bố cục các bàn rèn: ô nguyên liệu, nền, chòm sao (data/forge_ui.json), xem ForgeUi
var pets: Dictionary = {}  ## thú cưng: id -> định nghĩa (data/pets.json), xem Companions và Pet
var mounts: Dictionary = {}  ## thú cưỡi: id -> định nghĩa (data/mounts.json), xem Companions
var dungeons: Dictionary = {}  ## phó bản: id -> định nghĩa (data/dungeons.json), xem Dungeons và DefenseMode
var death_scenes: Dictionary = {}  ## cảnh gục (data/death_scenes.json), xem DeathScenes và DeathScene
var story_scenes: Dictionary = {}  ## cảnh cốt truyện (data/story_scenes.json), xem StoryScenes và StoryScene
var environment: Dictionary = {}  ## môi trường: chu kỳ ngày đêm, preset, loại đèn (data/environment.json), xem EnvData và EnvironmentFX
var appearance: Dictionary = {}  ## diện mạo nhân vật: bộ phận cơ thể, loại đồ hình tạm, mặc định (data/appearance.json), xem Appearance và Paperdoll


func _ready() -> void:
	config = _load_json("res://data/config.json")
	classes = _load_json("res://data/classes.json")
	skills = _load_json("res://data/skills.json")
	items = _load_json("res://data/items.json")
	monsters = _load_json("res://data/monsters.json")
	monster_skills = _load_json("res://data/monster_skills.json")
	npcs = _load_json("res://data/npcs.json")
	quests = _load_json("res://data/quests.json")
	qualities = _load_json("res://data/qualities.json")
	stat_rules = _load_json("res://data/stat_rules.json")
	forge = _load_json("res://data/forge.json")
	wings = _load_json("res://data/wings.json")
	forge_ui = _load_json("res://data/forge_ui.json")
	pets = _load_json("res://data/pets.json")
	mounts = _load_json("res://data/mounts.json")
	dungeons = _load_json("res://data/dungeons.json")
	death_scenes = _load_json("res://data/death_scenes.json")
	story_scenes = _load_json("res://data/story_scenes.json")
	environment = _load_json("res://data/environment.json")
	appearance = _load_json("res://data/appearance.json")
	_load_maps()


func cfg(key: String, default_value: Variant = null) -> Variant:
	return config.get(key, default_value)


func item(id: String) -> Dictionary:
	return items.get(id, {})


func item_name(id: String) -> String:
	return str(items.get(id, {}).get("name", id))


## id phẩm chất của vật phẩm ("white", "blue"...); "" nếu vật phẩm không có phẩm chất (thuốc, nguyên liệu).
## quality: phẩm chất riêng của món đồ (instance "q", do quái roll lúc rơi). Để trống thì lấy phẩm chất
## mặc định của vật phẩm trong items.json (cửa hàng, rương, bảng GM, trang bị khởi đầu...).
func quality_id(item_id: String, quality: String = "") -> String:
	if quality != "" and qualities.has(quality):
		return quality
	var q := str(items.get(item_id, {}).get("quality", ""))
	return q if qualities.has(q) else ""


func quality_name(item_id: String, quality: String = "") -> String:
	return str(qualities.get(quality_id(item_id, quality), {}).get("name", ""))


## Hạng 0 (thấp nhất) -> hạng cao nhất trong qualities.json (hiện là 5, Đỏ); -1 nếu không có phẩm chất.
func quality_rank(item_id: String, quality: String = "") -> int:
	var q := quality_id(item_id, quality)
	return int(qualities[q].get("rank", 0)) if q != "" else -1


## Màu phẩm chất; trắng nếu vật phẩm không có phẩm chất.
func quality_color(item_id: String, quality: String = "") -> Color:
	var q := quality_id(item_id, quality)
	if q == "":
		return Color.WHITE
	return Color.from_string(str(qualities[q].get("color", "#ffffff")), Color.WHITE)


# ------------------------------------------------------------------ phẩm chất của một instance (món đồ cụ thể)
## Các hàm *_of nhận thẳng instance {"id", "q"?, ...}: phẩm chất lấy từ "q" (roll lúc rơi) nếu có,
## không thì lấy phẩm chất mặc định của vật phẩm. Dùng cho mọi chỗ hiển thị / tính chỉ số một món cụ thể.
func quality_id_of(inst: Dictionary) -> String:
	return quality_id(str(inst.get("id", "")), str(inst.get("q", "")))


func quality_name_of(inst: Dictionary) -> String:
	return quality_name(str(inst.get("id", "")), str(inst.get("q", "")))


func quality_rank_of(inst: Dictionary) -> int:
	return quality_rank(str(inst.get("id", "")), str(inst.get("q", "")))


func quality_color_of(inst: Dictionary) -> Color:
	return quality_color(str(inst.get("id", "")), str(inst.get("q", "")))


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Thiếu file dữ liệu: " + path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Không mở được file: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("File JSON sai cú pháp: " + path)
		return {}
	return parsed


func _load_maps() -> void:
	var dir := DirAccess.open("res://data/maps")
	if dir == null:
		push_error("Thiếu thư mục res://data/maps")
		return
	for fname in dir.get_files():
		if fname.ends_with(".json"):
			maps[fname.get_basename()] = _load_json("res://data/maps/" + fname)
