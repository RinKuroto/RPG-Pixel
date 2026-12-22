class_name ForgeUi
extends RefCounted
## Bố cục các bàn rèn (data/forge_ui.json, sửa bằng map editor: "Thiết kế Bàn rèn").
## Có 4 bàn: "enhance" (cường hóa), "socket" (đục lỗ & khảm đá), "wing_craft" (chế tạo cánh), "wing_enhance" (cường hóa cánh).
## Mọi hàm đều nhận giá trị dự phòng: thiếu khoá thì game dùng bố cục vòng mặc định.

const STAGE_SIZE := Vector2(480.0, 256.0)


static func cfg(stage: String) -> Dictionary:
	var all: Variant = DB.forge_ui.get("stages", {})
	if typeof(all) != TYPE_DICTIONARY:
		return {}
	var c: Variant = (all as Dictionary).get(stage, {})
	if typeof(c) != TYPE_DICTIONARY:
		return {}
	return c


static func _vec(v: Variant, fallback: Vector2) -> Vector2:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() >= 2:
		var a: Array = v
		return Vector2(float(a[0]), float(a[1]))
	return fallback


static func center(stage: String, fallback: Vector2) -> Vector2:
	return _vec(cfg(stage).get("center"), fallback)


static func center_size(stage: String, fallback: float) -> float:
	return clampf(float(cfg(stage).get("center_size", fallback)), 40.0, 140.0)


static func slot_size(stage: String, fallback: float) -> float:
	return clampf(float(cfg(stage).get("slot", fallback)), 36.0, 90.0)


## Tâm ô vuông của ô nguyên liệu có khoá `key`; không khai thì trả về fallback.
static func slot_pos(stage: String, key: String, fallback: Vector2) -> Vector2:
	var s: Variant = cfg(stage).get("slots", {})
	if typeof(s) == TYPE_DICTIONARY and (s as Dictionary).has(key):
		return _vec((s as Dictionary)[key], fallback)
	return fallback


static func accent(stage: String, fallback: Color) -> Color:
	var raw := str(cfg(stage).get("accent", ""))
	if raw == "":
		return fallback
	return Color.from_string(raw, fallback)


## "altar" (vòng phép) hoặc "stars" (chòm sao).
static func style(stage: String) -> String:
	return "stars" if str(cfg(stage).get("style", "altar")) == "stars" else "altar"


## Ảnh nền của bàn: đường dẫn khai trong json, hoặc assets/ui/forge_bg_<tên bàn>.png nếu để trống. null nếu chưa có ảnh.
static func background(stage: String) -> Texture2D:
	if stage == "":
		return null
	var path := str(cfg(stage).get("background", ""))
	if path == "":
		path = "ui/forge_bg_" + stage
	return Assets.tex(path)


## true: nối ô giữa tới mọi ô khác ("spokes"); false: dùng danh sách links().
static func uses_spokes(stage: String) -> bool:
	return typeof(cfg(stage).get("links", "spokes")) != TYPE_ARRAY


## Danh sách cặp khoá [[a, b], ...] ("center" là ô giữa). Rỗng nếu dùng spokes.
static func links(stage: String) -> Array:
	var l: Variant = cfg(stage).get("links", "spokes")
	if typeof(l) == TYPE_ARRAY:
		return l
	return []
