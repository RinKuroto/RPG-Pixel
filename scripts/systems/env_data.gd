class_name EnvData
extends RefCounted
## Môi trường của map: ánh sáng nền (chu kỳ ngày đêm), đèn, bóng đổ, sương mù, thời tiết, hiệu ứng hậu kỳ.
## Dữ liệu chung: data/environment.json (chu kỳ ngày, preset, loại đèn). Mỗi map có khối "env" riêng, ghép theo thứ tự:
##   DEFAULT_ENV <- default_preset <- preset của map <- phần map tự khai báo.
##
## Khối "env" của map (tất cả tuỳ chọn):
##   preset: id trong environment.json "presets"
##   time: "none" (dùng "ambient" cố định) | "cycle" (theo đồng hồ, xem day_minutes) | số giờ 0-24 (cố định giờ đó)
##   ambient: màu ánh sáng nền khi time = "none" ("#ffffff" = sáng bình thường, tối hơn = tối đi)   tint: màu nhân thêm   min_light: sàn sáng 0-1
##   fog: {density 0-1, color, speed, scale (px mỗi "đám mây"), angle (hướng trôi, độ)}
##   weather: {type: none|rain|snow|storm|fireflies|embers|random, intensity 0-1, wind -1..1, sfx, random:[{type, weight, intensity}], period_minutes}
##   post: {vignette, blur, bloom, saturation, contrast, brightness, tint, tint_amount}   (hậu kỳ bằng shader)
##   shadows: {enabled, alpha, color}   Bóng chỉ nằm DƯỚI CHÂN (cây, nhà, bia mộ, nhân vật), không theo mặt trời hay đèn (xem ShadowLayer, Actor).
##     Khoá cũ angle / sweep / length không còn tác dụng, có thể xoá.
##   player_light: {radius, energy, color, auto}  (false = không có)   lights: [{type, pos [ô x, ô y], color, radius, energy, flicker, day, shadows, height (độ cao đèn, ô)}]
## Ô nền có thể khai báo "shadow": số hoặc {"height", "shape": "blob"|"block"} (dạng vệt bóng dưới chân: blob = bầu dục cho cây / bia, block = vệt dọc chân nhà / tường;
## height chỉ làm vệt blob to / nhỏ hơn) và "occlude": true/false (chặn ánh sáng đèn, chỉ dùng khi bật light_occlusion trong environment.json).

const QUALITIES := ["off", "low", "medium", "high"]
const WEATHER_TYPES := ["none", "rain", "snow", "storm", "fireflies", "embers"]
const SHAPES := ["blob", "block"]

const DEFAULT_ENV := {
	"time": "none",
	"ambient": "",
	"tint": "",
	"min_light": 0.0,
	"fog": {"density": 0.0, "color": "#c9d3df", "speed": 0.3, "scale": 480.0, "angle": 20.0},
	"weather": {"type": "none", "intensity": 0.6, "wind": 0.0},
	"post": {"vignette": 0.0, "blur": 0.0, "bloom": 0.0, "saturation": 1.0, "contrast": 1.0, "brightness": 0.0, "tint": "#ffffff", "tint_amount": 0.0},
	"shadows": {"enabled": false, "alpha": 0.28, "color": "#0c1022"},
	"player_light": false,
	"lights": [],
}

## GM ép tạm (không lưu): giờ (-1 = theo map), thời tiết ("" = theo map), chất lượng ("" = theo environment.json), bóng (-1 theo map, 0 tắt, 1 bật).
static var gm_hour: float = -1.0
static var gm_weather: String = ""
static var gm_quality: String = ""
static var gm_shadows: int = -1

static var _curve_cache: Array = []
static var _curve_ready: bool = false


static func data() -> Dictionary:
	var d: Variant = DB.environment
	return d if typeof(d) == TYPE_DICTIONARY else {}


static func _as_dict(v: Variant) -> Dictionary:
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func quality() -> String:
	var q := gm_quality if gm_quality != "" else str(data().get("quality", "high"))
	return q if QUALITIES.has(q) else "high"


## 0 = tắt, 1 = nhẹ, 2 = vừa, 3 = đầy đủ.
static func q_level() -> int:
	return QUALITIES.find(quality())


static func enabled() -> bool:
	return bool(data().get("enabled", true)) and q_level() > 0


static func deep_merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for k in over.keys():
		var ov: Variant = over[k]
		if typeof(ov) == TYPE_DICTIONARY and typeof(out.get(k)) == TYPE_DICTIONARY:
			out[k] = deep_merge(out[k], ov)
		elif typeof(ov) == TYPE_DICTIONARY or typeof(ov) == TYPE_ARRAY:
			out[k] = ov.duplicate(true)
		else:
			out[k] = ov
	return out


## env đã ghép đầy đủ của một map.
static func resolve(map_def: Dictionary) -> Dictionary:
	var me := _as_dict(map_def.get("env", {}))
	var presets := _as_dict(data().get("presets", {}))
	var out: Dictionary = DEFAULT_ENV.duplicate(true)
	var dflt := str(data().get("default_preset", "clear"))
	if presets.has(dflt):
		out = deep_merge(out, _as_dict(presets[dflt]))
	var pname := str(me.get("preset", dflt))
	if pname != dflt and presets.has(pname):
		out = deep_merge(out, _as_dict(presets[pname]))
	out = deep_merge(out, me)
	out["preset"] = pname
	return out


# ------------------------------------------------------------------ giờ và ánh sáng nền
static func _curve() -> Array:
	if _curve_ready:
		return _curve_cache
	var out: Array = []
	var raw: Variant = data().get("day_curve", [])
	if typeof(raw) == TYPE_ARRAY:
		for e in raw:
			if typeof(e) == TYPE_DICTIONARY and (e as Dictionary).has("hour"):
				out.append(e)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["hour"]) < float(y["hour"]))
	_curve_cache = out
	_curve_ready = true
	return out


## Giờ trong game (0-24) theo env của map; -1 nếu map không dùng giờ ("time": "none").
static func hour_of(env: Dictionary) -> float:
	var t: Variant = env.get("time", "none")
	if typeof(t) == TYPE_STRING:
		if str(t) != "cycle":
			return -1.0
		if gm_hour >= 0.0:
			return fposmod(gm_hour, 24.0)
		var start := float(data().get("start_hour", 9.0))
		var mins := float(data().get("day_minutes", 24.0))
		if mins <= 0.0:
			return fposmod(start, 24.0)
		return fposmod(start + Time.get_unix_time_from_system() / (mins * 60.0) * 24.0, 24.0)
	if typeof(t) == TYPE_INT or typeof(t) == TYPE_FLOAT:
		return fposmod(float(t), 24.0)
	return -1.0


## Màu ánh sáng nền và độ nắng (0-1) tại một giờ, nội suy giữa các mốc "day_curve".
static func day_state(hour: float) -> Dictionary:
	var c := _curve()
	if c.is_empty():
		return {"ambient": Color.WHITE, "sun": 1.0}
	var n := c.size()
	var h := fposmod(hour, 24.0)
	var a: Dictionary = c[n - 1]
	var b: Dictionary = c[0]
	var ha := float(a["hour"]) - 24.0
	var hb := float(b["hour"])
	for i in n:
		var cur: Dictionary = c[i]
		if float(cur["hour"]) <= h:
			a = cur
			ha = float(cur["hour"])
			if i + 1 < n:
				b = c[i + 1]
				hb = float(b["hour"])
			else:
				b = c[0]
				hb = float(c[0]["hour"]) + 24.0
	var k := clampf((h - ha) / maxf(0.001, hb - ha), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var ca := Color.from_string(str(a.get("ambient", "#ffffff")), Color.WHITE)
	var cb := Color.from_string(str(b.get("ambient", "#ffffff")), Color.WHITE)
	return {"ambient": ca.lerp(cb, k), "sun": lerpf(float(a.get("sun", 1.0)), float(b.get("sun", 1.0)), k)}


static func luminance(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


## Màu ánh sáng nền hiện tại (nhân với toàn bộ thế giới; trắng = không đổi).
static func ambient_for(env: Dictionary) -> Color:
	var col := Color.WHITE
	var hr := hour_of(env)
	if hr >= 0.0:
		col = day_state(hr)["ambient"]
	elif str(env.get("ambient", "")) != "":
		col = Color.from_string(str(env["ambient"]), Color.WHITE)
	var tint := str(env.get("tint", ""))
	if tint != "":
		col = col * Color.from_string(tint, Color.WHITE)
	var ml := clampf(float(env.get("min_light", 0.0)), 0.0, 1.0)
	if ml > 0.0:
		col = Color(maxf(col.r, ml), maxf(col.g, ml), maxf(col.b, ml), 1.0)
	col.a = 1.0
	return col


## Độ nắng 0-1: ban ngày 1, ban đêm 0. Map ánh sáng cố định thì lấy theo độ sáng của màu nền.
static func sun_for(env: Dictionary) -> float:
	var hr := hour_of(env)
	if hr >= 0.0:
		return clampf(float(day_state(hr)["sun"]), 0.0, 1.0)
	return clampf(luminance(ambient_for(env)), 0.0, 1.0)


# ------------------------------------------------------------------ thời tiết
## Thời tiết đang áp dụng: {"type", "intensity", "wind", "sfx"}. "random" chọn theo đồng hồ thật nên mọi máy cùng thấy một thời tiết.
static func weather_for(env: Dictionary, map_id: String) -> Dictionary:
	var w := _as_dict(env.get("weather", {}))
	var out := {"type": str(w.get("type", "none")), "intensity": clampf(float(w.get("intensity", 0.6)), 0.0, 1.0),
		"wind": clampf(float(w.get("wind", 0.0)), -1.0, 1.0), "sfx": str(w.get("sfx", ""))}
	if str(out["type"]) == "random":
		out["type"] = "none"
		var table: Variant = w.get("random", [])
		if typeof(table) == TYPE_ARRAY and not (table as Array).is_empty():
			var period := maxf(1.0, float(w.get("period_minutes", 10.0))) * 60.0
			var bucket := int(floor(Time.get_unix_time_from_system() / period))
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%s:%d" % [map_id, bucket])
			var total := 0.0
			for e in table:
				if typeof(e) == TYPE_DICTIONARY:
					total += maxf(0.0, float((e as Dictionary).get("weight", 1.0)))
			var r := rng.randf() * total
			for e in table:
				if typeof(e) != TYPE_DICTIONARY:
					continue
				var ed: Dictionary = e
				r -= maxf(0.0, float(ed.get("weight", 1.0)))
				if r <= 0.0:
					out["type"] = str(ed.get("type", "none"))
					if ed.has("intensity"):
						out["intensity"] = clampf(float(ed["intensity"]), 0.0, 1.0)
					if ed.has("wind"):
						out["wind"] = clampf(float(ed["wind"]), -1.0, 1.0)
					break
	if gm_weather != "":
		out["type"] = gm_weather
	if not WEATHER_TYPES.has(str(out["type"])):
		out["type"] = "none"
	if q_level() <= 0:
		out["type"] = "none"
	return out


# ------------------------------------------------------------------ bóng đổ
static func shadow_info(env: Dictionary) -> Dictionary:
	var s := _as_dict(env.get("shadows", {}))
	var on := bool(s.get("enabled", false))
	if gm_shadows == 0:
		on = false
	elif gm_shadows == 1:
		on = true
	if not enabled():
		on = false
	return {"enabled": on, "alpha": clampf(float(s.get("alpha", 0.28)), 0.0, 0.9),
		"color": Color.from_string(str(s.get("color", "#0c1022")), Color(0.05, 0.06, 0.13))}


## Bóng của một loại ô: {"height": độ dài (ô), "shape": "blob" | "block"}; height 0 = không đổ bóng.
static func shadow_def(tname: String, def: Dictionary) -> Dictionary:
	if def.has("shadow"):
		var v: Variant = def["shadow"]
		if typeof(v) == TYPE_DICTIONARY:
			return {"height": maxf(0.0, float((v as Dictionary).get("height", 1.0))), "shape": str((v as Dictionary).get("shape", "blob"))}
		if typeof(v) == TYPE_BOOL:
			return {"height": 1.0 if bool(v) else 0.0, "shape": "blob"}
		return {"height": maxf(0.0, float(v)), "shape": "block" if bool(def.get("solid", false)) and not ("tree" in tname) else "blob"}
	var tiles := _as_dict(data().get("shadow_tiles", {}))
	for k in tiles.keys():
		if str(k) in tname:
			var e := _as_dict(tiles[k])
			return {"height": maxf(0.0, float(e.get("height", 1.0))), "shape": str(e.get("shape", "blob"))}
	return {"height": 0.0, "shape": "blob"}


## Ô này có chặn ánh sáng của đèn bật "shadows" không.
static func occludes(tname: String, def: Dictionary) -> bool:
	if def.has("occlude"):
		return bool(def["occlude"])
	var names: Variant = data().get("occluder_tiles", [])
	if typeof(names) == TYPE_ARRAY:
		for n in names:
			if str(n) in tname:
				return true
	return false


## Định nghĩa đèn đầy đủ: lấy mặc định từ "light_types" theo "type", phần của đèn ghi đè lên.
static func light_def(l: Dictionary) -> Dictionary:
	var types := _as_dict(data().get("light_types", {}))
	return deep_merge(_as_dict(types.get(str(l.get("type", "")), {})), l)
