class_name ForgePanel
extends PanelContainer
## Khung chung cho bảng Thợ rèn (EnhancePanel) và Pháp sư (SocketPanel): bên trái chọn món trang bị
## (đang mặc + trong túi), bên phải là phần riêng của từng bảng (lớp con ghi đè _build_right và _refresh_right).
## Tự cập nhật khi vàng / Gem / túi đồ đổi nhưng chỉ dựng lại khi dữ liệu thật sự khác, để tooltip không bị nháy.

const COL_OK := Color(0.55, 1.0, 0.6)
const COL_BAD := Color(1.0, 0.5, 0.45)
const COL_DIM := Color(0.7, 0.75, 0.85)

var npc: NPC = null

var _sel_key: String = ""  ## "eq:<ô>" hoặc "inv:<chỉ số>" của món đang chọn
var _title: Label = null
var _caption: Label = null  ## tiêu đề danh sách bên trái
var _wallet: Label = null
var _list: VBoxContainer = null
var _right: VBoxContainer = null
var _result: Label = null
var _result_text: String = ""
var _result_col: Color = Color.WHITE
var _sig: int = 0


func _init() -> void:
	custom_minimum_size = Vector2(780, 470)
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
	_caption = UIKit.label("Chọn trang bị", 14, Color(0.7, 0.85, 1.0))
	left.add_child(_caption)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 380)
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	cols.add_child(left)

	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.add_theme_constant_override("separation", 6)
	cols.add_child(_right)  # nội dung cột phải được dựng khi mở bảng (refresh -> _build_right)
	hide()


func open(p_npc: NPC) -> void:
	npc = p_npc
	_title.text = "%s - %s" % [npc.display_name(), _panel_title()] if npc != null else _panel_title()
	_caption.text = _list_caption()
	_sel_key = ""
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
	hide()
	npc = null


# ------------------------------------------------------------------ cho lớp con ghi đè
func _panel_title() -> String:
	return ""


func _build_right() -> void:
	pass


## Tiêu đề danh sách bên trái.
func _list_caption() -> String:
	return "Chọn trang bị"


## Món này có hiện trong danh sách bên trái không. Mặc định: trang bị thường (không tính Ngụy trang và Cánh, vốn không rèn / khảm được).
func _listed(inst: Dictionary) -> bool:
	var id := str(inst.get("id", ""))
	return ItemGen.is_equip(id) and not ItemGen.is_cosmetic(id)


## Dòng báo khi danh sách bên trái trống.
func _empty_text() -> String:
	return "Không có trang bị nào."


## Dựng lại cột phải theo món đang chọn (selected() rỗng nếu chưa chọn).
func _refresh_right() -> void:
	pass


## Gọi khi đổi món được chọn (lớp con đặt lại lựa chọn phụ như lỗ, loại cỏ).
func _on_selection_changed() -> void:
	set_result("", COL_DIM)


## Dữ liệu ngoài món đang chọn mà cột phải phụ thuộc (để biết khi nào cần dựng lại).
func _extra_signature() -> Array:
	return []


# ------------------------------------------------------------------ dùng chung
func selected() -> Dictionary:
	return _resolve(_sel_key)


## Dòng kết quả của lần thử gần nhất; giữ lại qua các lần dựng lại giao diện cho tới khi đổi món.
func set_result(text: String, col: Color) -> void:
	_result_text = text
	_result_col = col
	if _result != null and is_instance_valid(_result):
		_result.text = text
		_result.add_theme_color_override("font_color", col)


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
	if key == _sel_key:
		return
	_sel_key = key
	_on_selection_changed()
	_sig = 0
	refresh()


func refresh() -> void:
	if not visible or Game.pd == null:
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
	_clear(_list)
	var any := false
	for slot in PlayerData.SLOTS:
		var e := pd.equipped(str(slot))
		if not e.is_empty() and _listed(e):
			_list.add_child(_item_row(e, "eq:" + str(slot), true))
			any = true
	for i in pd.inventory.size():
		var s: Variant = pd.inventory[i]
		if typeof(s) == TYPE_DICTIONARY and _listed(s):
			_list.add_child(_item_row(s, "inv:%d" % i, false))
			any = true
	if not any:
		_list.add_child(UIKit.label(_empty_text(), 13, COL_DIM))
	_clear(_right)
	_build_right()
	_refresh_right()


func _item_row(inst: Dictionary, key: String, worn: bool) -> ItemRow:
	var id := str(inst.get("id", ""))
	var row := ItemRow.new(inst, {"equipped": worn})
	row.add_theme_constant_override("separation", 8)
	var ic := IconRect.new(38.0)
	ic.clickable = false
	ic.set_instance(inst)
	ic.selected = key == _sel_key
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UIKit.label(ItemGen.display_name(inst), 13, DB.quality_color_of(inst)))
	var sub := "Đang mặc" if worn else PlayerData.slot_type_name(str(DB.item(id).get("slot", "")))
	var holes := ItemGen.sockets_of(inst).size()
	if holes > 0:
		sub += "  |  %d lỗ" % holes
	info.add_child(UIKit.label(sub, 11, COL_OK if worn else COL_DIM))
	row.add_child(info)
	var b := UIKit.button("Chọn", Vector2(58, 30))
	b.disabled = key == _sel_key
	b.pressed.connect(_select.bind(key))
	row.add_child(b)
	return row


## Tiêu đề phần chi tiết: icon + tên món đang chọn (hoặc gợi ý nếu chưa chọn). Trả về false nếu chưa chọn.
func _selected_header() -> bool:
	var inst := selected()
	if inst.is_empty():
		_right.add_child(UIKit.label("Chọn một món trang bị ở danh sách bên trái.", 13, COL_DIM, true))
		return false
	var id := str(inst.get("id", ""))
	var row := ItemRow.new(inst, {"equipped": _sel_key.begins_with("eq:"), "compare": false})
	row.add_theme_constant_override("separation", 10)
	var ic := IconRect.new(52.0)
	ic.clickable = false
	ic.set_instance(inst)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var info := VBoxContainer.new()
	info.add_child(UIKit.label(ItemGen.display_name(inst), 16, DB.quality_color_of(inst)))
	info.add_child(UIKit.label(ItemInfo.short_text(inst), 11, COL_DIM))
	row.add_child(info)
	_right.add_child(row)
	return true


## Một dòng nguyên liệu: "Tinh thạch  3 / 2" (đỏ nếu thiếu).
func _need_row(label_text: String, have: int, need: int, col: Color = Color.WHITE) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := UIKit.label(label_text, 13, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UIKit.label("%d / %d" % [have, need], 13, COL_OK if have >= need else COL_BAD))
	return row


func _add_result_label() -> void:
	_result = UIKit.label(_result_text, 14, _result_col, true)
	_result.custom_minimum_size = Vector2(380, 40)
	_right.add_child(_result)


func _clear(c: Control) -> void:
	for ch in c.get_children():
		ch.queue_free()
