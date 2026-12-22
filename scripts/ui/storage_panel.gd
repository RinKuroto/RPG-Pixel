class_name StoragePanel
extends PanelContainer
## Bảng Kho đồ (rương đồ): túi đồ bên trái, kho riêng (mặc định 50 ô) bên phải. Logic chuyển đồ: scripts/systems/storage.gd.
## Bấm một vật phẩm để chọn (thông tin hiện bên dưới, đưa trỏ chuột vào ô để xem đủ chỉ số), nhập "Số lượng" cần chuyển (mặc định cả chồng, nút "Tất cả" điền số tối đa)
## rồi bấm "Cất / Lấy" (hoặc Enter trong ô số lượng, hoặc bấm lần nữa vào ô đang chọn) để chuyển sang bên kia. Đồ trong kho giữ nguyên chỉ số, cường hóa và lỗ khảm.

const COLUMNS := 6
const VISIBLE_ROWS := 6
const SLOT_SIZE := 44.0
const GAP := 4.0
const SCROLLBAR_ROOM := 14.0  ## chỗ chừa cho thanh cuộn dọc
const COL_DIM := Color(0.62, 0.68, 0.8)
const COL_BAD := Color(1.0, 0.55, 0.5)

var npc: NPC = null

var _sid: String = Storage.DEFAULT_ID
var _title: Label = null
var _bag_slots: Array = []
var _stash_grid: GridContainer = null
var _stash_slots: Array = []
var _bag_count: Label = null
var _stash_count: Label = null
var _info_name: Label = null
var _info_sub: Label = null
var _btn_move: Button = null
var _btn_all: Button = null
var _qty: SpinBox = null  ## số lượng cần chuyển
var _qty_key: String = ""  ## "<bên>:<ô>:<id>" của món đã đặt số lượng mặc định (đổi món thì đặt lại = cả chồng)
var _sel_side: int = -1  ## 0 = túi đồ, 1 = kho, -1 = chưa chọn
var _sel_idx: int = -1


func _init() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var head := HBoxContainer.new()
	_title = UIKit.label("Rương đồ", 16, UIKit.COL_GOLD)
	head.add_child(_title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var close_btn := UIKit.button("Đóng", Vector2(70, 30))
	close_btn.pressed.connect(close)
	head.add_child(close_btn)
	root.add_child(head)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	root.add_child(cols)

	# --- trái: túi đồ
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	cols.add_child(left)
	left.add_child(UIKit.label("Hành trang", 14, Color(0.7, 0.85, 1.0)))
	var bag_grid := _make_scroll_grid(left)
	for i in int(DB.cfg("inventory_size", 150)):
		var s := _make_slot(0, i)
		_bag_slots.append(s)
		bag_grid.add_child(s)
	_bag_count = UIKit.label("", 12, COL_DIM)
	left.add_child(_bag_count)

	# --- phải: kho
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	cols.add_child(right)
	right.add_child(UIKit.label("Kho đồ", 14, Color(1.0, 0.85, 0.45)))
	_stash_grid = _make_scroll_grid(right)
	_stash_count = UIKit.label("", 12, COL_DIM)
	right.add_child(_stash_count)

	# --- dưới: vật phẩm đang chọn, số lượng cần chuyển và nút
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	root.add_child(foot)
	_info_name = UIKit.label("", 14, Color.WHITE)
	_info_sub = UIKit.label("", 12, COL_DIM, true)
	_info_sub.custom_minimum_size = Vector2(560, 0)
	foot.add_child(_info_name)
	foot.add_child(_info_sub)
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 8)
	foot.add_child(act)
	act.add_child(UIKit.label("Số lượng", 13, Color(0.85, 0.9, 1.0)))
	_qty = SpinBox.new()
	_qty.min_value = 1
	_qty.max_value = 1
	_qty.step = 1
	_qty.rounded = true
	_qty.editable = false
	_qty.custom_minimum_size = Vector2(100, 34)
	_qty.get_line_edit().select_all_on_focus = true
	_qty.get_line_edit().text_submitted.connect(func(_t: String) -> void: _transfer())
	act.add_child(_qty)
	_btn_all = UIKit.button("Tất cả", Vector2(64, 34))
	_btn_all.pressed.connect(func() -> void: _qty.value = _qty.max_value)
	act.add_child(_btn_all)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act.add_child(gap)
	_btn_move = UIKit.button("Cất vào kho", Vector2(110, 34))
	_btn_move.pressed.connect(func() -> void: _transfer())
	act.add_child(_btn_move)
	var btn_sort := UIKit.button("Xếp gọn kho", Vector2(110, 34))
	btn_sort.pressed.connect(_sort_stash)
	act.add_child(btn_sort)
	hide()


func _make_scroll_grid(parent: Control) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(
			float(COLUMNS) * SLOT_SIZE + float(COLUMNS - 1) * GAP + SCROLLBAR_ROOM,
			float(VISIBLE_ROWS) * SLOT_SIZE + float(VISIBLE_ROWS - 1) * GAP)
	parent.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", int(GAP))
	grid.add_theme_constant_override("v_separation", int(GAP))
	scroll.add_child(grid)
	return grid


func _make_slot(side: int, idx: int) -> IconRect:
	var s := IconRect.new(SLOT_SIZE)
	s.mouse_filter = Control.MOUSE_FILTER_PASS  # để lăn chuột / kéo trên ô vẫn cuộn được
	s.clicked.connect(_on_slot_clicked.bind(side, idx))
	return s


## Mở kho của NPC (rương đồ, hoặc NPC có dịch vụ "storage").
func open(p_npc: NPC) -> void:
	var pd := Game.pd
	if p_npc == null or pd == null:
		return
	npc = p_npc
	var sp := Storage.spec(p_npc.def)
	_sid = str(sp["id"])
	_title.text = str(sp["title"])
	var arr := pd.stash(_sid, int(sp["slots"]))  # đã nới đủ số ô; kho cũ có nhiều ô hơn thì giữ nguyên
	_rebuild_stash_slots(arr.size())
	if not pd.inventory_changed.is_connected(refresh):
		pd.inventory_changed.connect(refresh)
	if not pd.storage_changed.is_connected(refresh):
		pd.storage_changed.connect(refresh)
	_sel_side = -1
	_sel_idx = -1
	_qty_key = ""
	show()
	refresh()


func close() -> void:
	hide()
	npc = null


func _rebuild_stash_slots(n: int) -> void:
	if _stash_slots.size() == n:
		return
	for c in _stash_grid.get_children():
		_stash_grid.remove_child(c)
		c.queue_free()
	_stash_slots.clear()
	for i in n:
		var s := _make_slot(1, i)
		_stash_slots.append(s)
		_stash_grid.add_child(s)


func _arr(side: int) -> Array:
	var pd := Game.pd
	return pd.inventory if side == 0 else pd.stash(_sid, _stash_slots.size())


func _inst_at(side: int, idx: int) -> Variant:
	if Game.pd == null or side < 0 or idx < 0:
		return null
	var a := _arr(side)
	return a[idx] if idx < a.size() else null


func refresh() -> void:
	var pd := Game.pd
	if not visible or pd == null:
		return
	for i in _bag_slots.size():
		var s: IconRect = _bag_slots[i]
		s.set_instance(pd.inventory[i] if i < pd.inventory.size() else null)
		s.selected = (_sel_side == 0 and _sel_idx == i)
		s.queue_redraw()
	var stash_arr := pd.stash(_sid, _stash_slots.size())
	for i in _stash_slots.size():
		var s2: IconRect = _stash_slots[i]
		s2.set_instance(stash_arr[i] if i < stash_arr.size() else null)
		s2.selected = (_sel_side == 1 and _sel_idx == i)
		s2.queue_redraw()
	_bag_count.text = "Ô trống: %d / %d     Vàng: %d" % [pd.free_slots(), _bag_slots.size(), pd.gold]
	var used := Storage.used(stash_arr)
	_stash_count.text = "Đã dùng: %d / %d" % [used, _stash_slots.size()]
	_stash_count.add_theme_color_override("font_color", COL_BAD if used >= _stash_slots.size() else COL_DIM)

	var sel: Variant = _inst_at(_sel_side, _sel_idx)
	if sel == null:
		_sel_side = -1
		_sel_idx = -1
		_info_name.text = "Chưa chọn vật phẩm"
		_info_name.add_theme_color_override("font_color", COL_DIM)
		_info_sub.text = "Bấm một vật phẩm để chọn, nhập số lượng rồi bấm Cất / Lấy. Đưa trỏ chuột vào ô để xem đủ chỉ số."
		_btn_move.text = "Cất / Lấy"
		_btn_move.disabled = true
		_qty_key = ""
		_qty.max_value = 1
		_qty.value = 1
		_qty.editable = false
		_btn_all.disabled = true
		return
	var inst: Dictionary = sel
	var id := str(inst.get("id", ""))
	var cnt := int(inst.get("count", 1))
	_info_name.text = ItemGen.display_name(inst) + (" x%d" % cnt if cnt > 1 else "")
	_info_name.add_theme_color_override("font_color", DB.quality_color_of(inst) if DB.quality_rank_of(inst) >= 0 else Color.WHITE)
	_info_sub.text = ItemInfo.short_text(inst)
	_btn_move.text = "Cất vào kho" if _sel_side == 0 else "Lấy ra túi"
	_btn_move.disabled = false
	# số lượng cần chuyển: trang bị / vật phẩm không xếp chồng luôn là 1; còn lại 1..số đang có
	var single: bool = ItemGen.is_equip(id) or int(DB.item(id).get("stack", 1)) <= 1
	var key := "%d:%d:%s" % [_sel_side, _sel_idx, id]
	_qty.max_value = 1.0 if single else float(maxi(1, cnt))
	if single:
		_qty.value = 1
	elif key != _qty_key:
		_qty.value = _qty.max_value  # chọn món mới: mặc định chuyển cả chồng
	_qty_key = key
	_qty.editable = not single and cnt > 1
	_btn_all.disabled = single or cnt <= 1


func _on_slot_clicked(side: int, idx: int) -> void:
	var inst: Variant = _inst_at(side, idx)
	if inst == null:
		_sel_side = -1
		_sel_idx = -1
		refresh()
		return
	if _sel_side == side and _sel_idx == idx:
		_transfer()  # bấm lần nữa vào ô đang chọn = chuyển theo số lượng đã nhập
		return
	_sel_side = side
	_sel_idx = idx
	refresh()


## Chuyển món đang chọn sang bên kia. `count` < 0 = lấy theo ô "Số lượng" (không nhập thì mặc định cả chồng).
func _transfer(count: int = -1) -> void:
	var pd := Game.pd
	var sel: Variant = _inst_at(_sel_side, _sel_idx)
	if pd == null or sel == null:
		return
	var inst: Dictionary = sel
	var have := maxi(1, int(inst.get("count", 1)))
	var want := count
	if want < 0:
		_qty.apply()  # nhận số đang gõ dở trong ô (vd. gõ 5 rồi bấm nút luôn)
		want = int(_qty.value)
	want = clampi(want, 1, have)
	var name_text := ItemGen.display_name(inst)
	var side := _sel_side
	var idx := _sel_idx
	var moved := pd.stash_deposit(_sid, _stash_slots.size(), idx, want) if side == 0 else pd.stash_withdraw(_sid, _stash_slots.size(), idx, want)
	if moved <= 0:
		Game.msg("Kho đã đầy." if side == 0 else "Túi đồ đã đầy.", Color(1.0, 0.6, 0.5))
	else:
		var text := "%s %s%s." % ["Đã cất" if side == 0 else "Đã lấy", name_text, " x%d" % moved if moved > 1 else ""]
		if moved < want:
			text += " (%s chỉ còn chỗ cho %d)" % ["kho" if side == 0 else "túi", moved]
		Game.msg(text, Color(0.7, 0.9, 1.0))
	if _inst_at(side, idx) == null:
		_sel_side = -1
		_sel_idx = -1
	refresh()


func _sort_stash() -> void:
	if Game.pd == null:
		return
	_sel_side = -1
	_sel_idx = -1
	_qty_key = ""
	Game.pd.stash_sort(_sid, _stash_slots.size())
	Game.msg("Đã xếp gọn kho.", Color(0.7, 0.9, 1.0))
	refresh()
