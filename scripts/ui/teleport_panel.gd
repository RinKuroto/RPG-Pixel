class_name TeleportPanel
extends PanelContainer
## Bảng Đá dịch chuyển: liệt kê các khu vực (map) có đá mà người chơi từng chạm vào, kèm phí; bấm "Dịch chuyển" để đi.
## Chỉ dựng lại danh sách khi dữ liệu thật sự đổi (vàng, cấp, đá đã biết, map hiện tại). Logic và phí: scripts/systems/teleports.gd.

const COL_OK := Color(0.55, 1.0, 0.6)
const COL_BAD := Color(1.0, 0.5, 0.45)
const COL_DIM := Color(0.62, 0.68, 0.8)
const COL_STONE := Color(0.55, 0.9, 1.0)

var npc: NPC = null

var _title: Label = null
var _wallet: Label = null
var _list: VBoxContainer = null
var _foot: Label = null
var _sig: int = 0


func _init() -> void:
	custom_minimum_size = Vector2(520, 400)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var head := HBoxContainer.new()
	_title = UIKit.label("Đá Dịch Chuyển", 16, UIKit.COL_GOLD)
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

	root.add_child(UIKit.label("Chọn khu vực muốn tới. Mỗi lần dịch chuyển tốn một ít vàng.", 13, COL_DIM))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(490, 290)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)

	_foot = UIKit.label("", 13, COL_DIM, true)
	root.add_child(_foot)
	hide()


func open(p_npc: NPC) -> void:
	npc = p_npc
	var here := Teleports.area_name(str(Game.world.get_map_id())) if Game.world != null else ""
	_title.text = "%s - %s" % [npc.display_name(), here] if npc != null and here != "" else "Đá Dịch Chuyển"
	var pd := Game.pd
	if pd != null and not pd.stats_changed.is_connected(refresh):
		pd.stats_changed.connect(refresh)
	_sig = 0
	show()
	refresh()


func close() -> void:
	hide()
	npc = null


## Dựng lại danh sách nếu dữ liệu đổi (gọi mỗi khi vàng / cấp đổi, và khi mở bảng).
func refresh() -> void:
	var pd := Game.pd
	if not visible or pd == null:
		return
	_wallet.text = "Vàng: %d" % pd.gold
	var dests := Teleports.destinations()
	var sig := hash([pd.gold, pd.level, dests, Teleports.unknown_count()])
	if sig == _sig:
		return
	_sig = sig
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if dests.is_empty():
		_list.add_child(UIKit.label("Bạn chưa ghi nhớ viên đá nào.", 14, COL_DIM))
	for d in dests:
		_list.add_child(_row(d, pd.gold))
	var left := Teleports.unknown_count()
	_foot.text = "Còn %d đá dịch chuyển chưa khám phá. Hãy chạm vào đá ở khu vực mới để mở thêm điểm đến." % left if left > 0 \
		else "Bạn đã khám phá mọi đá dịch chuyển."


func _row(d: Dictionary, gold: int) -> Control:
	var map_id := str(d["map"])
	var fee := int(d["fee"])
	var here := bool(d["here"])
	var can_pay := gold >= fee

	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UIKit.sub_box(Color(0.12, 0.15, 0.24), UIKit.COL_BORDER.darkened(0.35), 6, 1, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UIKit.label(str(d["name"]), 15, COL_STONE if not here else COL_DIM))
	info.add_child(UIKit.label(str(d["info"]), 12, COL_DIM))
	row.add_child(info)

	if here:
		row.add_child(UIKit.label("Bạn đang ở đây", 13, COL_DIM))
	else:
		var fee_text := "Miễn phí" if fee <= 0 else "%d vàng" % fee
		row.add_child(UIKit.label(fee_text, 14, COL_OK if can_pay else COL_BAD))
		var go := UIKit.button("Dịch chuyển", Vector2(110, 32))
		go.disabled = not can_pay
		go.tooltip_text = "" if can_pay else "Không đủ vàng"
		go.pressed.connect(func() -> void: Teleports.travel(map_id))
		row.add_child(go)
	return box
