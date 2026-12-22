extends Node
## Nạp assets (hình, âm thanh) theo tên. Nếu file chưa có thì trả về null,
## game sẽ tự vẽ hình tạm (placeholder), nên bạn thay assets dần dần được.
##
## Quy ước đường dẫn (không cần ghi đuôi file, hỗ trợ png / webp / jpg):
##   assets/characters/<tên>.png   nhân vật người chơi
##   assets/monsters/<tên>.png     quái vật
##   assets/npcs/<tên>.png         NPC
##   assets/tiles/<tên_tile>.png   ô nền 32x32
##   assets/icons/<tên>.png        icon vật phẩm / kỹ năng
##   assets/audio/<tên>.ogg        nhạc, âm thanh

const ROOT := "res://assets/"
const IMAGE_EXTS := ["png", "webp", "jpg"]
const AUDIO_EXTS := ["ogg", "wav", "mp3"]

var _tex_cache: Dictionary = {}
var _audio_cache: Dictionary = {}


func tex(rel: String) -> Texture2D:
	if rel == "":
		return null
	if _tex_cache.has(rel):
		return _tex_cache[rel]
	var t: Texture2D = null
	for e in IMAGE_EXTS:
		var p: String = ROOT + rel + "." + e
		if ResourceLoader.exists(p):
			t = load(p) as Texture2D
			break
	_tex_cache[rel] = t
	return t


func audio(rel: String) -> AudioStream:
	if rel == "":
		return null
	# cho phép ghi cả đuôi file, ví dụ "audio/bgm_village.ogg"
	var base := rel.get_basename() if rel.get_extension() in AUDIO_EXTS else rel
	if _audio_cache.has(base):
		return _audio_cache[base]
	var s: AudioStream = null
	for e in AUDIO_EXTS:
		var p: String = ROOT + base + "." + e
		if ResourceLoader.exists(p):
			s = load(p) as AudioStream
			break
	_audio_cache[base] = s
	return s


## Font dùng cho chữ vẽ trong thế giới (tên, sát thương...). Đặt font hỗ trợ tiếng Việt
## vào assets/fonts/main.ttf (hoặc main.otf) để thay font mặc định.
var _font: Font = null
var _font_checked: bool = false


func font() -> Font:
	if not _font_checked:
		_font_checked = true
		for e in ["ttf", "otf", "woff2"]:
			var p: String = ROOT + "fonts/main." + e
			if ResourceLoader.exists(p):
				_font = load(p) as Font
				break
	return _font if _font != null else ThemeDB.fallback_font


## Hướng: 0 = xuống, 1 = trái, 2 = phải, 3 = lên
func dir_from_vector(v: Vector2, fallback: int = 0) -> int:
	if v.length() < 0.01:
		return fallback
	if absf(v.x) > absf(v.y):
		return 2 if v.x > 0.0 else 1
	return 0 if v.y > 0.0 else 3


## Vẽ sprite sheet cho nhân vật / quái / NPC. Trả về true nếu đã vẽ được.
## spec là dictionary trong file JSON, ví dụ:
##   {"path": "characters/warrior", "frame_w": 32, "frame_h": 48,
##    "walk_frames": 4, "fps": 8, "dir_rows": [0, 1, 2, 3], "scale": 1.0, "tint": "#c79bff"}   (tint = nhuộm màu, tuỳ chọn)
## Sheet: mỗi hàng là một hướng (xuống, trái, phải, lên), mỗi cột là một khung hình.
## Cột 0 là đứng yên; khi di chuyển sẽ chạy các cột 0..walk_frames-1.
## Gốc toạ độ của thực thể là CHÂN nhân vật, sprite được căn giữa-đáy tại đó.
func draw_sprite(ci: CanvasItem, spec: Dictionary, dir: int, time: float, moving: bool, flash: bool = false, alpha: float = 1.0) -> bool:
	var t := tex(str(spec.get("path", "")))
	if t == null:
		return false
	var fw := int(spec.get("frame_w", t.get_width()))
	var fh := int(spec.get("frame_h", t.get_height()))
	if fw <= 0 or fh <= 0:
		return false
	var cols := maxi(1, floori(float(t.get_width()) / float(fw)))
	var rows := maxi(1, floori(float(t.get_height()) / float(fh)))
	var walk_frames := clampi(int(spec.get("walk_frames", 1)), 1, cols)
	var fps := float(spec.get("fps", 8))
	var frame := 0
	if moving and walk_frames > 1:
		frame = int(time * fps) % walk_frames
	var dir_rows: Array = spec.get("dir_rows", [0, 1, 2, 3])
	var row := clampi(int(dir_rows[clampi(dir, 0, dir_rows.size() - 1)]), 0, rows - 1)
	var sc := float(spec.get("scale", 1.0))
	var size := Vector2(fw, fh) * sc
	var dst := Rect2(Vector2(-size.x * 0.5, -size.y + float(spec.get("foot_offset", 0))), size)
	var src := Rect2(frame * fw, row * fh, fw, fh)
	var cut := clampf(float(spec.get("crop_frac", 0.0)), 0.0, 0.8)  # chỉ vẽ phần trên của khung (người cưỡi ngồi: giấu chân)
	if cut > 0.0:
		src.size.y = float(fh) * (1.0 - cut)
		dst.size.y = size.y * (1.0 - cut)
	var col := Color(1.0, 1.0, 1.0, alpha)
	if spec.has("tint"):  # nhuộm màu sprite (quái Thủ lĩnh dùng để khác loài gốc dù chung hình)
		col = Color.from_string(str(spec["tint"]), Color.WHITE)
		col.a = alpha
	if flash:
		col = Color(2.0, 2.0, 2.0, alpha)
	ci.draw_texture_rect_region(t, dst, src, col)
	return true


# ------------------------------------------------------------------ hoạt ảnh theo trạng thái (quái, thú cưng, đồng hành, NPC, thú cưỡi)
## Ngoài sheet chính ("path": cột 0 đứng yên + chu kỳ đi bộ), mỗi thực thể có thể có thêm các sheet riêng cho từng TRẠNG THÁI,
## đặt cạnh sheet chính theo tên  <path>_<trạng thái>.png  (ví dụ monsters/wolf_attack.png). Trạng thái nào có sheet thì dùng, không có thì
## quay về sheet chính, nên vẽ tới đâu chạy tới đó.
##   idle, walk   lặp liên tục khi đứng yên / di chuyển (thay cột 0 và chu kỳ đi bộ của sheet chính)
##   talk         lặp khi NPC đang nói chuyện với bạn
##   open, active   rương đồ khi bảng Kho đồ mở (phát một lần, giữ khung cuối) / đá dịch chuyển đã chạm (lặp)
##   attack, cast, hurt, die, dash   phát một lần (dash lặp) khi đánh, niệm chiêu, trúng đòn, gục, lao tới
##   <id chiêu>, <id chiêu>_cast, <id chiêu>_dash   hoạt ảnh riêng của một chiêu (ưu tiên hơn attack / cast / dash chung)
## Cách xếp sheet giống sheet chính: mỗi HÀNG một hướng (xuống, trái, phải, lên), mỗi CỘT một khung. Sheet chỉ có MỘT hàng thì dùng cho mọi hướng
## (vẽ nhìn sang phải, hướng trái được lật tự động). Số khung mặc định = số cột; khối "anims" của sprite chỉnh từng trạng thái:
##   "anims": {"attack": {"frames": 6, "fps": 14, "hit_frame": 3, "frame_w": 64, "frame_h": 64, "loop": false, "scale": 1.0, "foot_offset": 0,
##             "sheet": "monsters/wolf_bite", "dir_rows": [0,1,2,3], "flip_left": true, "hold": 0.8}}
const STATE_FPS := {"idle": 6.0, "talk": 6.0, "attack": 12.0, "cast": 10.0, "hurt": 12.0, "die": 10.0, "dash": 12.0}
const LOOP_STATES := ["idle", "walk", "talk", "dash", "active"]


## Cấu hình đã xử lý của một trạng thái (sheet <path>_<state>.png hoặc "anims"[state]["sheet"]); {} nếu chưa có ảnh.
func state_cfg(spec: Dictionary, st: String) -> Dictionary:
	var base := str(spec.get("path", ""))
	var a: Dictionary = {}
	var anims: Variant = spec.get("anims", {})
	if anims is Dictionary and (anims as Dictionary).get(st) is Dictionary:
		a = (anims as Dictionary)[st]
	var rel := str(a.get("sheet", (base + "_" + st) if base != "" else ""))
	var t := tex(rel)
	if t == null:
		return {}
	var fw := int(a.get("frame_w", spec.get("frame_w", t.get_width())))
	var fh := int(a.get("frame_h", spec.get("frame_h", t.get_height())))
	if fw <= 0 or fh <= 0:
		return {}
	var cols := maxi(1, floori(float(t.get_width()) / float(fw)))
	var rows := maxi(1, floori(float(t.get_height()) / float(fh)))
	var frames := clampi(int(a.get("frames", cols)), 1, cols)
	var def_fps: float = float(spec.get("fps", 8)) if st == "walk" else float(STATE_FPS.get(st, 12.0))
	var fps := maxf(1.0, float(a.get("fps", def_fps)))
	var hit_frame := clampi(int(a.get("hit_frame", 0)), 0, frames - 1)
	return {
		"tex": t, "fw": fw, "fh": fh, "rows": rows, "frames": frames, "fps": fps,
		"loop": bool(a.get("loop", st in LOOP_STATES)),
		"dir_rows": a.get("dir_rows", spec.get("dir_rows", [0, 1, 2, 3])),
		"scale": float(a.get("scale", spec.get("scale", 1.0))),
		"foot": float(a.get("foot_offset", spec.get("foot_offset", 0))),
		"flip_left": bool(a.get("flip_left", true)),
		"duration": float(frames) / fps,
		"hit_time": float(hit_frame) / fps,  # giây tính từ lúc bắt đầu tới khung "hit_frame" (0 = đòn trúng ngay, không chờ)
		"hold": maxf(0.0, float(a.get("hold", 0.8))),  # giây giữ xác sau khi gục xong (die)
		"tint": str(spec.get("tint", "")),
	}


## Thông tin ngắn của một trạng thái để lên lịch: {"duration", "hit_time", "loop", "hold"} hoặc {} nếu chưa có sheet.
func anim_info(spec: Dictionary, st: String) -> Dictionary:
	if st == "" or spec.is_empty():
		return {}
	var c := state_cfg(spec, st)
	if c.is_empty():
		return {}
	return {"duration": c["duration"], "hit_time": c["hit_time"], "loop": c["loop"], "hold": c["hold"]}


## Vẽ thực thể: nếu đang ở trạng thái st (attack, cast, hurt, die, talk, tên chiêu...) thì dùng sheet của nó (st_t = giây từ lúc bắt đầu);
## còn lại dùng sheet "walk" / "idle" nếu có, không thì sheet chính (draw_sprite). Trả về true nếu đã vẽ được.
func draw_entity(ci: CanvasItem, spec: Dictionary, dir: int, time: float, moving: bool, st: String = "", st_t: float = 0.0,
		flash: bool = false, alpha: float = 1.0) -> bool:
	if spec.is_empty():
		return false
	if st != "":
		var c := state_cfg(spec, st)
		if not c.is_empty():
			_draw_state(ci, c, dir, st_t, flash, alpha)
			return true
	var base := "walk" if moving else "idle"
	var cb := state_cfg(spec, base)
	if not cb.is_empty():
		_draw_state(ci, cb, dir, time, flash, alpha)
		return true
	if draw_sprite(ci, spec, dir, time, moving, flash, alpha):
		return true
	if moving:  # chưa có sheet chính lẫn sheet walk: tạm dùng sheet idle (nếu có)
		var ci2 := state_cfg(spec, "idle")
		if not ci2.is_empty():
			_draw_state(ci, ci2, dir, time, flash, alpha)
			return true
	return false


func _draw_state(ci: CanvasItem, c: Dictionary, dir: int, t: float, flash: bool, alpha: float) -> void:
	var n := int(c["frames"])
	var fi := int(maxf(0.0, t) * float(c["fps"]))
	fi = fi % n if bool(c["loop"]) else mini(fi, n - 1)
	var fw := int(c["fw"])
	var fh := int(c["fh"])
	var rows := int(c["rows"])
	var row := 0
	var flip := false
	if rows <= 1:  # một hàng duy nhất: dùng cho mọi hướng, hướng trái thì lật
		flip = dir == 1 and bool(c["flip_left"])
	else:
		var dr: Array = c["dir_rows"]
		row = clampi(int(dr[clampi(dir, 0, dr.size() - 1)]), 0, rows - 1) if not dr.is_empty() else 0
	var size := Vector2(fw, fh) * float(c["scale"])
	var dst := Rect2(Vector2(-size.x * 0.5, -size.y + float(c["foot"])), size)
	if flip:  # chiều rộng âm = lật ngang quanh chính vị trí đó
		dst.size.x = -dst.size.x
	var col := Color(1.0, 1.0, 1.0, alpha)
	if str(c["tint"]) != "":
		col = Color.from_string(str(c["tint"]), Color.WHITE)
		col.a = alpha
	if flash:
		col = Color(2.0, 2.0, 2.0, alpha)
	ci.draw_texture_rect_region(c["tex"], dst, Rect2(fi * fw, row * fh, fw, fh), col)


## Hoạt ảnh phát MỘT lần rồi giữ khung cuối (hoạt ảnh gục). spec: {"path": "characters/{class}_death", "frame_w", "frame_h", "frames", "fps",
## "row" (hàng cố định) hoặc "dir_rows" (hàng theo hướng), "scale", "foot_offset"}. t = số giây kể từ lúc bắt đầu. Trả về true nếu đã vẽ.
func draw_anim_once(ci: CanvasItem, spec: Dictionary, dir: int, t: float, alpha: float = 1.0) -> bool:
	var tx := tex(str(spec.get("path", "")))
	if tx == null:
		return false
	var fw := int(spec.get("frame_w", tx.get_width()))
	var fh := int(spec.get("frame_h", tx.get_height()))
	if fw <= 0 or fh <= 0:
		return false
	var cols := maxi(1, floori(float(tx.get_width()) / float(fw)))
	var rows := maxi(1, floori(float(tx.get_height()) / float(fh)))
	var frames := clampi(int(spec.get("frames", cols)), 1, cols)
	var frame := mini(frames - 1, int(maxf(0.0, t) * float(spec.get("fps", 8))))
	var row := 0
	if spec.has("row"):
		row = clampi(int(spec["row"]), 0, rows - 1)
	elif spec.has("dir_rows"):
		var dr: Array = spec["dir_rows"]
		if not dr.is_empty():
			row = clampi(int(dr[clampi(dir, 0, dr.size() - 1)]), 0, rows - 1)
	var sc := float(spec.get("scale", 1.0))
	var size := Vector2(fw, fh) * sc
	var dst := Rect2(Vector2(-size.x * 0.5, -size.y + float(spec.get("foot_offset", 0))), size)
	ci.draw_texture_rect_region(tx, dst, Rect2(frame * fw, row * fh, fw, fh), Color(1, 1, 1, alpha))
	return true
