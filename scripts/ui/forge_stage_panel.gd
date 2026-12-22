class_name ForgeStagePanel
extends PanelContainer
## Khung chung cho bảng Cường hóa (EnhancePanel) và Đục lỗ & khảm đá (SocketPanel).
## Bên trái: lưới ô chọn trang bị (đang mặc + trong túi, góc xanh = đang mặc). Bên phải: "bàn rèn" (ForgeStage) có ô trang bị ở giữa,
## nguyên liệu / lỗ khảm xếp quanh, lớp hiệu ứng ForgeFx phủ lên trên; bên dưới là thông tin, tỉ lệ và nút thao tác.
## Lớp con ghi đè: _panel_title, _accent, _listed, _center_caption, _build_stage (tạo ô vòng ngoài bằng _add_ring),
## _build_info (điền _info), _on_selection_changed, _extra_signature, _on_reveal.
## Bảng có chế độ riêng không cần chọn trang bị (chế tạo cánh): ghi đè thêm _custom_view / _build_custom_stage / _build_custom_info
## và thêm nút vào _head (hàng nút phía trên bàn rèn, tự ẩn khi trống).
## Hoạt ảnh: logic (tiêu nguyên liệu, tung xúc xắc) chạy ngay khi bấm nút; giao diện giữ ở trạng thái cũ (_busy) cho tới khi hoạt ảnh lộ kết quả.
## Cấu hình: data/config.json -> "forge_anim": {"enabled", "speed"}. Bố cục, nền, màu: data/forge_ui.json (xem ForgeUi), lớp con khai _stage_id().

const COL_OK := Color(0.55, 1.0, 0.6)
const COL_BAD := Color(1.0, 0.5, 0.45)
const COL_DIM := Color(0.7, 0.75, 0.85)
const COLUMNS := 6
const SLOT := 44.0
const GAP := 4.0
const MIN_SLOTS := 24
const GRID_ROWS := 9
const STAGE_SIZE := Vector2(480.0, 256.0)
const STAGE_CENTER := Vector2(240.0, 120.0)
const RING_RX := 186.0
const RING_RY := 88.0
const CENTER_SQ := 84.0
const MAT_SQ := 50.0

var npc: NPC = null

var _sel_key: String = ""  ## "eq:<ô>" hoặc "inv:<chỉ số>" của món đang chọn
var _title: Label = null
var _caption: Label = null
var _wallet: Label = null
var _grid: GridContainer = null
var _head: HBoxContainer = null  ## hàng nút phía trên bàn rèn (ví dụ chọn chế độ); ẩn khi không có nút
var _stage: ForgeStage = null
var _center: ForgeSlot = null
var _fx: ForgeFx = null
var _info: VBoxContainer = null
var _result: Label = null
var _result_text: String = ""
var _result_col: Color = Color.WHITE
var _ring: Array = []
var _has_entries: bool = false
var _sig: int = 0
var _busy: bool = false  ## đang phát hoạt ảnh: giao diện giữ nguyên, chặn thao tác
var _pend: Dictionary = {}  ## kết quả lần thử vừa rồi, hiện ra khi hoạt ảnh xong: {"text", "col", ...}


func _init() -> void:
	custom_minimum_size = Vector2(820.0, 520.0)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var head := HBoxContainer.new()
	_title = UIKit.label("", 16, UIKit.COL_GOLD)
	head.add_child(_title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_wallet = UIKit.label("", 14, UIKit.COL_GOLD)
	head.add_child(_wallet)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(16, 0)
	head.add_child(gap)
	var close_btn := UIKit.button("Đóng", Vector2(70, 30))
	close_btn.pressed.connect(close)
	head.add_child(close_btn)
	root.add_child(head)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	_caption = UIKit.label("Chọn trang bị", 14, Color(0.7, 0.85, 1.0))
	left.add_child(_caption)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(
			float(COLUMNS) * SLOT + float(COLUMNS - 1) * GAP + 14.0,
			float(GRID_ROWS) * SLOT + float(GRID_ROWS - 1) * GAP)
	left.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", int(GAP))
	_grid.add_theme_constant_override("v_separation", int(GAP))
	scroll.add_child(_grid)
	left.add_child(UIKit.label("Góc xanh: đang mặc. Đưa trỏ chuột vào ô để xem chỉ số.", 11, COL_DIM, true))
	cols.add_child(left)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	_head = HBoxContainer.new()
	_head.add_theme_constant_override("separation", 6)
	_head.visible = false
	right.add_child(_head)
	_stage = ForgeStage.new()
	_stage.custom_minimum_size = STAGE_SIZE
	_stage.size = STAGE_SIZE
	_stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stage.center = STAGE_CENTER
	_stage.rx = RING_RX
	_stage.ry = RING_RY
	right.add_child(_stage)
	_center = ForgeSlot.new(CENTER_SQ, "item")
	_center.position = STAGE_CENTER - Vector2(_center.size.x * 0.5, CENTER_SQ * 0.5)
	_stage.add_child(_center)
	_fx = ForgeFx.new()
	_fx.size = STAGE_SIZE
	_fx.follow = _stage
	_stage.add_child(_fx)
	_fx.revealed.connect(_on_fx_revealed)
	_fx.finished.connect(_on_fx_finished)
	_info = VBoxContainer.new()
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.add_theme_constant_override("separation", 6)
	right.add_child(_info)
	hide()


func open(p_npc: NPC) -> void:
	npc = p_npc
	_title.text = "%s - %s" % [npc.display_name(), _panel_title()] if npc != null else _panel_title()
	_caption.text = _list_caption()
	_sel_key = ""
	_fx.stop()
	_busy = false
	_pend = {}
	_apply_stage_cfg()
	_sig = 0
	_on_selection_changed()
	var pd := Game.pd
	if not pd.inventory_changed.is_connected(refresh):
		pd.inventory_changed.connect(refresh)
	if not pd.stats_changed.is_connected(refresh):
		pd.stats_changed.connect(refresh)
	show()
	refresh()


func close() -> void:
	if _busy:
		_fx.stop()
		_busy = false
		_flush_pending()
	hide()
	npc = null


# ------------------------------------------------------------------ cho lớp con ghi đè
func _panel_title() -> String:
	return ""


## Id bàn rèn trong data/forge_ui.json ("enhance", "socket", "wing_craft", "wing_enhance"); "" = không có cấu hình riêng.
func _stage_id() -> String:
	return ""


func _default_accent() -> Color:
	return Color(1.0, 0.8, 0.3)


## Màu nhấn: lấy từ data/forge_ui.json, thiếu thì dùng _default_accent().
func _accent() -> Color:
	return ForgeUi.accent(_stage_id(), _default_accent())


func _list_caption() -> String:
	return "Chọn trang bị"


## Món này có hiện trong danh sách bên trái không (mặc định: trang bị thường, không tính Ngụy trang và Cánh).
func _listed(inst: Dictionary) -> bool:
	var id := str(inst.get("id", ""))
	return ItemGen.is_equip(id) and not ItemGen.is_cosmetic(id)


func _empty_text() -> String:
	return "Không có trang bị nào."


func _center_caption(_inst: Dictionary) -> String:
	return ""


## Tạo các ô vòng ngoài quanh ô trung tâm (gọi _add_ring cho từng ô). Chỉ gọi khi đã chọn món.
func _build_stage(_inst: Dictionary) -> void:
	pass


## Điền phần thông tin, tỉ lệ, nút thao tác vào _info (selected() rỗng nếu chưa chọn).
func _build_info(_inst: Dictionary) -> void:
	pass


## true: bảng đang ở chế độ riêng (bàn rèn và phần thông tin do lớp con tự dựng, không cần chọn trang bị).
func _custom_view() -> bool:
	return false


func _build_custom_stage() -> void:
	pass


func _build_custom_info() -> void:
	pass


## Gọi mỗi lần dựng lại bàn rèn, trước khi dựng các ô (lớp con ẩn / hiện các thành phần riêng của mình).
func _before_stage_build() -> void:
	pass


func _on_selection_changed() -> void:
	set_result("", COL_DIM)


func _extra_signature() -> Array:
	return []


## Hoạt ảnh vừa lộ kết quả: lớp con cập nhật hình hiển thị (số "+N", đá trong lỗ...).
func _on_reveal() -> void:
	pass


# ------------------------------------------------------------------ dùng chung
func selected() -> Dictionary:
	return _resolve(_sel_key)


func set_result(text: String, col: Color) -> void:
	_result_text = text
	_result_col = col
	if _result != null and is_instance_valid(_result):
		_result.text = text
		_result.add_theme_color_override("font_color", col)


func _make_result_label(parent: Control, min_w: float, min_h: float) -> void:
	_result = UIKit.label(_result_text, 13, _result_col, true)
	_result.custom_minimum_size = Vector2(min_w, min_h)
	parent.add_child(_result)


func _resolve(key: String) -> Dictionary:
	var pd := Game.pd
	if pd == null:
		return {}
	if key.begins_with("eq:"):
		return pd.equipped(key.substr(3))
	if key.begins_with("inv:"):
		var i := key.substr(4).to_int()
		if i >= 0 and i < pd.inventory.size():
			var s: Variant = pd.inventory[i]
			if typeof(s) == TYPE_DICTIONARY and ItemGen.is_equip(str(s.get("id", ""))):
				return s
	return {}


func _select(key: String) -> void:
	if key == _sel_key or _busy:
		return
	_sel_key = key
	_on_selection_changed()
	_sig = 0
	refresh()


func refresh() -> void:
	if not visible or Game.pd == null or _busy:
		return
	var pd := Game.pd
	var sig := str([pd.gold, pd.gems, _sel_key, pd.inventory, pd.equipment, _extra_signature()]).hash()
	if sig == _sig:
		return
	_sig = sig
	_wallet.text = "Vàng: %d    Gem: %d" % [pd.gold, pd.gems]
	if _sel_key != "" and selected().is_empty():
		_sel_key = ""
		_on_selection_changed()
	_head.visible = _head.get_child_count() > 0
	_rebuild_grid()
	_rebuild_stage()
	_clear_children(_info)
	_result = null
	var inst := selected()
	if _custom_view():
		_build_custom_info()
	elif inst.is_empty():
		var hint := "Chọn một món trang bị ở danh sách bên trái." if _has_entries else _empty_text()
		_info.add_child(UIKit.label(hint, 13, COL_DIM, true))
	else:
		_build_info(inst)


func _entries() -> Array:
	var out: Array = []
	var pd := Game.pd
	for slot in PlayerData.SLOTS:
		var e := pd.equipped(str(slot))
		if not e.is_empty() and _listed(e):
			out.append({"key": "eq:" + str(slot), "inst": e, "worn": true})
	for i in pd.inventory.size():
		var s: Variant = pd.inventory[i]
		if typeof(s) == TYPE_DICTIONARY and _listed(s):
			out.append({"key": "inv:%d" % i, "inst": s, "worn": false})
	return out


func _rebuild_grid() -> void:
	_clear_children(_grid)
	var ents := _entries()
	_has_entries = not ents.is_empty()
	var n := maxi(MIN_SLOTS, int(ceil(float(ents.size()) / float(COLUMNS))) * COLUMNS)
	for i in n:
		var s := IconRect.new(SLOT)
		s.mouse_filter = Control.MOUSE_FILTER_PASS  # để lăn chuột trên ô vẫn cuộn được danh sách
		if i < ents.size():
			var e: Dictionary = ents[i]
			var key := str(e["key"])
			s.set_instance(e["inst"])
			s.worn_mark = bool(e["worn"])
			s.tip_opts = {"equipped": true} if s.worn_mark else {}
			s.selected = key == _sel_key
			s.clicked.connect(_select.bind(key))
		else:
			s.clickable = false
		_grid.add_child(s)


## Áp bố cục từ data/forge_ui.json: nền ảnh, kiểu, màu, vị trí và cỡ ô giữa.
func _apply_stage_cfg() -> void:
	var id := _stage_id()
	var csq := ForgeUi.center_size(id, CENTER_SQ)
	if absf(_center.sq - csq) > 0.5:
		_center.set_square(csq)
	var cc := _stage_center()
	_center.position = cc - Vector2(_center.size.x * 0.5, _center.sq * 0.5)
	_stage.center = cc
	_stage.center_r = csq * 0.5 + 10.0
	_stage.node_r = _slot_sq() * 0.5 + 6.0
	_stage.accent = _accent()
	_center.accent = _stage.accent
	_stage.background = ForgeUi.background(id)
	_stage.decor = _stage.background == null
	_stage.style = ForgeUi.style(id)
	_stage.glow = 0.0


func _stage_center() -> Vector2:
	return ForgeUi.center(_stage_id(), STAGE_CENTER)


## Cạnh ô nguyên liệu (cấu hình, mặc định MAT_SQ).
func _slot_sq() -> float:
	return ForgeUi.slot_size(_stage_id(), MAT_SQ)


func _rebuild_stage() -> void:
	for r in _ring:
		var sl: ForgeSlot = r
		if is_instance_valid(sl):
			_stage.remove_child(sl)
			sl.queue_free()
	_ring.clear()
	_center.visible = true
	_center.caption = ""
	_center.caption_col = Color.WHITE
	if not _busy:
		_apply_stage_cfg()
	_before_stage_build()
	var inst := selected()
	if _custom_view():
		_center.clear_slot()
		_build_custom_stage()
	elif inst.is_empty():
		_center.clear_slot()
	else:
		_center.set_instance(inst)
		_center.caption = _center_caption(inst)
		_center.caption_col = UIKit.COL_GOLD
		_build_stage(inst)
	var pts: Array = []
	for r2 in _ring:
		var s2: ForgeSlot = r2
		pts.append(s2.sq_center())
	_stage.ring = pts
	_stage.segments = _compute_segments()
	_stage.queue_redraw()
	_stage.move_child(_fx, _stage.get_child_count() - 1)


## Đặt một ô lên vòng ngoài: angle_deg 0 = bên phải, 90 = dưới, -90 = trên (theo chiều kim đồng hồ).
func _add_ring(slot: ForgeSlot, angle_deg: float) -> void:
	var a := deg_to_rad(angle_deg)
	_add_at(slot, STAGE_CENTER + Vector2(cos(a) * RING_RX, sin(a) * RING_RY))


## Đặt ô có khoá `key` theo data/forge_ui.json; thiếu khoá thì đặt trên vòng ngoài ở góc fallback_angle_deg.
func _add_keyed(slot: ForgeSlot, key: String, fallback_angle_deg: float) -> void:
	var a := deg_to_rad(fallback_angle_deg)
	_add_placed(slot, key, STAGE_CENTER + Vector2(cos(a) * RING_RX, sin(a) * RING_RY))


## Đặt ô có khoá `key` theo data/forge_ui.json; thiếu khoá thì dùng fallback_pos (tâm ô vuông).
func _add_placed(slot: ForgeSlot, key: String, fallback_pos: Vector2) -> void:
	slot.link_key = key
	_add_at(slot, ForgeUi.slot_pos(_stage_id(), key, fallback_pos))


## Các đường nối của bàn: "spokes" = từ ô giữa tới mọi ô, ngược lại theo danh sách cặp khoá trong forge_ui.json.
func _compute_segments() -> Array:
	var segs: Array = []
	if ForgeUi.uses_spokes(_stage_id()):
		for r in _ring:
			var s: ForgeSlot = r
			segs.append([_stage.center, s.sq_center()])
		return segs
	var by_key: Dictionary = {"center": _stage.center}
	for r2 in _ring:
		var s2: ForgeSlot = r2
		if s2.link_key != "":
			by_key[s2.link_key] = s2.sq_center()
	for l in ForgeUi.links(_stage_id()):
		if typeof(l) != TYPE_ARRAY or (l as Array).size() < 2:
			continue
		var pair: Array = l
		var ka := str(pair[0])
		var kb := str(pair[1])
		if by_key.has(ka) and by_key.has(kb):
			segs.append([by_key[ka], by_key[kb]])
	return segs


## Đặt một ô ở vị trí tuỳ ý (tâm ô vuông theo toạ độ bàn rèn 480x256).
func _add_at(slot: ForgeSlot, center_pos: Vector2) -> void:
	slot.position = center_pos - Vector2(slot.size.x * 0.5, slot.sq * 0.5)
	_stage.add_child(slot)
	_ring.append(slot)


## Tâm ô vuông của một control (kể cả ô ngoài bàn rèn) theo toạ độ của bàn rèn; sq_h < 0 thì lấy nửa chiều cao.
func _stage_point(c: Control, sq_h: float = -1.0) -> Vector2:
	var h := c.size.y if sq_h < 0.0 else sq_h
	var g: Vector2 = c.get_global_transform() * Vector2(c.size.x * 0.5, h * 0.5)
	return _stage.get_global_transform().affine_inverse() * g


func _clear_children(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


# ------------------------------------------------------------------ hoạt ảnh
func _anim_cfg() -> Dictionary:
	var c: Variant = DB.cfg("forge_anim", {})
	if typeof(c) == TYPE_DICTIONARY:
		return c
	return {}


func _anim_enabled() -> bool:
	return bool(_anim_cfg().get("enabled", true))


func _anim_speed() -> float:
	return clampf(float(_anim_cfg().get("speed", 1.0)), 0.3, 4.0)


func _play_fx(kind: String, success: bool, col: Color, focus: Vector2, sources: Array, big: String, small: String) -> void:
	_fx.speed = _anim_speed()
	_fx.play(kind, success, col, focus, _stage_center(), sources, big, small, _center)


func _on_fx_revealed() -> void:
	_on_reveal()


func _on_fx_finished() -> void:
	_busy = false
	_flush_pending()
	_sig = 0
	refresh()


## Hiện dòng kết quả và ghi nhật ký của lần thử gần nhất (gọi khi hoạt ảnh xong, hoặc ngay nếu tắt hoạt ảnh).
func _flush_pending() -> void:
	if _pend.is_empty():
		return
	var text := str(_pend.get("text", ""))
	var col: Color = _pend.get("col", COL_DIM)
	set_result(text, col)
	if text != "":
		Game.msg(text, col)
	_pend = {}
