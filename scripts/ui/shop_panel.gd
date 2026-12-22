class_name ShopPanel
extends PanelContainer
## Cửa hàng dạng lưới ô giống Kho đồ: bên trái là hàng NPC bán (giá hiện ở góc ô, xanh lam = Gem), bên phải là túi đồ để bán.
## Bấm một ô để chọn: thông tin, giá và nút Mua / Bán hiện bên dưới (đưa trỏ chuột vào ô để xem đủ chỉ số).
## Vật phẩm xếp chồng (tiêu thụ, nguyên liệu...) có thêm ô "Số lượng", nút "Tối đa" và nút "Mua / Bán số lượng lớn".
## Logic mua bán: PlayerData.buy / sell_at / shop_price. Món có "gem_price" trong items.json mua bằng Gem.

const COLUMNS := 6
const VISIBLE_ROWS := 6
const SLOT_SIZE := 44.0
const GAP := 4.0
const SCROLLBAR_ROOM := 14.0  ## chỗ chừa cho thanh cuộn dọc
const MIN_GOODS_SLOTS := 36  ## số ô tối thiểu của lưới hàng bán (6 hàng cho đầy khung)
const MAX_QTY := 9999
const COL_DIM := Color(0.62, 0.68, 0.8)
const COL_BAD := Color(1.0, 0.55, 0.5)

var npc: NPC = null

var _title: Label = null
var _wallet: Label = null
var _goods_grid: GridContainer = null
var _goods_slots: Array = []
var _goods_count: Label = null
var _bag_slots: Array = []
var _bag_count: Label = null
var _goods: Array = []  ## id các món NPC bán (đã bỏ món không tồn tại)
var _info_name: Label = null
var _info_sub: Label = null
var _info_price: Label = null
var _lbl_qty: Label = null
var _qty: SpinBox = null
var _btn_max: Button = null
var _btn_bulk: Button = null
var _btn_one: Button = null
var _qty_key: String = ""  ## "<bên>:<ô>:<id>" của món đã đặt số lượng mặc định (đổi món thì đặt lại về 1)
var _side: int = -1  ## 0 = hàng bán, 1 = túi đồ, -1 = chưa chọn
var _idx: int = -1


func _init() -> void:
	custom_minimum_size = Vector2(640.0, 0.0)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var head := HBoxContainer.new()
	_title = UIKit.label("Cửa hàng", 16, UIKit.COL_GOLD)
	head.add_child(_title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_wallet = UIKit.label("", 15, UIKit.COL_GOLD)
	head.add_child(_wallet)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(16, 0)
	head.add_child(gap)
	var close_btn := UIKit.button("Đóng", Vector2(70, 30))
	close_btn.pressed.connect(close)
	head.add_child(close_btn)
	root.add_child(head)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	root.add_child(cols)

	# --- trái: hàng NPC bán
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	cols.add_child(left)
	left.add_child(UIKit.label("Mua", 14, Color(0.7, 0.85, 1.0)))
	_goods_grid = _make_scroll_grid(left)
	_goods_count = UIKit.label("", 12, COL_DIM)
	left.add_child(_goods_count)

	# --- phải: túi đồ (bán)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	cols.add_child(right)
	right.add_child(UIKit.label("Bán (hành trang)", 14, Color(1.0, 0.85, 0.45)))
	var bag_grid := _make_scroll_grid(right)
	for i in int(DB.cfg("inventory_size", 150)):
		var s := _make_slot(1, i)
		_bag_slots.append(s)
		bag_grid.add_child(s)
	_bag_count = UIKit.label("", 12, COL_DIM)
	right.add_child(_bag_count)

	# --- dưới: vật phẩm đang chọn, giá, số lượng và nút
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	root.add_child(foot)
	_info_name = UIKit.label("", 14, Color.WHITE)
	foot.add_child(_info_name)
	_info_sub = UIKit.label("", 12, COL_DIM, true)
	_info_sub.custom_minimum_size = Vector2(560, 0)
	foot.add_child(_info_sub)
	_info_price = UIKit.label("", 13, UIKit.COL_GOLD, true)
	_info_price.custom_minimum_size = Vector2(560, 0)
	foot.add_child(_info_price)
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 8)
	foot.add_child(act)
	_lbl_qty = UIKit.label("Số lượng", 13, Color(0.85, 0.9, 1.0))
	act.add_child(_lbl_qty)
	_qty = SpinBox.new()
	_qty.min_value = 1
	_qty.max_value = 1
	_qty.step = 1
	_qty.rounded = true
	_qty.editable = false
	_qty.custom_minimum_size = Vector2(100, 34)
	_qty.get_line_edit().select_all_on_focus = true
	_qty.get_line_edit().text_submitted.connect(func(_t: String) -> void: _bulk_action())
	_qty.value_changed.connect(func(_v: float) -> void: _update_price())
	act.add_child(_qty)
	_btn_max = UIKit.button("Tối đa", Vector2(64, 34))
	_btn_max.pressed.connect(func() -> void: _qty.value = _qty.max_value)
	act.add_child(_btn_max)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act.add_child(fill)
	_btn_bulk = UIKit.button("Mua số lượng lớn", Vector2(150, 34))
	_btn_bulk.pressed.connect(func() -> void: _bulk_action())
	act.add_child(_btn_bulk)
	_btn_one = UIKit.button("Mua", Vector2(80, 34))
	_btn_one.pressed.connect(func() -> void: _one_action())
	act.add_child(_btn_one)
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
	s.mouse_filter = Control.MOUSE_FILTER_PASS  # để lăn chuột trên ô vẫn cuộn được
	s.clicked.connect(_on_slot_clicked.bind(side, idx))
	return s


func open(p_npc: NPC) -> void:
	var pd := Game.pd
	if p_npc == null or pd == null:
		return
	npc = p_npc
	_title.text = "%s - Cửa hàng" % npc.display_name()
	_goods.clear()
	for gid in npc.def.get("shop", []):
		if not DB.item(str(gid)).is_empty():
			_goods.append(str(gid))
	var n := maxi(MIN_GOODS_SLOTS, int(ceil(float(_goods.size()) / float(COLUMNS))) * COLUMNS)
	_rebuild_goods_slots(n)
	if not pd.inventory_changed.is_connected(refresh):
		pd.inventory_changed.connect(refresh)
	if not pd.stats_changed.is_connected(refresh):
		pd.stats_changed.connect(refresh)
	_side = -1
	_idx = -1
	_qty_key = ""
	show()
	refresh()


func close() -> void:
	hide()
	npc = null


func _rebuild_goods_slots(n: int) -> void:
	if _goods_slots.size() == n:
		return
	for c in _goods_grid.get_children():
		_goods_grid.remove_child(c)
		c.queue_free()
	_goods_slots.clear()
	for i in n:
		var s := _make_slot(0, i)
		_goods_slots.append(s)
		_goods_grid.add_child(s)


# ------------------------------------------------------------------ dữ liệu
## Món đang chọn: hàng bán -> {"id", "count": 1}; túi đồ -> chính ô trong túi. Rỗng nếu chưa chọn hoặc ô trống.
func _selected_inst() -> Dictionary:
	var pd := Game.pd
	if pd == null or _side < 0 or _idx < 0:
		return {}
	if _side == 0:
		if _idx < _goods.size():
			return {"id": str(_goods[_idx]), "count": 1}
		return {}
	if _idx < pd.inventory.size():
		var s: Variant = pd.inventory[_idx]
		if typeof(s) == TYPE_DICTIONARY:
			return s
	return {}


## Chỗ còn trống trong túi cho vật phẩm này (giống PlayerData.buy).
func _room_for(id: String) -> int:
	var pd := Game.pd
	var stack_max := int(DB.item(id).get("stack", 1))
	var room := pd.free_slots() * stack_max
	for s in pd.inventory:
		if s != null and s["id"] == id:
			room += stack_max - int(s["count"])
	return room


## Số lượng tối đa mua được: giới hạn bởi chỗ trong túi, vàng và Gem.
func _max_buy(id: String) -> int:
	var pd := Game.pd
	var cost := pd.shop_price(id)
	var m := mini(_room_for(id), MAX_QTY)
	var g := int(cost["gold"])
	var gm := int(cost["gems"])
	if g > 0:
		m = mini(m, int(floor(float(pd.gold) / float(g))))
	if gm > 0:
		m = mini(m, int(floor(float(pd.gems) / float(gm))))
	return maxi(0, m)


## "" nếu mua được n cái, ngược lại là lý do (cùng thứ tự kiểm tra với PlayerData.buy).
func _buy_blocker(id: String, n: int) -> String:
	var pd := Game.pd
	var cost := pd.shop_price(id)
	if pd.gold < int(cost["gold"]) * n:
		return "Không đủ vàng"
	if pd.gems < int(cost["gems"]) * n:
		return "Không đủ Gem"
	if _room_for(id) < n:
		return "Túi đồ đã đầy"
	return ""


static func _price_text(gold: int, gems: int) -> String:
	if gems > 0:
		return "%d Gem" % gems
	return "%d vàng" % gold


# ------------------------------------------------------------------ giao diện
func refresh() -> void:
	var pd := Game.pd
	if not visible or npc == null or pd == null:
		return
	_wallet.text = "Vàng: %d    Gem: %d" % [pd.gold, pd.gems]
	for i in _goods_slots.size():
		var s: IconRect = _goods_slots[i]
		if i < _goods.size():
			var id := str(_goods[i])
			var cost := pd.shop_price(id)  # {"gold", "gems"}: món có "gem_price" mua bằng Gem
			var by_gem := int(cost["gems"]) > 0
			s.set_instance({"id": id, "count": 1})
			s.tip_opts = {"gem_price": int(cost["gems"])} if by_gem else {"price": int(cost["gold"])}
			s.price_text = "%s◆" % ForgeSlot.short_num(int(cost["gems"])) if by_gem else ForgeSlot.short_num(int(cost["gold"]))
			s.price_col = Forge.GEM_COLOR if by_gem else UIKit.COL_GOLD
			s.dim = pd.gold < int(cost["gold"]) or pd.gems < int(cost["gems"])
		else:
			s.set_instance(null)
			s.tip_opts = {}
			s.price_text = ""
			s.dim = false
		s.selected = _side == 0 and _idx == i
		s.queue_redraw()
	for i in _bag_slots.size():
		var b: IconRect = _bag_slots[i]
		b.set_instance(pd.inventory[i] if i < pd.inventory.size() else null)
		b.selected = _side == 1 and _idx == i
		b.queue_redraw()
	_goods_count.text = "Hàng bán: %d món   (giá ở góc ô, xanh lam = Gem)" % _goods.size()
	_bag_count.text = "Ô trống: %d / %d" % [pd.free_slots(), _bag_slots.size()]
	_refresh_foot()


func _refresh_foot() -> void:
	var inst := _selected_inst()
	if inst.is_empty():
		_side = -1
		_idx = -1
		_qty_key = ""
		_info_name.text = "Chưa chọn vật phẩm"
		_info_name.add_theme_color_override("font_color", COL_DIM)
		_info_sub.text = "Bấm một vật phẩm để xem giá và mua / bán. Đưa trỏ chuột vào ô để xem đủ chỉ số."
		_info_price.text = ""
		_set_bulk_visible(false)
		_btn_one.text = "Mua / Bán"
		_btn_one.disabled = true
		return
	var id := str(inst.get("id", ""))
	var buying := _side == 0
	var cnt := int(inst.get("count", 1))
	var def: Dictionary = DB.item(id)
	_info_name.text = ItemGen.display_name(inst) + (" x%d" % cnt if not buying and cnt > 1 else "")
	_info_name.add_theme_color_override("font_color", DB.quality_color_of(inst) if DB.quality_rank_of(inst) >= 0 else Color.WHITE)
	_info_sub.text = ItemInfo.short_text(inst)
	# số lượng lớn chỉ dành cho vật phẩm xếp chồng (tiêu thụ, nguyên liệu...); trang bị và đồ không xếp chồng chỉ mua / bán từng cái
	var bulk: bool = not ItemGen.is_equip(id) and int(def.get("stack", 1)) > 1
	var max_q := _max_buy(id) if buying else cnt
	var key := "%d:%d:%s" % [_side, _idx, id]
	_qty.max_value = float(maxi(1, max_q))
	if key != _qty_key:
		_qty.value = 1
	_qty_key = key
	_qty.editable = bulk and max_q > 1
	_set_bulk_visible(bulk)
	_btn_max.disabled = max_q <= 1
	_btn_bulk.text = "Mua số lượng lớn" if buying else "Bán số lượng lớn"
	_btn_one.text = "Mua" if buying else "Bán"
	_update_price()


func _set_bulk_visible(v: bool) -> void:
	_lbl_qty.visible = v
	_qty.visible = v
	_btn_max.visible = v
	_btn_bulk.visible = v


## Dòng giá và trạng thái nút (chạy lại khi đổi số lượng).
func _update_price() -> void:
	var inst := _selected_inst()
	if inst.is_empty():
		return
	var pd := Game.pd
	var id := str(inst.get("id", ""))
	var def: Dictionary = DB.item(id)
	var n := maxi(1, int(_qty.value)) if _qty.visible else 1
	if _side == 0:
		var cost := pd.shop_price(id)
		var g := int(cost["gold"])
		var gm := int(cost["gems"])
		var text := "Giá: %s" % _price_text(g, gm)
		if n > 1:
			text += "  /cái   ·   Tổng x%d: %s" % [n, _price_text(g * n, gm * n)]
		var why1 := _buy_blocker(id, 1)
		var whyn := _buy_blocker(id, n)
		var col: Color = Forge.GEM_COLOR if gm > 0 else UIKit.COL_GOLD
		if whyn != "":
			text += "   -   %s" % whyn
			col = COL_BAD
		_info_price.text = text
		_info_price.add_theme_color_override("font_color", col)
		_btn_one.disabled = why1 != ""
		_btn_one.tooltip_text = why1
		_btn_bulk.disabled = whyn != "" or _max_buy(id) < 1
		_btn_bulk.tooltip_text = whyn
	else:
		var no_sell := bool(def.get("no_sell", false))
		var unit := int(def.get("sell", 0))
		if no_sell:
			_info_price.text = "Không bán được"
			_info_price.add_theme_color_override("font_color", COL_BAD)
		else:
			var text2 := "Giá bán: %d vàng" % unit
			if n > 1:
				text2 += "  /cái   ·   Tổng x%d: %d vàng" % [n, unit * n]
			_info_price.text = text2
			_info_price.add_theme_color_override("font_color", UIKit.COL_GOLD)
		_btn_one.disabled = no_sell
		_btn_bulk.disabled = no_sell


# ------------------------------------------------------------------ thao tác
func _on_slot_clicked(side: int, idx: int) -> void:
	var prev_side := _side
	var prev_idx := _idx
	_side = side
	_idx = idx
	if _selected_inst().is_empty():
		_side = -1  # bấm ô trống = bỏ chọn
		_idx = -1
	elif prev_side == side and prev_idx == idx:
		return
	refresh()


func _one_action() -> void:
	if _side == 0:
		_buy(1)
	elif _side == 1:
		_sell(1)


func _bulk_action() -> void:
	if not _qty.visible or _btn_bulk.disabled:
		return
	_qty.apply()  # nhận số đang gõ dở trong ô (vd. gõ 20 rồi bấm nút luôn)
	var n := maxi(1, int(_qty.value))
	if _side == 0:
		_buy(n)
	elif _side == 1:
		_sell(n)


func _buy(n: int) -> void:
	var inst := _selected_inst()
	if inst.is_empty() or _side != 0:
		return
	Game.pd.buy(str(inst["id"]), n)  # PlayerData.buy tự báo "Không đủ vàng / Túi đồ đã đầy" nếu thất bại
	refresh()


func _sell(n: int) -> void:
	var pd := Game.pd
	var inst := _selected_inst()
	if inst.is_empty() or _side != 1:
		return
	var idx := _idx
	pd.sell_at(idx, mini(n, int(inst.get("count", 1))))
	if pd.inventory[idx] == null:
		_side = -1  # bán hết ô này thì bỏ chọn
		_idx = -1
	refresh()
