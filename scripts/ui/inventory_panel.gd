class_name InventoryPanel
extends Control
## Tab "Hành trang": lưới túi đồ (bên trái) và thông tin vật phẩm đang chọn (bên phải).
## Đưa trỏ chuột vào ô để xem bảng thông tin (tooltip). Bấm 1 lần để chọn (thông tin hiện ở cột phải),
## bấm lần nữa (hoặc nút) để dùng / mặc.
## Trang bị đang mang nằm ở tab "Thông tin" (CharacterInfoTab).
## Túi có "inventory_size" ô (config.json, mặc định 150) nhưng khung chỉ hiện VISIBLE_ROWS hàng; phần còn lại cuộn bằng chuột / kéo / thanh cuộn.

const COLUMNS := 6
const VISIBLE_ROWS := 5
const SLOT_SIZE := 46.0
const GAP := 5.0
const SCROLLBAR_ROOM := 14.0  ## chỗ chừa cho thanh cuộn dọc

var _slots: Array = []
var _selected: int = -1
var _count_label: Label = null
var _info_box: VBoxContainer = null
var _btn_use: Button = null
var _btn_drop: Button = null


func _init() -> void:
	# --- trái: lưới túi đồ (khối bag.grid)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	UiLayout.add_block(self, "bag.grid", left)
	left.add_child(UIKit.label("Túi đồ", 16, UIKit.COL_GOLD))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(
			float(COLUMNS) * SLOT_SIZE + float(COLUMNS - 1) * GAP + SCROLLBAR_ROOM,
			float(VISIBLE_ROWS) * SLOT_SIZE + float(VISIBLE_ROWS - 1) * GAP)
	left.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", int(GAP))
	grid.add_theme_constant_override("v_separation", int(GAP))
	scroll.add_child(grid)
	var n := int(DB.cfg("inventory_size", 150))
	for i in n:
		var s := IconRect.new(SLOT_SIZE)
		s.mouse_filter = Control.MOUSE_FILTER_PASS  # để lăn chuột / kéo trên ô vẫn cuộn được túi
		s.clicked.connect(_on_slot_clicked.bind(i))
		_slots.append(s)
		grid.add_child(s)
	_count_label = UIKit.label("", 12, Color(0.7, 0.75, 0.85))
	left.add_child(_count_label)

	# --- phải: thông tin vật phẩm (khối bag.item)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	UiLayout.add_block(self, "bag.item", right)
	right.add_child(UIKit.label("Vật phẩm", 16, UIKit.COL_GOLD))
	_info_box = VBoxContainer.new()
	_info_box.custom_minimum_size = Vector2(ItemInfo.WIDTH, 150)
	right.add_child(_info_box)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	_btn_use = UIKit.button("Dùng / Mặc", Vector2(110, 32))
	_btn_use.pressed.connect(_use_selected)
	_btn_drop = UIKit.button("Vứt bỏ", Vector2(90, 32))
	_btn_drop.pressed.connect(_drop_selected)
	btns.add_child(_btn_use)
	btns.add_child(_btn_drop)
	right.add_child(btns)


## Gọi khi chuyển sang tab này: bỏ chọn ô cũ.
func reset_selection() -> void:
	_selected = -1


func refresh() -> void:
	var pd := Game.pd
	if pd == null or not is_visible_in_tree():
		return
	for i in _slots.size():
		var s: IconRect = _slots[i]
		var data: Variant = pd.inventory[i] if i < pd.inventory.size() else null
		s.set_instance(data)
		s.selected = (i == _selected)
		s.queue_redraw()
	_count_label.text = "Ô trống: %d / %d     Vàng: %d" % [pd.free_slots(), _slots.size(), pd.gold]

	var has_sel := _selected >= 0 and pd.inventory[_selected] != null
	_btn_use.disabled = not has_sel
	_btn_drop.disabled = not has_sel
	for c in _info_box.get_children():
		_info_box.remove_child(c)
		c.queue_free()
	if has_sel:
		var sel: Dictionary = pd.inventory[_selected]
		var id := str(sel["id"])
		_info_box.add_child(ItemInfo.body(sel))
		var reason := pd.can_equip(id) if DB.item(id).get("type", "") == "equip" else ""
		if reason != "":
			_info_box.add_child(UIKit.label("(" + reason + ")", 12, ItemInfo.COL_BAD, true))
		var utype := str(DB.item(id).get("type", ""))
		_btn_use.text = "Mặc" if utype == "equip" else ("Mở" if utype == "chest" else ("Học" if utype == "skillbook" else "Dùng"))
	else:
		_info_box.add_child(UIKit.label("Chọn một vật phẩm để xem thông tin.\nĐưa trỏ chuột vào ô để xem nhanh.", 13, Color(0.85, 0.9, 1.0), true))
		_btn_use.text = "Dùng / Mặc"


func _on_slot_clicked(i: int) -> void:
	var pd := Game.pd
	if _selected == i and pd.inventory[i] != null:
		_use_selected()
		return
	_selected = i
	refresh()


func _use_selected() -> void:
	if _selected < 0 or Game.pd.inventory[_selected] == null:
		return
	Game.pd.use_item(_selected)
	if Game.pd.inventory[_selected] == null:
		_selected = -1
	refresh()


func _drop_selected() -> void:
	if _selected < 0 or Game.pd.inventory[_selected] == null:
		return
	var s: Dictionary = Game.pd.inventory[_selected]
	Game.msg("Đã vứt %s x%d" % [DB.item_name(str(s["id"])), int(s["count"])], Color(1, 0.8, 0.6))
	Game.pd.remove_at(_selected, int(s["count"]))
	_selected = -1
	refresh()
