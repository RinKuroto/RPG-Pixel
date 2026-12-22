class_name DeathScenes
extends RefCounted
## Cảnh gục: hoạt ảnh gục riêng + cut scene khi người chơi bị quái hạ. Dữ liệu: data/death_scenes.json.
##
## Mỗi cảnh ("scenes"/<id>) có khối "match" để chọn đúng cảnh theo hoàn cảnh (tất cả điều kiện đã khai báo phải khớp):
##   "monster": [id quái]   "rank": ["normal"|"elite"|"chieftain"|"boss"]   "map": [id map]   "dungeon": true/false (mặc định false)
## Có nhiều cảnh cùng khớp thì lấy cảnh cụ thể nhất (theo quái > hạng > map), cộng "priority" nếu có. Cảnh "default" không cần match,
## dùng khi không cảnh nào khớp. Trong phó bản chỉ xét cảnh có "dungeon": true (phó bản không dừng lại cho người chơi xem cảnh dài).
##
## Trường của một cảnh (tất cả tuỳ chọn):
##   anim: "collapse" (ngã quỵ) | "knockback" (bị hất văng rồi ngã) | "spin" (xoay vòng rồi ngã) | "fade" (tan dần như linh hồn)
##         | "shatter" (vỡ vụn) | "none" (đứng yên, dùng cho sprite riêng)        anim_seconds: thời gian hoạt ảnh (giây)
##   sprite: {"path": "characters/{class}_death", "frame_w", "frame_h", "frames", "fps", "row", "scale", "foot_offset"} hoạt ảnh gục bằng
##           hình của bạn, chạy một lần rồi giữ khung cuối. {class} được thay bằng id lớp nhân vật. Không có hình thì dùng anim.
##   slowmo: {"scale": 0.35, "seconds": 0.8}    shake: độ rung màn hình (px)    zoom: phóng to camera vào người chơi (1.0 = không)
##   flash: "#rrggbb" nháy màn hình    dim: {"color": "#rrggbb", "alpha": 0.0-1.0} màn tối dần    bars: true = thanh viền điện ảnh
##   title / title_color / subtitle / title_seconds: dòng chữ lớn    sfx: "sfx/death" (assets/audio/...)
##   beats: [{"who": "narrator"|"player"|"killer"|<tên>, "text": "...", "seconds": giây tự chuyển, "shake", "flash", "color"}]
##   first_only: true = lời thoại chỉ xem một lần (các lần sau chỉ hoạt ảnh + tiêu đề)    skippable: false = không cho bỏ qua
## Văn bản dùng được {player} {monster} {level} {map}.

const ANIMS := ["collapse", "knockback", "spin", "fade", "shatter", "none"]
const RANKS := ["normal", "elite", "chieftain", "boss"]


static func data() -> Dictionary:
	var d: Variant = DB.death_scenes
	return d if typeof(d) == TYPE_DICTIONARY else {}


static func enabled() -> bool:
	return bool(data().get("enabled", true))


static func scenes() -> Dictionary:
	var s: Variant = data().get("scenes", {})
	return s if typeof(s) == TYPE_DICTIONARY else {}


static func scene(id: String) -> Dictionary:
	var s: Variant = scenes().get(id, {})
	return s if typeof(s) == TYPE_DICTIONARY else {}


static func _as_list(v: Variant) -> Array:
	if typeof(v) == TYPE_ARRAY:
		return v
	if typeof(v) == TYPE_STRING and str(v) != "":
		return [str(v)]
	return []


## Điểm khớp của cảnh với hoàn cảnh: -1 nếu không khớp.
static func score(def: Dictionary, info: Dictionary) -> int:
	var m: Variant = def.get("match", {})
	var md: Dictionary = m if typeof(m) == TYPE_DICTIONARY else {}
	if bool(md.get("dungeon", false)) != bool(info.get("dungeon", false)):
		return -1
	var pts := 0
	var mons: Array = _as_list(md.get("monster", []))   # danh sách rỗng = không giới hạn
	if not mons.is_empty():
		if not mons.has(str(info.get("monster", ""))):
			return -1
		pts += 100
	var ranks: Array = _as_list(md.get("rank", []))
	if not ranks.is_empty():
		if not ranks.has(str(info.get("rank", ""))):
			return -1
		pts += 10
	var maps: Array = _as_list(md.get("map", []))
	if not maps.is_empty():
		if not maps.has(str(info.get("map", ""))):
			return -1
		pts += 1
	return pts + int(def.get("priority", 0)) * 1000


## Chọn cảnh phù hợp nhất (điểm cao nhất, hoà thì lấy cảnh khai báo trước). Trả về {"id": id, "def": cảnh}; id rỗng nếu không có cảnh nào.
static func pick(info: Dictionary) -> Dictionary:
	var best_id := ""
	var best := -1
	for k in scenes().keys():
		var sc := score(scene(str(k)), info)
		if sc > best:
			best = sc
			best_id = str(k)
	if best_id == "":
		return {"id": "", "def": {}}
	return {"id": best_id, "def": scene(best_id)}


## Thay {player} {monster} {level} {map} trong văn bản.
static func fmt(text: String, info: Dictionary) -> String:
	var pname := Game.pd.player_name if Game.pd != null else "Bạn"
	return text.replace("{player}", pname).replace("{monster}", str(info.get("name", "kẻ địch"))) \
		.replace("{level}", str(int(info.get("level", 1)))).replace("{map}", str(info.get("map_name", "")))


## Thông tin kẻ hạ gục từ nguồn sát thương (Monster hoặc null).
static func killer_info(src: Node) -> Dictionary:
	var info := {"monster": "", "name": "kẻ địch", "rank": "normal", "level": 1, "pos": Vector2.ZERO, "has_pos": false}
	var m := src as Monster
	if m != null and is_instance_valid(m):
		info["monster"] = m.monster_id
		info["name"] = str(m.def.get("name", m.monster_id))
		info["rank"] = m.rank
		info["level"] = m.level
		info["pos"] = m.global_position
		info["has_pos"] = true
	var w := Game.world
	if w != null:
		var mid: String = w.get_map_id()
		info["map"] = mid
		info["map_name"] = str(DB.maps.get(mid, {}).get("name", mid))
		info["dungeon"] = w.get("defense") != null
	return info


# ------------------------------------------------------------------ hoạt ảnh gục
static func _ease_out(k: float) -> float:
	return 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3.0)


## Tư thế vẽ của người chơi sau t giây kể từ lúc gục. Trả về {"offset", "angle", "scale", "alpha"}.
## sgn: ±1 hướng ngã; dir: hướng bị hất văng (đơn vị).
static func pose(anim: String, t: float, dur: float, sgn: float, dir: Vector2) -> Dictionary:
	var k := clampf(t / maxf(0.2, dur), 0.0, 1.0)
	var off := Vector2.ZERO
	var ang := 0.0
	var sc := Vector2.ONE
	var alpha := 1.0
	match anim:
		"collapse":
			var a := _ease_out(k / 0.6)
			ang = sgn * (PI * 0.5) * a + sgn * sin(clampf(k / 0.6, 0.0, 1.0) * PI) * 0.12
			off = Vector2(sgn * 5.0 * a, 2.0 * a)
			sc = Vector2(1.0, 1.0 - 0.1 * a)
		"knockback":
			var kk := clampf(k / 0.4, 0.0, 1.0)
			off = dir * 38.0 * _ease_out(kk) + Vector2(0.0, -sin(kk * PI) * 16.0)
			ang = (signf(dir.x) if absf(dir.x) > 0.2 else sgn) * (PI * 0.5) * _ease_out(clampf(k / 0.7, 0.0, 1.0))  # ngã theo hướng bị hất (đầu hướng ra xa kẻ đánh)
			sc = Vector2(1.0, 1.0 - 0.08 * kk)
		"spin":
			var kk2 := clampf(k / 0.75, 0.0, 1.0)
			ang = sgn * (TAU + PI * 0.5) * _ease_out(kk2)
			off = Vector2(0.0, -sin(kk2 * PI) * 22.0)
		"fade":
			var e := _ease_out(k)
			off = Vector2(0.0, -30.0 * e)
			alpha = 1.0 - 0.85 * e
			sc = Vector2(1.0 - 0.15 * e, 1.0 + 0.08 * e)
		"shatter":
			if k < 0.12:
				off = Vector2(randf_range(-2.5, 2.5), randf_range(-1.5, 1.5))
			else:
				alpha = 0.0
		_:
			pass
	return {"offset": off, "angle": ang, "scale": sc, "alpha": alpha}
