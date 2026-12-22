class_name ShadowLayer
extends Node2D
## Bóng DƯỚI CHÂN của vật thể trên map: cây, bia mộ, nhà, tường... Mỗi vật chỉ có MỘT vệt bóng cố định sát chân,
## KHÔNG phụ thuộc mặt trời, giờ trong ngày hay đèn. (Bóng dưới chân nhân vật do Actor vẽ, cùng màu và độ đậm với lớp này.)
##
## Vật đổ bóng là ô có "shadow" (EnvData.shadow_def):
##  - shape "blob" (cây, bia mộ): vệt bầu dục dưới chân ô. "height" chỉ làm vệt to / nhỏ hơn một chút.
##  - shape "block" (nhà, tường): vệt bo tròn dọc chân khối. Các ô block liền nhau gộp thành một vệt; ô block nằm trên một ô block khác
##    không có vệt riêng, chỉ hàng dưới cùng của khối có (nên nhà nhiều tầng chỉ có một vệt ở chân).
## Lớp này nằm giữa lớp nền và lớp vật thể của TileLayer (z -9) nên vệt luôn nằm dưới cây / nhà.
##
## Vẽ một lần khi dựng map, chia khối CHUNK x CHUNK ô để Godot bỏ qua khối ngoài màn hình. Đổi màu / độ đậm hay bật tắt chỉ cần refresh().

const CHUNK := 16  ## số ô mỗi cạnh một khối vẽ
const SEGS := 18  ## số đỉnh của vệt bầu dục


## Một khối vẽ: giữ các đa giác bóng của vùng CHUNK x CHUNK ô, vẽ giao lại cho ShadowLayer.paint.
class ShadowChunk:
	extends Node2D
	var layer: Variant = null
	var polys: Array = []

	func _draw() -> void:
		if layer != null:
			layer.paint(self, polys)


var world: World = null

var _chunks: Array = []
var _alpha: float = 0.0
var _col: Color = Color(0.05, 0.06, 0.13)


func setup(w: World) -> void:
	world = w
	z_index = -9
	_build()
	refresh()


## Đọc lại màu / độ đậm từ World và vẽ lại (đổi cấu hình bóng, bật tắt bóng bằng GM).
func refresh() -> void:
	if world == null:
		return
	_alpha = world.shadow_alpha
	_col = world.shadow_color
	visible = _alpha > 0.0 and not _chunks.is_empty()
	for c in _chunks:
		(c as Node2D).queue_redraw()


## ShadowChunk gọi khi vẽ.
func paint(cv: Node2D, polys: Array) -> void:
	var col := Color(_col.r, _col.g, _col.b, minf(_alpha, 0.85))
	for p in polys:
		var pts: PackedVector2Array = p
		cv.draw_colored_polygon(pts, col)


# ------------------------------------------------------------------ dựng bóng
func _build() -> void:
	for c in _chunks:
		(c as Node).queue_free()
	_chunks.clear()
	var ts := float(world.tile_size)
	var tiles: Dictionary = world.map_def.get("tiles", {})
	var defs: Dictionary = {}  ## ký tự ô -> {"h": độ cao, "k": 0 không bóng | 1 blob | 2 block}
	var kind: Array = []  ## mỗi hàng một PackedByteArray: 0 / 1 / 2 như trên
	var hgt: Array = []  ## mỗi hàng một PackedFloat32Array: độ cao của ô
	for y in world.rows:
		var row: String = world.grid[y]
		var kr := PackedByteArray()
		kr.resize(world.cols)
		var hr := PackedFloat32Array()
		hr.resize(world.cols)
		for x in mini(world.cols, row.length()):
			var ch := row[x]
			if not defs.has(ch):
				var def: Dictionary = EnvData._as_dict(tiles.get(ch, {}))
				var sd: Dictionary = EnvData.shadow_def(str(def.get("name", "")), def)
				var h := float(sd["height"])
				var k := 0
				if h > 0.0:
					k = 2 if str(sd["shape"]) == "block" else 1
				defs[ch] = {"h": h, "k": k}
			var e: Dictionary = defs[ch]
			kr[x] = int(e["k"])
			hr[x] = float(e["h"])
		kind.append(kr)
		hgt.append(hr)

	var buckets: Dictionary = {}
	for y in world.rows:
		var kr: PackedByteArray = kind[y]
		var hr: PackedFloat32Array = hgt[y]
		var x := 0
		while x < world.cols:
			var k := int(kr[x])
			if k == 1:
				_add(buckets, x, y, _blob(x, y, float(hr[x]), ts))
				x += 1
			elif k == 2 and not _block_at(kind, x, y + 1):
				var x0 := x
				while x < world.cols and int(kr[x]) == 2 and not _block_at(kind, x, y + 1):
					x += 1
				_add(buckets, x0, y, _base(x0, x, y, ts))
			else:
				x += 1

	for key in buckets.keys():
		var chunk := ShadowChunk.new()
		chunk.layer = self
		chunk.polys = buckets[key]
		add_child(chunk)
		_chunks.append(chunk)


func _block_at(kind: Array, x: int, y: int) -> bool:
	if y < 0 or y >= kind.size():
		return false
	var kr: PackedByteArray = kind[y]
	return x >= 0 and x < kr.size() and int(kr[x]) == 2


func _add(buckets: Dictionary, tx: int, ty: int, poly: PackedVector2Array) -> void:
	var key := Vector2i(floori(float(tx) / float(CHUNK)), floori(float(ty) / float(CHUNK)))
	if not buckets.has(key):
		buckets[key] = []
	(buckets[key] as Array).append(poly)


## Vệt bầu dục dưới chân cây / bia mộ ở ô (x, y).
func _blob(x: int, y: int, h: float, ts: float) -> PackedVector2Array:
	var rx := ts * clampf(0.26 + 0.13 * h, 0.3, 0.6)
	var c := Vector2((float(x) + 0.5) * ts, (float(y) + 0.88) * ts)
	var pts := PackedVector2Array()
	for k in SEGS:
		var a := TAU * float(k) / float(SEGS)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * rx * 0.45))
	return pts


## Vệt bo tròn dọc chân một đoạn khối từ ô x0 tới x1 (không gồm x1) ở hàng y: nhô ra dưới chân khoảng một phần tư ô.
func _base(x0: int, x1: int, y: int, ts: float) -> PackedVector2Array:
	var xa := float(x0) * ts - ts * 0.08
	var xb := float(x1) * ts + ts * 0.08
	var cy := float(y + 1) * ts + ts * 0.04
	var ry := ts * 0.2
	var cap := minf(ry * 1.6, (xb - xa) * 0.5)
	var half := int(SEGS * 0.5)
	var pts := PackedVector2Array()
	for k in range(half + 1):  # nửa phải: từ trên xuống dưới
		var a := -PI * 0.5 + PI * float(k) / float(half)
		pts.append(Vector2(xb - cap + cos(a) * cap, cy + sin(a) * ry))
	for k in range(half + 1):  # nửa trái: từ dưới lên trên
		var a := PI * 0.5 + PI * float(k) / float(half)
		pts.append(Vector2(xa + cap + cos(a) * cap, cy + sin(a) * ry))
	return pts
