class_name CharacterInfoTab
extends Control
## Tab "Thông tin": nhân vật + trang bị đang mang (bên trái), bảng chỉ số hiện tại (bên phải).
## Đưa trỏ chuột vào một món trang bị: hiện bảng thông tin. Bấm vào món đó: cột phải đổi sang khung chi tiết
## (chỉ để xem) có nút "Tháo trang bị" và "Quay lại".
## Mỗi cấp nhân vật nhận 5 điểm cộng chỉ số: phần "Điểm cộng chỉ số" cho cộng vào Sức mạnh / Nhanh nhẹn / Thể lực / Tinh thần.
## Trang gồm 3 khối đặt tự do (UiLayout, data/ui_panels.json): info.char (nhân vật + danh hiệu), info.equip (ô trang bị), info.stats (chỉ số).

## Thứ tự các ô trang bị trong lưới 3 cột (ô có trong PlayerData.SLOTS mà thiếu ở đây sẽ được thêm vào cuối).
const EQUIP_LAYOUT := ["helmet", "necklace", "weapon", "armor", "gloves", "ring1", "pants", "boots", "ring2", "disguise", "wings"]
## Các chỉ số cơ bản: [khoá, tên hiển thị].
const GEAR_STATS := [["hp", "Máu (HP)"], ["mp", "Năng lượng (MP)"], ["atk", "Tấn công"], ["def", "Giáp"], ["speed", "Tốc độ"]]
## Các chỉ số nâng cao lấy từ trang bị / kỹ năng bị động: [khoá trong stat_rules.json, tên hiển thị].
const ADV_STATS := [
	["dmg_pct", "Sát thương"], ["crit", "Chí mạng"], ["crit_dmg", "Sát thương chí mạng"],
	["dmg_reduce", "Giảm sát thương"], ["effect_resist", "Kháng hiệu ứng"], ["dodge", "Né đòn"],
	["hp_regen", "Hồi HP / 5 giây"], ["mp_regen", "Hồi Mana / 5 giây"], ["expgold_pct", "EXP và Vàng"],
	["attack_skill_lv", "Kỹ năng tấn công"], ["passive_lv", "Kỹ năng bị động"],
	["light_dmg", "Sát thương ánh sáng"], ["dark_dmg", "Sát thương bóng tối"],
]
const COL_DIM := Color(0.6, 0.66, 0.78)
const COL_UP := Color(0.5, 1.0, 0.6)
const COL_CAP := Color(1.0, 0.75, 0.35)

var _title: Label = null
var _equip: Dictionary = {}
var _stat_value: Dictionary = {}  # khoá chỉ số -> Label giá trị tổng
var _stat_bonus: Dictionary = {}  # khoá chỉ số -> Label phần cộng thêm
var _misc: Dictionary = {}  # khoá -> Label (vàng, thời gian chơi)
var _exp_label: Label = null
var _bar_exp: StatBar = null
var _effects: Label = null
var _attr_header: Label = null
var _attr_rows: Dictionary = {}  # khoá thuộc tính -> {"name","val","fx","b1","b5"}
var _effect_timer: float = 0.0

var _stats_view: Control = null  # bảng chỉ số (mặc định)
var _detail_view: VBoxContainer = null  # chi tiết món trang bị được bấm
var _detail_box: VBoxContainer = null
var _selected_slot: String = ""


func _init() -> void:
	_build_left()
	_build_right()


## Bỏ chọn món trang bị (quay về bảng chỉ số). CharacterPanel gọi mỗi lần mở bảng / chuyển về tab này.
func reset_selection() -> void:
	_selected_slot = ""


func _build_left() -> void:
	var head := VBoxContainer.new()
	head.custom_minimum_size = Vector2(230, 0)
	head.add_theme_constant_override("separation", 5)
	UiLayout.add_block(self, "info.char", head)
	head.add_child(CharacterView.new())
	_title = UIKit.label("", 13, UIKit.COL_GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_title)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(230, 0)
	left.add_theme_constant_override("separation", 5)
	UiLayout.add_block(self, "info.equip", left)
	left.add_child(UIKit.label("Trang bị đang mang (bấm để xem / tháo)", 12, Color(0.7, 0.75, 0.85)))

	var layout: Array = EQUIP_LAYOUT.duplicate()
	for slot in PlayerData.SLOTS:
		if not (slot in layout):
			layout.append(slot)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	left.add_child(grid)
	for slot in layout:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 1)
		var ic := IconRect.new(46.0)
		ic.tip_opts = {"equipped": true}
		ic.clicked.connect(_on_equip_clicked.bind(slot))
		_equip[slot] = ic
		cell.add_child(ic)
		var cap := UIKit.label(str(PlayerData.SLOT_NAMES.get(slot, slot)), 10, Color(0.65, 0.7, 0.85))
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(cap)
		grid.add_child(cell)


func _build_right() -> void:
	var holder := VBoxContainer.new()
	UiLayout.add_block(self, "info.stats", holder)

	# --- bảng chỉ số (có thanh cuộn vì nhiều chỉ số)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	holder.add_child(scroll)
	_stats_view = scroll
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 5)
	scroll.add_child(right)
	right.add_child(UIKit.label("Chỉ số hiện tại", 16, UIKit.COL_GOLD))

	_exp_label = UIKit.label("", 12, Color(0.75, 0.82, 0.95))
	right.add_child(_exp_label)
	_bar_exp = StatBar.new()
	_bar_exp.fill = Color(0.3, 0.6, 1.0)
	_bar_exp.custom_minimum_size = Vector2(0, 16)
	right.add_child(_bar_exp)

	_build_attr_section(right)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 3)
	right.add_child(grid)
	grid.add_child(UIKit.label("", 12))
	grid.add_child(UIKit.label("Tổng", 12, COL_DIM))
	grid.add_child(UIKit.label("Cộng thêm", 12, COL_DIM))
	for def in GEAR_STATS:
		_add_stat_row(grid, str(def[0]), str(def[1]), 14)
	grid.add_child(UIKit.label("Chỉ số nâng cao", 12, UIKit.COL_GOLD))
	grid.add_child(UIKit.label("", 12))
	grid.add_child(UIKit.label("", 12))
	for def in ADV_STATS:
		_add_stat_row(grid, str(def[0]), str(def[1]), 13)

	right.add_child(HSeparator.new())
	var misc := GridContainer.new()
	misc.columns = 2
	misc.add_theme_constant_override("h_separation", 18)
	misc.add_theme_constant_override("v_separation", 3)
	right.add_child(misc)
	for def in [["gold", "Vàng"], ["gems", "Gem"], ["play_time", "Thời gian chơi"]]:
		var l := UIKit.label(str(def[1]), 13, Color(0.85, 0.9, 1.0))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		misc.add_child(l)
		_misc[str(def[0])] = UIKit.label("", 13)
		misc.add_child(_misc[str(def[0])])

	right.add_child(HSeparator.new())
	right.add_child(UIKit.label("Hiệu ứng đang có", 13, UIKit.COL_GOLD))
	_effects = UIKit.label("", 12, Color(0.8, 0.9, 1.0), true)
	_effects.custom_minimum_size = Vector2(250, 0)
	right.add_child(_effects)

	# --- khung chi tiết món trang bị được bấm
	_detail_view = VBoxContainer.new()
	_detail_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_view.add_theme_constant_override("separation", 8)
	holder.add_child(_detail_view)
	_detail_view.add_child(UIKit.label("Chi tiết trang bị", 16, UIKit.COL_GOLD))
	_detail_box = VBoxContainer.new()
	_detail_view.add_child(_detail_box)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	var btn_unequip := UIKit.button("Tháo trang bị", Vector2(130, 34))
	btn_unequip.pressed.connect(_on_unequip_pressed)
	var btn_back := UIKit.button("Quay lại", Vector2(100, 34))
	btn_back.pressed.connect(_on_back_pressed)
	btns.add_child(btn_unequip)
	btns.add_child(btn_back)
	_detail_view.add_child(btns)
	_detail_view.hide()


## Phần "Điểm cộng chỉ số": mỗi thuộc tính một khối (tên, điểm đã cộng, nút +1 / +5, dòng mô tả hiệu quả mỗi điểm).
func _build_attr_section(right: VBoxContainer) -> void:
	right.add_child(HSeparator.new())
	_attr_header = UIKit.label("", 14, UIKit.COL_GOLD)
	right.add_child(_attr_header)
	var cfg: Dictionary = DB.cfg("attributes", {})
	for key in cfg.keys():
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		right.add_child(box)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		var name_l := UIKit.label(str(cfg[key].get("name", key)), 13, Color(0.85, 0.9, 1.0))
		name_l.custom_minimum_size = Vector2(86, 0)
		row.add_child(name_l)
		var val_l := UIKit.label("0", 13, COL_UP)
		val_l.custom_minimum_size = Vector2(76, 0)
		row.add_child(val_l)
		var b1 := UIKit.button("+1", Vector2(40, 26))
		b1.pressed.connect(_on_add_attr.bind(str(key), 1))
		row.add_child(b1)
		var b5 := UIKit.button("+5", Vector2(40, 26))
		b5.pressed.connect(_on_add_attr.bind(str(key), 5))
		row.add_child(b5)
		var fx_l := UIKit.label("", 11, COL_DIM, true)
		fx_l.custom_minimum_size = Vector2(250, 0)
		box.add_child(fx_l)
		_attr_rows[str(key)] = {"name": name_l, "val": val_l, "fx": fx_l, "b1": b1, "b5": b5}


func _on_add_attr(key: String, n: int) -> void:
	Game.pd.add_attr(key, n)  # PlayerData phát stats_changed -> bảng tự làm mới


func _refresh_attrs(pd: PlayerData) -> void:
	_attr_header.text = "Điểm cộng chỉ số: %d" % pd.attr_points
	_attr_header.add_theme_color_override("font_color", COL_UP if pd.attr_points > 0 else UIKit.COL_GOLD)
	for key in _attr_rows.keys():
		var r: Dictionary = _attr_rows[key]
		var active := pd.attr_active(str(key))
		var gear_pts := pd.attr_gear_bonus(str(key))  # điểm cộng thêm từ trang bị (Cánh...)
		(r["val"] as Label).text = str(pd.attr_value(str(key))) if gear_pts <= 0 else "%d (+%d)" % [pd.attr_value(str(key)), gear_pts]
		var can := active and pd.attr_points > 0
		(r["b1"] as Button).disabled = not can
		(r["b5"] as Button).disabled = not can
		var fx: Label = r["fx"]
		if active:
			fx.text = "Mỗi điểm: " + _attr_effect_text(pd, str(key))
			fx.add_theme_color_override("font_color", COL_DIM)
		else:
			fx.text = "Vô hiệu với %s" % str(pd.class_def().get("name", ""))
			fx.add_theme_color_override("font_color", Color(0.9, 0.5, 0.45))


func _attr_effect_text(pd: PlayerData, key: String) -> String:
	var parts: Array = []
	var fx: Dictionary = pd.attr_effects(key)
	for st in fx.keys():
		var d := ItemGen.stat_def(str(st))
		parts.append("%s +%s%s" % [str(d.get("name", st)), UIKit.num(float(fx[st])), str(d.get("unit", ""))])
	return ", ".join(parts)


func _add_stat_row(grid: GridContainer, key: String, label_text: String, font_size: int) -> void:
	var name_label := UIKit.label(label_text, font_size, Color(0.85, 0.9, 1.0))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(name_label)
	_stat_value[key] = UIKit.label("", font_size)
	grid.add_child(_stat_value[key])
	_stat_bonus[key] = UIKit.label("", font_size, COL_UP)
	grid.add_child(_stat_bonus[key])


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_effect_timer += delta
	if _effect_timer >= 0.25:  # đồng hồ hồi hiệu ứng nhích theo thời gian
		_effect_timer = 0.0
		_refresh_effects()


func refresh() -> void:
	var pd := Game.pd
	if pd == null or not is_visible_in_tree():
		return
	if _selected_slot != "" and pd.equipped(_selected_slot).is_empty():
		_selected_slot = ""  # món đang xem vừa được tháo / không còn
	_title.text = "%s  -  %s  Lv.%d" % [pd.player_name, pd.class_def().get("name", "?"), pd.level]
	for slot in _equip.keys():
		var ic: IconRect = _equip[slot]
		ic.set_instance(pd.equipped(str(slot)))
		ic.selected = (str(slot) == _selected_slot)
		ic.queue_redraw()

	_stats_view.visible = (_selected_slot == "")
	_detail_view.visible = (_selected_slot != "")
	if _selected_slot != "":
		_refresh_detail(pd)
		return

	var need := pd.exp_to_next()
	if need > 0:
		_exp_label.text = "Kinh nghiệm  (%d%%)" % int(100.0 * float(pd.xp) / float(need))
		_bar_exp.show_text = true
		_bar_exp.set_values(pd.xp, need)
	else:
		_exp_label.text = "Kinh nghiệm  (cấp tối đa)"
		_bar_exp.show_text = false
		_bar_exp.set_values(1.0, 1.0)

	_refresh_attrs(pd)
	_set_stat("hp", "%d / %d" % [pd.hp, pd.max_hp()], pd.equip_bonus("hp"))
	_set_stat("mp", "%d / %d" % [pd.mp, pd.max_mp()], pd.equip_bonus("mp"))
	_set_stat("atk", str(pd.atk()), pd.equip_bonus("atk"))
	_set_stat("def", str(pd.defense()), pd.equip_bonus("def"))
	_set_stat("speed", str(int(pd.speed())), pd.equip_bonus("speed"))
	for def in ADV_STATS:
		_set_adv(str(def[0]), pd)

	_misc["gold"].text = str(pd.gold)
	_misc["gems"].text = str(pd.gems)
	_misc["play_time"].text = _format_time(pd.play_time)
	_refresh_effects()


func _set_stat(key: String, total: String, bonus: float) -> void:
	_stat_value[key].text = total
	var b: Label = _stat_bonus[key]
	if bonus > 0.0:
		b.text = "+%d" % int(bonus)
		b.add_theme_color_override("font_color", COL_UP)
	else:
		b.text = "-"
		b.add_theme_color_override("font_color", Color(0.45, 0.5, 0.6))


## Một dòng chỉ số nâng cao: "Tổng" là giá trị đang có hiệu lực (đã gồm gốc), "Cộng thêm" là phần từ trang bị / bị động.
func _set_adv(key: String, pd: PlayerData) -> void:
	var total := ""
	match key:
		"crit":
			total = "%.1f%%" % (pd.crit_chance() * 100.0)
		"crit_dmg":
			total = "x" + UIKit.num(pd.crit_multiplier())
		"hp_regen":
			total = "%.2f%%" % pd.hp_regen_pct()
		"mp_regen":
			total = "%.2f%%" % pd.mp_regen_pct()
		"attack_skill_lv", "passive_lv":
			total = "+%d" % int(pd.gear_stat(key))
		_:
			var unit := str(ItemGen.stat_def(key).get("unit", ""))
			total = ItemGen.fmt_value(key, pd.stat(key)) + unit
	_stat_value[key].text = total

	var b: Label = _stat_bonus[key]
	var v := pd.gear_stat(key)
	if v <= 0.0 or key in ["attack_skill_lv", "passive_lv"]:
		b.text = "-" if v <= 0.0 else "+%d cấp" % int(v)
		b.add_theme_color_override("font_color", COL_UP if v > 0.0 else Color(0.45, 0.5, 0.6))
		return
	var pct := "%" if str(ItemGen.stat_def(key).get("unit", "")).begins_with("%") else ""
	b.text = "+" + ItemGen.fmt_value(key, v) + pct
	b.add_theme_color_override("font_color", COL_UP)
	if pd.is_capped(key):
		b.text += " (tối đa %d%%)" % int(DB.stat_rules.get("caps", {}).get(key, 0))
		b.add_theme_color_override("font_color", COL_CAP)


## Khung chi tiết món trang bị đang chọn: chỉ để xem, kèm nút Tháo trang bị.
func _refresh_detail(pd: PlayerData) -> void:
	for c in _detail_box.get_children():
		_detail_box.remove_child(c)
		c.queue_free()
	var inst := pd.equipped(_selected_slot)
	var slot_label := UIKit.label("Ô trang bị: %s" % PlayerData.SLOT_NAMES.get(_selected_slot, _selected_slot), 12, COL_DIM)
	_detail_box.add_child(slot_label)
	_detail_box.add_child(ItemInfo.body(inst, {"equipped": true}))


## Liệt kê hiệu ứng (buff / làm chậm) đang tác động lên nhân vật ngoài thế giới.
func _refresh_effects() -> void:
	if _effects == null:
		return
	var lines: Array = []
	var p := Game.player
	if p != null and is_instance_valid(p):
		for stat in p.buffs.keys():
			var b: Dictionary = p.buffs[stat]
			lines.append("- %s %+d%%  (còn %d giây)" % [UIKit.stat_name(str(stat)), int(round(float(b["amount"]) * 100.0)), ceili(float(b["time"]))])
		if p.slow_timer > 0.0:
			lines.append("- Bị làm chậm %d%%  (còn %d giây)" % [int(round(p.slow_pct * 100.0)), ceili(p.slow_timer)])
	var pd := Game.pd
	if pd != null:
		for kind in ItemEffects.KIND_ORDER:
			var amt := pd.item_buff(str(kind))
			if amt > 0.0:
				var ib: Dictionary = pd.item_buffs[str(kind)]
				lines.append("- %s  (còn %s)" % [ItemEffects.buff_text(str(kind), amt), ItemEffects.clock_text(float(ib.get("time", 0.0)))])
		if pd.hunger_enabled():
			lines.append("- Điểm đói: %d / %d%s" % [int(pd.hunger_now()), int(pd.hunger_max()), "  (HẾT ĐÓI: không đánh quái được)" if pd.hunger_empty() else ""])
	_effects.text = "\n".join(lines) if not lines.is_empty() else "Không có"


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	@warning_ignore("integer_division")
	var hours := total / 3600
	@warning_ignore("integer_division")
	var minutes := (total % 3600) / 60
	return "%d giờ %02d phút" % [hours, minutes]


## Bấm ô trang bị: chỉ mở khung chi tiết (không tháo ngay). Ô trống thì bỏ qua.
func _on_equip_clicked(slot: String) -> void:
	if Game.pd.equipped(slot).is_empty():
		return
	_selected_slot = slot
	refresh()


func _on_unequip_pressed() -> void:
	if _selected_slot == "":
		return
	if Game.pd.unequip(_selected_slot):
		_selected_slot = ""
	refresh()


func _on_back_pressed() -> void:
	_selected_slot = ""
	refresh()
