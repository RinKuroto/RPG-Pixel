class_name EnvironmentFX
extends Node
## Dựng và điều khiển môi trường của một map (con của World): ánh sáng nền theo giờ, đèn, sương mù, thời tiết, hiệu ứng hậu kỳ.
## Dữ liệu: EnvData.resolve(map_def). Bóng dưới chân cây / nhà / nhân vật do ShadowLayer / Actor vẽ, không phụ thuộc ánh sáng hay đèn.
## Bóng chặn sáng thật của đèn (LightOccluder2D) mặc định TẮT; bật bằng "light_occlusion": true trong environment.json.
##
## Thứ tự lớp: thế giới (CanvasModulate + đèn) < sương (layer 2) < thời tiết (layer 3) < hậu kỳ (layer 4) < HUD (layer 10).
## Chất lượng (EnvData.q_level): 1 nhẹ = ánh sáng + đèn + thời tiết ít hạt + sương phẳng + tối góc; 2 vừa = thêm shader sương, đèn có bóng,
## chỉnh màu; 3 đầy đủ = thêm mờ rìa và phát sáng.

const LIGHT_TEX_SIZE := 128
const FOG_SHADER := "res://shaders/env_fog.gdshader"
const POST_SHADER := "res://shaders/env_post.gdshader"
const VIGNETTE_SHADER := "res://shaders/env_vignette.gdshader"
const PARTICLE_QUALITY := [0.0, 0.4, 0.7, 1.0]

static var _light_tex: GradientTexture2D = null

var world: World = null
var env: Dictionary = {}

var _built: Array = []
var _mod: CanvasModulate = null
var _lights: Array = []
var _player_light: PointLight2D = null
var _pl_base: float = 1.0
var _pl_auto: bool = true
var _pl_radius: float = 130.0
var _fog_rect: ColorRect = null
var _fog_mat: ShaderMaterial = null
var _fog_base: Color = Color.WHITE
var _fog_density: float = 0.0
var _weather: WeatherLayer = null
var _sfx: AudioStreamPlayer = null
var _sfx_path: String = ""
var _ambient: Color = Color.WHITE
var _sun: float = 1.0
var _t: float = 0.0
var _slow: float = 0.0


func setup(w: World) -> void:
	world = w
	rebuild(true)


static func _dict(v: Variant) -> Dictionary:
	return v if typeof(v) == TYPE_DICTIONARY else {}


# ------------------------------------------------------------------ dựng / dọn
func _clear() -> void:
	for n in _built:
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_built.clear()
	_lights.clear()
	_mod = null
	_player_light = null
	_fog_rect = null
	_fog_mat = null
	_weather = null
	if _sfx != null and is_instance_valid(_sfx):
		_sfx.stop()
	_sfx_path = ""


## Dựng lại toàn bộ môi trường từ dữ liệu (đổi chất lượng, bật / tắt bóng...). snap_state: đặt thời tiết ngay, không mờ dần.
func rebuild(snap_state: bool = true) -> void:
	_clear()
	if world == null:
		return
	env = EnvData.resolve(world.map_def)
	world.apply_shadow_settings()
	if not EnvData.enabled():
		return
	_refresh_targets()
	_build_ambient()
	_build_lights()
	_build_player_light()
	_build_fog()
	_build_weather(snap_state)
	_build_post()
	_refresh_targets()
	if _weather != null and snap_state:
		_weather.snap(_weather.target_type, _weather.target_intensity, _weather.target_wind)
	_slow = 0.5


## Tính lại ngay các giá trị đích (GM đổi giờ / thời tiết).
func refresh() -> void:
	_refresh_targets()
	_slow = 0.5


func _camera() -> Camera2D:
	if world != null and world.player != null and is_instance_valid(world.player):
		return world.player.camera
	return null


func _build_ambient() -> void:
	var needs := str(env.get("time", "none")) != "none" or str(env.get("ambient", "")) != "" \
		or str(env.get("tint", "")) != "" or float(env.get("min_light", 0.0)) > 0.0
	if not needs:
		return
	_mod = CanvasModulate.new()
	_mod.color = _ambient
	world.add_child(_mod)
	_built.append(_mod)


static func _get_light_tex() -> GradientTexture2D:
	if _light_tex != null:
		return _light_tex
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.78, 0.78, 0.78, 1), Color(0.28, 0.28, 0.28, 1), Color(0, 0, 0, 1)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = LIGHT_TEX_SIZE
	t.height = LIGHT_TEX_SIZE
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	_light_tex = t
	return t


func _make_light(d: Dictionary, shadows: bool) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _get_light_tex()
	l.color = Color.from_string(str(d.get("color", "#ffd9a0")), Color(1.0, 0.85, 0.63))
	l.texture_scale = clampf(float(d.get("radius", 110.0)), 16.0, 800.0) / (float(LIGHT_TEX_SIZE) * 0.5)
	l.energy = float(d.get("energy", 1.0))
	if shadows:
		l.shadow_enabled = true
		l.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	return l


func _build_lights() -> void:
	var arr: Variant = env.get("lights", [])
	if typeof(arr) != TYPE_ARRAY or (arr as Array).is_empty():
		return
	var root := Node2D.new()
	world.add_child(root)
	_built.append(root)
	var ts := float(world.tile_size)
	var want_shadows := EnvData.q_level() >= 2 and bool(EnvData.data().get("light_occlusion", false))
	var any_shadow := false
	for item in arr:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = EnvData.light_def(item)
		var pos: Variant = d.get("pos", null)
		if typeof(pos) != TYPE_ARRAY or (pos as Array).size() < 2:
			continue
		var sh := want_shadows and bool(d.get("shadows", false))
		var l := _make_light(d, sh)
		l.position = Vector2((float(pos[0]) + 0.5) * ts, (float(pos[1]) + 0.5) * ts)
		root.add_child(l)
		_lights.append({"node": l, "energy": float(d.get("energy", 1.0)), "flicker": clampf(float(d.get("flicker", 0.0)), 0.0, 1.0),
			"day": clampf(float(d.get("day", 0.15)), 0.0, 1.5), "phase": randf() * TAU,
			"radius": clampf(float(d.get("radius", 110.0)), 16.0, 800.0)})
		any_shadow = any_shadow or sh
	if any_shadow:
		_build_occluders(root)


## Các ô chặn sáng (nhà, tường, cây...) gộp theo hàng thành khối chữ nhật để đèn bật "shadows" đổ bóng.
func _build_occluders(root: Node2D) -> void:
	var tiles: Dictionary = world.map_def.get("tiles", {})
	var ts := float(world.tile_size)
	var occ: Dictionary = {}
	for ch in tiles.keys():
		var def: Dictionary = EnvData._as_dict(tiles[ch])
		if EnvData.occludes(str(def.get("name", "")), def):
			occ[str(ch)] = true
	if occ.is_empty():
		return
	for y in world.rows:
		var row: String = world.grid[y]
		var x := 0
		while x < world.cols:
			if occ.has(row[x]):
				var x0 := x
				while x < world.cols and occ.has(row[x]):
					x += 1
				var poly := OccluderPolygon2D.new()
				poly.polygon = PackedVector2Array([Vector2(x0 * ts, y * ts), Vector2(x * ts, y * ts), Vector2(x * ts, (y + 1) * ts), Vector2(x0 * ts, (y + 1) * ts)])
				var node := LightOccluder2D.new()
				node.occluder = poly
				root.add_child(node)
			else:
				x += 1


func _build_player_light() -> void:
	var pl: Variant = env.get("player_light", false)
	if typeof(pl) != TYPE_DICTIONARY or (pl as Dictionary).is_empty():
		return
	if world.player == null or not is_instance_valid(world.player):
		return
	var d: Dictionary = pl
	var l := _make_light(d, false)
	l.position = Vector2(0.0, -10.0)
	world.player.add_child(l)
	_player_light = l
	_pl_base = float(d.get("energy", 0.9))
	_pl_auto = bool(d.get("auto", true))
	_pl_radius = clampf(float(d.get("radius", 130.0)), 16.0, 800.0)
	_built.append(l)


func _build_fog() -> void:
	var f := _dict(env.get("fog", {}))
	_fog_density = clampf(float(f.get("density", 0.0)), 0.0, 1.0)
	if _fog_density <= 0.01:
		return
	var layer := CanvasLayer.new()
	layer.layer = 2
	world.add_child(layer)
	_built.append(layer)
	_fog_base = Color.from_string(str(f.get("color", "#c9d3df")), Color(0.79, 0.83, 0.87))
	_fog_rect = ColorRect.new()
	_fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fog_rect)
	if EnvData.q_level() >= 2 and ResourceLoader.exists(FOG_SHADER):
		var sh := load(FOG_SHADER) as Shader
		if sh != null:
			_fog_mat = ShaderMaterial.new()
			_fog_mat.shader = sh
			var sp := clampf(float(f.get("speed", 0.3)), 0.0, 3.0) * 0.06
			_fog_mat.set_shader_parameter("density", _fog_density)
			_fog_mat.set_shader_parameter("drift", Vector2.from_angle(deg_to_rad(float(f.get("angle", 20.0)))) * sp)
			_fog_mat.set_shader_parameter("cell", clampf(float(f.get("scale", 480.0)), 80.0, 4000.0))
			_fog_rect.material = _fog_mat
	if _fog_mat == null:
		_fog_rect.color = Color(_fog_base.r, _fog_base.g, _fog_base.b, _fog_density * 0.45)


func _build_weather(_snap_state: bool) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	world.add_child(layer)
	_built.append(layer)
	_weather = WeatherLayer.new()
	_weather.quality_factor = float(PARTICLE_QUALITY[clampi(EnvData.q_level(), 0, 3)])
	layer.add_child(_weather)
	_weather.camera = _camera()


func _build_post() -> void:
	var p := _dict(env.get("post", {}))
	var q := EnvData.q_level()
	var vig := clampf(float(p.get("vignette", 0.0)), 0.0, 1.0)
	var blur := clampf(float(p.get("blur", 0.0)), 0.0, 1.0) if q >= 3 else 0.0
	var bloom := clampf(float(p.get("bloom", 0.0)), 0.0, 2.0) if q >= 3 else 0.0
	var sat := clampf(float(p.get("saturation", 1.0)), 0.0, 2.0)
	var con := clampf(float(p.get("contrast", 1.0)), 0.5, 1.5)
	var bri := clampf(float(p.get("brightness", 0.0)), -0.5, 0.5)
	var ta := clampf(float(p.get("tint_amount", 0.0)), 0.0, 1.0)
	var neutral := absf(sat - 1.0) < 0.01 and absf(con - 1.0) < 0.01 and absf(bri) < 0.01 and ta < 0.01 and blur < 0.01 and bloom < 0.01
	var path := ""
	if q >= 2 and not neutral:
		path = POST_SHADER
	elif vig > 0.01:
		path = VIGNETTE_SHADER
	if path == "" or not ResourceLoader.exists(path):
		return
	var sh := load(path) as Shader
	if sh == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 4
	world.add_child(layer)
	_built.append(layer)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("vignette", vig)
	if path == POST_SHADER:
		mat.set_shader_parameter("blur", blur)
		mat.set_shader_parameter("bloom", bloom)
		mat.set_shader_parameter("saturation", sat)
		mat.set_shader_parameter("contrast", con)
		mat.set_shader_parameter("brightness", bri)
		mat.set_shader_parameter("tint", Color.from_string(str(p.get("tint", "#ffffff")), Color.WHITE))
		mat.set_shader_parameter("tint_amount", ta)
	rect.material = mat
	layer.add_child(rect)
	# chất lượng "low" / không có shader hậu kỳ nào khác: shader tối góc không đọc ảnh màn hình


# ------------------------------------------------------------------ cập nhật
## Tính lại các giá trị đích (ánh sáng nền, độ nắng, thời tiết). Gọi lại nửa giây một lần.
func _refresh_targets() -> void:
	_ambient = EnvData.ambient_for(env)
	_sun = EnvData.sun_for(env)
	var tone := _ambient.lerp(Color.WHITE, 0.45)
	if _weather != null:
		var w := EnvData.weather_for(env, world.map_id)
		var inten := float(w["intensity"])
		if str(w["type"]) == "fireflies":
			inten *= clampf(1.0 - _sun * 1.2, 0.0, 1.0)  # đom đóm chỉ ra khi tối
		_weather.set_target(str(w["type"]), inten, float(w["wind"]))
		_weather.tone = tone
		_set_sfx(str(w["sfx"]), str(w["type"]))
	if _fog_rect != null:
		var fc := _fog_base * _ambient.lerp(Color.WHITE, 0.2)
		if _fog_mat != null:
			_fog_mat.set_shader_parameter("fog_color", Color(fc.r, fc.g, fc.b, 1.0))
		else:
			_fog_rect.color = Color(fc.r, fc.g, fc.b, _fog_density * 0.45)


func _set_sfx(path: String, type: String) -> void:
	if path == "" or type == "none":
		if _sfx != null and is_instance_valid(_sfx) and _sfx.playing:
			_sfx.stop()
		return
	if _sfx == null or not is_instance_valid(_sfx):
		_sfx = AudioStreamPlayer.new()
		add_child(_sfx)
		_sfx.finished.connect(_on_sfx_finished)
	if path != _sfx_path:
		var st := Assets.audio(path)
		if st != null and "loop" in st:
			st.set("loop", true)
		_sfx.stream = st
		_sfx_path = path
	if _sfx.stream != null and not _sfx.playing:
		_sfx.play()


func _on_sfx_finished() -> void:
	if _sfx != null and is_instance_valid(_sfx) and _sfx_path != "" and _weather != null and _weather.intensity > 0.02:
		_sfx.play()


func _process(delta: float) -> void:
	if world == null:
		return
	_t += delta
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.5
		_refresh_targets()
	if _mod != null:
		_mod.color = _mod.color.lerp(_ambient, clampf(delta * 2.5, 0.0, 1.0))
	for e in _lights:
		var l: PointLight2D = e["node"]
		if l == null or not is_instance_valid(l):
			continue
		var fl := 1.0
		var amp := float(e["flicker"])
		if amp > 0.0:
			var ph := float(e["phase"])
			fl = 1.0 + amp * (0.5 * sin(_t * 9.0 + ph) + 0.3 * sin(_t * 17.0 + ph * 2.0) + 0.2 * sin(_t * 31.0 + ph * 3.0))
		l.energy = float(e["energy"]) * fl * lerpf(1.0, float(e["day"]), _sun)
	if _player_light != null and is_instance_valid(_player_light):
		_player_light.energy = _pl_base * (lerpf(1.0, 0.1, _sun) if _pl_auto else 1.0)
	if _fog_mat != null and _fog_rect != null:
		var cam := _camera()
		if cam != null:
			_fog_mat.set_shader_parameter("cam", cam.get_screen_center_position())
			_fog_mat.set_shader_parameter("zoom", cam.zoom.x)
		_fog_mat.set_shader_parameter("view_size", _fog_rect.size)
	if _weather != null and _weather.camera == null:
		_weather.camera = _camera()
	if _sfx != null and is_instance_valid(_sfx) and _sfx.playing and _weather != null:
		_sfx.volume_db = linear_to_db(clampf(_weather.intensity, 0.001, 1.0) * 0.8)
