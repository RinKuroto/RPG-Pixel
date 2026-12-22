class_name GMPanel
extends PanelContainer
## Bảng GM (cheat) để thử game. Chỉ được HUD tạo khi GM.enabled() ("gm_enabled" trong data/config.json).
## Mở / đóng bằng F1 hoặc nút "GM" trên HUD. Hành động thật nằm trong scripts/systems/gm.gd.
## 4 tab: Nhân vật (cấp, EXP, vàng, điểm), Vật phẩm (nhận đồ, bộ trang bị), Quái & Map (sinh quái, dịch chuyển), Chế độ thử (bất tử...).

const TAB_NAMES := ["Nhân vật", "Vật phẩm", "Quái & Map", "Chế độ thử"]
const ENV_WEATHER := [["", "Theo map"], ["none", "Không"], ["rain", "Mưa"], ["snow", "Tuyết"], ["storm", "Bão (mưa + sét)"], ["fireflies", "Đom đóm"], ["embers", "Tàn lửa"]]
const ENV_QUALITY := [["", "Theo dữ liệu"], ["off", "Tắt"], ["low", "Nhẹ"], ["medium", "Vừa"], ["high", "Đầy đủ"]]
const CONTENT_SIZE := Vector2(690, 392)
const COL_DIM := Color(0.6, 0.66, 0.78)
const COL_GM := Color(1.0, 0.55, 0.5)
const MULTS := {
	"dmg_x": [1, 2, 5, 10, 100, 1000],
	"speed_x": [1, 1.5, 2, 3],
	"expgold_x": [1, 2, 5, 10, 100],
	"drop_x": [1, 2, 5, 10, 100],
}
const FLAG_HELP := {
	"god": "không mất máu",
	"inf_mp": "dùng kỹ năng không tốn MP",
	"no_cd": "kỹ năng dùng liên tục",
	"one_hit": "mọi đòn của bạn hạ quái ngay (cả Boss)",
	"passive_mobs": "quái đứng im, không tấn công (để thử kỹ năng)",
	"elite_always": "hạ quái thường là ra Tinh Anh (có giới hạn số lượng)",
	"chieftain_always": "hạ Tinh Anh là ra Thủ lĩnh (có giới hạn số lượng)",
	"core_god": "thiên thạch ở phó bản không bị mất máu",
}
## [tên hiển thị, loại vật phẩm, ô trang bị] ("" = không lọc)
const CATEGORIES := [
	["Tất cả", "", ""], ["Vũ khí", "equip", "weapon"], ["Mũ", "equip", "helmet"], ["Áo", "equip", "armor"],
	["Găng", "equip", "gloves"], ["Quần", "equip", "pants"], ["Giày", "equip", "boots"],
	["Dây chuyền", "equip", "necklace"], ["Nhẫn", "equip", "ring"], ["Ngụy trang", "equip", "disguise"], ["Cánh", "equip", "wings"], ["Tiêu hao", "consumable", ""], ["Rương báu", "chest", ""], ["Nguyên liệu", "material", ""],
]
const SLOT_ORDER := ["weapon", "helmet", "armor", "gloves", "pants", "boots", "necklace", "ring", "disguise", "wings"]

var _pages: Array = []
var _tab_buttons: Array = []
var _current_tab: int = 0

var _status: Label = null
var _lv_spin: SpinBox = null
var _exp_spin: SpinBox = null
var _gold_spin: SpinBox = null
var _gem_spin: SpinBox = null
var _attr_spin: SpinBox = null
var _skill_spin: SpinBox = null

var _item_search: LineEdit = null
var _item_cat: OptionButton = null
var _death_pick: OptionButton = null  ## chọn cảnh gục để xem thử
var _env_hour: SpinBox = null
var _env_weather: OptionButton = null
var _env_quality: OptionButton = null
var _env_shadow: OptionButton = null
var _item_list: ItemList = null
var _item_count: SpinBox = null
var _set_quality: OptionButton = null
var _quality_ids: Array = []

var _mon_list: ItemList = null
var _mon_count: SpinBox = null
var _mon_elite: CheckBox = null
var _mon_chief: CheckBox = null
var _map_list: ItemList = null

var _flag_boxes: Dictionary = {}  # khoá cờ -> CheckBox
var _mult_boxes: Dictionary = {}  # khoá hệ số -> OptionButton


func _init() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	root.add_child(bar)
	bar.add_child(UIKit.label("GM", 16, COL_GM))
	var group := ButtonGroup.new()
	for i in TAB_NAMES.size():
		var b := UIKit.button(str(TAB_NAMES[i]), Vector2(0, 34))
		b.toggle_mode = true
		b.button_group = group
		var active_style := UIKit.box(Color(0.45, 0.22, 0.22), COL_GM, 6, 2, 8)
		b.add_theme_stylebox_override("pressed", active_style)
		b.add_theme_stylebox_override("hover_pressed", active_style)
		b.pressed.connect(_select_tab.bind(i))
		bar.add_child(b)
		_tab_buttons.append(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	var close_btn := UIKit.button("Đóng", Vector2(70, 34))
	close_btn.pressed.connect(hide)
	bar.add_child(close_btn)

	_status = UIKit.label("", 12, UIKit.COL_GOLD)
	root.add_child(_status)

	var area := MarginContainer.new()
	area.custom_minimum_size = CONTENT_SIZE
	root.add_child(area)
	_pages = [_build_char_page(), _build_item_page(), _build_world_page(), _build_cheat_page()]
	for p in _pages:
		area.add_child(p)
		p.hide()

	visibility_changed.connect(_on_visibility_changed)
	hide()


func _on_visibility_changed() -> void:
	if not visible or Game.pd == null:
		return
	if not Game.pd.stats_changed.is_connected(_refresh_status):
		Game.pd.stats_changed.connect(_refresh_status)
	_lv_spin.value = Game.pd.level
	_sync_cheats()
	_select_tab(_current_tab)


func _select_tab(i: int) -> void:
	_current_tab = clampi(i, 0, _pages.size() - 1)
	for k in _pages.size():
		_pages[k].visible = (k == _current_tab)
		(_tab_buttons[k] as Button).set_pressed_no_signal(k == _current_tab)
	_refresh_status()


func _refresh_status() -> void:
	var pd := Game.pd
	if pd == null or not visible:
		return
	_status.text = "Cấp %d   EXP %d/%d   Vàng %d   Gem %d   Điểm chỉ số %d   Điểm kỹ năng %d   HP %d/%d   MP %d/%d" % [
			pd.level, pd.xp, pd.exp_to_next(), pd.gold, pd.gems, pd.attr_points, pd.skill_points, pd.hp, pd.max_hp(), pd.mp, pd.max_mp()]


# ------------------------------------------------------------------ tiện ích dựng giao diện
func _spin(min_v: float, max_v: float, start: float, width: float = 110.0) -> SpinBox:
	var sb := SpinBox.new()
	sb.min_value = min_v
	sb.max_value = max_v
	sb.step = 1.0
	sb.value = start
	sb.custom_minimum_size = Vector2(width, 0)
	return sb


func _btn(text: String, on_press: Callable, width: float = 0.0) -> Button:
	var b := UIKit.button(text, Vector2(width, 32))
	b.pressed.connect(on_press)
	return b


func _hrow(parent: Control, caption: String, controls: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var cap := UIKit.label(caption, 13, Color(0.85, 0.9, 1.0))
	cap.custom_minimum_size = Vector2(120, 0)
	row.add_child(cap)
	for c in controls:
		row.add_child(c)
	return row


## Khung cuộn dọc cho một trang tab: bảng giữ nguyên kích thước CONTENT_SIZE, nội dung dài / rộng hơn thì
## hiện thanh cuộn thay vì làm bảng phình ra ngoài.
func _scroll_box() -> Array:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	return [scroll, box]


# ------------------------------------------------------------------ tab Nhân vật
func _build_char_page() -> Control:
	var made := _scroll_box()
	var scroll: ScrollContainer = made[0]
	var box: VBoxContainer = made[1]

	_lv_spin = _spin(1, int(DB.cfg("max_level", 50)), 1)
	_hrow(box, "Cấp nhân vật", [_lv_spin, _btn("Đặt cấp", _on_set_level), _btn("+1 cấp", _on_add_level.bind(1)),
			_btn("+10 cấp", _on_add_level.bind(10)), _btn("Cấp tối đa", _on_add_level.bind(9999))])
	_exp_spin = _spin(1, 999999999, 1000, 130)
	_hrow(box, "Kinh nghiệm", [_exp_spin, _btn("Cộng EXP", _on_add_exp)])
	_gold_spin = _spin(1, 999999999, 10000, 130)
	_hrow(box, "Vàng", [_gold_spin, _btn("Cộng vàng", _on_add_gold)])
	_gem_spin = _spin(1, 99999, 50, 130)
	_hrow(box, "Gem", [_gem_spin, _btn("Cộng Gem", func() -> void: GM.add_gems(int(_gem_spin.value))),
			_btn("Bộ thử rèn / khảm", func() -> void: GM.forge_kit()), _btn("Bộ thử Cánh", func() -> void: GM.wing_kit())])
	_hrow(box, "Thú", [_btn("Nhận mọi thú cưng & thú cưỡi", func() -> void: GM.give_companions()),
			_btn("Thú cưng +5 cấp", func() -> void: GM.pet_levels(5))])
	_hrow(box, "Hảo hữu", [_btn("Tối đa mọi NPC", func() -> void: GM.set_bonds(-1)), _btn("Đặt về 0", func() -> void: GM.set_bonds(0)),
			_btn("Làm mới lượt hôm nay", func() -> void: GM.reset_bond_day(false)), _btn("Xem lại mọi cảnh", func() -> void: GM.reset_bond_day(true))])
	_hrow(box, "Quà & đồng hành", [_btn("Nhận quà tặng", func() -> void: GM.give_gifts()), _btn("Mở khóa mọi đồng hành", func() -> void: GM.unlock_allies())])
	_attr_spin = _spin(1, 9999, 50)
	_hrow(box, "Điểm chỉ số", [_attr_spin, _btn("Cộng điểm", _on_add_attr_points), _btn("Đặt lại điểm đã cộng", func() -> void: GM.reset_attr_points())])
	_skill_spin = _spin(1, 999, 10)
	_hrow(box, "Điểm kỹ năng", [_skill_spin, _btn("Cộng điểm", _on_add_skill_points), _btn("Đặt lại điểm đã nâng", func() -> void: GM.reset_skill_points())])
	_hrow(box, "Kỹ năng học được", [_btn("Học mọi kỹ năng sách / NPC", func() -> void: GM.learn_all_skills()), _btn("Quên hết kỹ năng đã học", func() -> void: GM.forget_learned_skills())])
	_hrow(box, "Tiện ích", [_btn("Mọi kỹ năng tấn công lên cấp tối đa", func() -> void: GM.max_all_skills()), _btn("Hồi đầy HP / MP", func() -> void: GM.heal_full())])
	box.add_child(UIKit.label("Hạ cấp sẽ bỏ hết điểm đã cộng và tính lại theo cấp mới. Tăng cấp cộng thêm điểm của các cấp mới.", 12, COL_DIM, true))
	return scroll


func _on_set_level() -> void:
	GM.set_level(int(_lv_spin.value))
	_lv_spin.value = Game.pd.level


func _on_add_level(n: int) -> void:
	GM.set_level(Game.pd.level + n)
	_lv_spin.value = Game.pd.level


func _on_add_exp() -> void:
	GM.add_exp(int(_exp_spin.value))


func _on_add_gold() -> void:
	GM.add_gold(int(_gold_spin.value))


func _on_add_attr_points() -> void:
	GM.add_points(int(_attr_spin.value), 0)


func _on_add_skill_points() -> void:
	GM.add_points(0, int(_skill_spin.value))


# ------------------------------------------------------------------ tab Vật phẩm
func _build_item_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	box.add_child(top)
	_item_search = LineEdit.new()
	_item_search.placeholder_text = "Tìm theo tên hoặc id..."
	_item_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_search.text_changed.connect(func(_t: String) -> void: _refill_items())
	top.add_child(_item_search)
	_item_cat = OptionButton.new()
	for c in CATEGORIES:
		_item_cat.add_item(str(c[0]))
	_item_cat.item_selected.connect(func(_i: int) -> void: _refill_items())
	top.add_child(_item_cat)

	_item_list = ItemList.new()
	_item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_item_list.custom_minimum_size = Vector2(0, 230)
	_item_list.item_activated.connect(func(_i: int) -> void: _on_give_item())
	box.add_child(_item_list)

	_item_count = _spin(1, 999, 1, 90)
	_hrow(box, "Số lượng", [_item_count, _btn("Nhận vật phẩm đang chọn", _on_give_item),
			UIKit.label("(bấm đúp một dòng để nhận nhanh)", 12, COL_DIM)])

	_set_quality = OptionButton.new()
	var ranked: Array = []
	for qid in DB.qualities.keys():
		ranked.append({"id": str(qid), "rank": int(DB.qualities[qid].get("rank", 0)), "name": str(DB.qualities[qid].get("name", qid))})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["rank"]) < int(b["rank"]))
	for r in ranked:
		_set_quality.add_item(str(r["name"]))
		_quality_ids.append(str(r["id"]))
	_hrow(box, "Bộ trang bị", [_set_quality, _btn("Nhận cả bộ (lớp hiện tại)", _on_give_set), _btn("Dọn sạch túi đồ", func() -> void: GM.clear_bag())])

	_refill_items()
	return box


func _refill_items() -> void:
	_item_list.clear()
	var query := _item_search.text.strip_edges().to_lower()
	var cat: Array = CATEGORIES[_item_cat.selected]
	var rows: Array = []
	for id in DB.items.keys():
		var d: Dictionary = DB.items[id]
		if str(cat[1]) != "" and str(d.get("type", "")) != str(cat[1]):
			continue
		if str(cat[2]) != "" and str(d.get("slot", "")) != str(cat[2]):
			continue
		var item_name := str(d.get("name", id))
		if query != "" and item_name.to_lower().find(query) < 0 and str(id).to_lower().find(query) < 0:
			continue
		var order := SLOT_ORDER.find(str(d.get("slot", "")))
		var classes: Array = d.get("classes", [])
		var class_names: Array = []
		for c in classes:
			class_names.append(str(DB.classes.get(str(c), {}).get("name", c)))
		var text := item_name
		var qname := DB.quality_name(str(id))
		if qname != "":
			text = "[%s] %s" % [qname, item_name]
		if int(d.get("req_level", 0)) > 1:
			text += "   Lv %d" % int(d["req_level"])
		if not class_names.is_empty():
			text += "   - " + ", ".join(class_names)
		var key := "%02d|%s|%d|%s" % [order if order >= 0 else 99, str(classes[0]) if not classes.is_empty() else "", DB.quality_rank(str(id)), item_name]
		rows.append({"id": str(id), "text": text, "key": key})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["key"]) < str(b["key"]))
	for r in rows:
		var idx := _item_list.add_item(str(r["text"]))
		_item_list.set_item_metadata(idx, str(r["id"]))
		_item_list.set_item_custom_fg_color(idx, DB.quality_color(str(r["id"])))


func _on_give_item() -> void:
	var sel := _item_list.get_selected_items()
	if sel.is_empty():
		Game.msg("[GM] Chọn một vật phẩm trong danh sách trước", GM.OK_COLOR)
		return
	GM.give_item(str(_item_list.get_item_metadata(sel[0])), int(_item_count.value))


func _on_give_set() -> void:
	if _set_quality.selected >= 0 and _set_quality.selected < _quality_ids.size():
		GM.give_set(str(_quality_ids[_set_quality.selected]))


# ------------------------------------------------------------------ tab Quái & Map
func _build_world_page() -> Control:
	# Bọc trong ScrollContainer: bảng giữ kích thước cố định (CONTENT_SIZE), nội dung dài hơn thì cuộn dọc
	# thay vì tràn ra ngoài khung (cột "Thao tác" nhiều nút hơn chiều cao vùng nội dung).
	var made := _scroll_box()
	var scroll: ScrollContainer = made[0]
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO  # nhãn quá dài thì cuộn ngang thay vì bị cắt
	var box: VBoxContainer = made[1]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(row)

	# cột quái
	var col_mon := VBoxContainer.new()
	col_mon.custom_minimum_size = Vector2(220, 0)
	col_mon.add_theme_constant_override("separation", 6)
	row.add_child(col_mon)
	col_mon.add_child(UIKit.label("Quái", 14, UIKit.COL_GOLD))
	_mon_list = ItemList.new()
	_mon_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mon_list.custom_minimum_size = Vector2(0, 250)  # chiều cao tối thiểu; giãn theo cột cao nhất (cột Thao tác)
	_mon_list.item_selected.connect(_on_monster_selected)
	_mon_list.item_activated.connect(func(_i: int) -> void: _on_spawn())
	col_mon.add_child(_mon_list)
	var mons: Array = []
	for mid in DB.monsters.keys():
		var d: Dictionary = DB.monsters[mid]
		var boss := str(d.get("rank", "normal")) == "boss"
		var text := "%s%s   Lv %d" % ["[Boss] " if boss else "", str(d.get("name", mid)), int(d.get("level", 1))]
		mons.append({"id": str(mid), "text": text, "boss": boss, "key": "%d|%03d|%s" % [1 if boss else 0, int(d.get("level", 1)), str(mid)]})
	mons.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["key"]) < str(b["key"]))
	for m in mons:
		var idx := _mon_list.add_item(str(m["text"]))
		_mon_list.set_item_metadata(idx, str(m["id"]))
		if bool(m["boss"]):
			_mon_list.set_item_custom_fg_color(idx, Color(1.0, 0.55, 0.35))

	# cột map
	var col_map := VBoxContainer.new()
	col_map.custom_minimum_size = Vector2(170, 0)  # 220 + 170 + 230 + 2 khoảng 12 = 634, vừa vùng nội dung 690
	col_map.add_theme_constant_override("separation", 6)
	row.add_child(col_map)
	col_map.add_child(UIKit.label("Dịch chuyển tới map", 14, UIKit.COL_GOLD))
	_map_list = ItemList.new()
	_map_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_list.custom_minimum_size = Vector2(0, 250)
	_map_list.item_activated.connect(func(_i: int) -> void: _on_teleport())
	col_map.add_child(_map_list)
	var maps: Array = []
	for map_id in DB.maps.keys():
		maps.append({"id": str(map_id), "text": str(DB.maps[map_id].get("name", map_id))})
	maps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["text"]) < str(b["text"]))
	for mp in maps:
		var midx := _map_list.add_item(str(mp["text"]))
		_map_list.set_item_metadata(midx, str(mp["id"]))
	col_map.add_child(_btn("Dịch chuyển", _on_teleport))
	col_map.add_child(_btn("Mở mọi đá dịch chuyển", GM.unlock_stones))

	# cột thao tác
	var col_act := VBoxContainer.new()
	col_act.custom_minimum_size = Vector2(230, 0)
	col_act.add_theme_constant_override("separation", 8)
	row.add_child(col_act)
	col_act.add_child(UIKit.label("Thao tác", 14, UIKit.COL_GOLD))
	_mon_count = _spin(1, 50, 1, 90)
	_hrow(col_act, "Số lượng", [_mon_count])
	_mon_elite = CheckBox.new()
	_mon_elite.text = "Bản Tinh Anh (quái thường)"
	_mon_elite.toggled.connect(_on_elite_toggled)
	col_act.add_child(_mon_elite)
	_mon_chief = CheckBox.new()
	_mon_chief.text = "Bản Thủ lĩnh (quái thường)"
	_mon_chief.toggled.connect(_on_chief_toggled)
	col_act.add_child(_mon_chief)
	col_act.add_child(_btn("Sinh quái quanh người", _on_spawn))
	col_act.add_child(_btn("Gọi bù nhìn tập luyện", func() -> void: GM.spawn_dummy(int(_mon_count.value))))
	col_act.add_child(_btn("Xoá bù nhìn tập luyện", func() -> void: GM.clear_dummies()))
	col_act.add_child(_btn("Gọi Boss ngẫu nhiên", _on_force_roaming))
	col_act.add_child(_btn("Xoá Boss ngẫu nhiên", func() -> void:
		Game.roaming.clear_all()
		Game.msg("[GM] Đã xoá mọi Boss ngẫu nhiên và đặt lại giờ quay.", GM.OK_COLOR)))
	col_act.add_child(HSeparator.new())
	col_act.add_child(_btn("Đặt đủ bộ đếm Tinh Anh", func() -> void: GM.set_elite_kills(-1)))
	col_act.add_child(_btn("Xoá bộ đếm Tinh Anh", func() -> void: GM.set_elite_kills(0)))
	col_act.add_child(_btn("Hạ toàn bộ quái trong map", func() -> void: GM.kill_all()))
	col_act.add_child(_btn("Hồi sinh Boss ngay", func() -> void: GM.revive_bosses()))
	col_act.add_child(UIKit.label("Bấm đúp một quái / một map để sinh / dịch chuyển nhanh.", 12, COL_DIM, true))
	return scroll


func _selected_id(list: ItemList) -> String:
	var sel := list.get_selected_items()
	if sel.is_empty():
		return ""
	return str(list.get_item_metadata(sel[0]))


func _on_elite_toggled(on: bool) -> void:
	if on:
		_mon_chief.set_pressed_no_signal(false)


func _on_chief_toggled(on: bool) -> void:
	if on:
		_mon_elite.set_pressed_no_signal(false)


func _on_monster_selected(_i: int) -> void:
	var mid := _selected_id(_mon_list)
	var mdef: Dictionary = DB.monsters.get(mid, {})
	var normal := str(mdef.get("rank", "normal")) == "normal" and not bool(mdef.get("dummy", false))
	var flag: Variant = mdef.get("chieftain", {})
	var can_chief: bool = normal and not (typeof(flag) == TYPE_BOOL and not flag)
	_mon_elite.disabled = not normal
	_mon_chief.disabled = not can_chief
	if not normal:
		_mon_elite.set_pressed_no_signal(false)
	if not can_chief:
		_mon_chief.set_pressed_no_signal(false)


func _on_spawn() -> void:
	var mid := _selected_id(_mon_list)
	if mid == "":
		Game.msg("[GM] Chọn một loài quái trong danh sách trước", GM.OK_COLOR)
		return
	var variant := ""
	if _mon_chief.button_pressed:
		variant = "chieftain"
	elif _mon_elite.button_pressed:
		variant = "elite"
	GM.spawn_monsters(mid, int(_mon_count.value), variant)


## Chọn một Boss có khối "roaming" trong danh sách quái rồi bấm: Boss xuất hiện ngay ở map đang đứng (có thông báo, cảnh mở màn và đi tuần như thật).
func _on_force_roaming() -> void:
	var mid := _selected_id(_mon_list)
	if mid == "":
		Game.msg("[GM] Chọn một Boss trong danh sách quái trước", GM.OK_COLOR)
		return
	if not RoamingBosses.defs().has(mid):
		Game.msg("[GM] Quái này không có khối \"roaming\" (chỉ Boss ngẫu nhiên mới gọi được)", GM.OK_COLOR)
		return
	if Game.world != null and bool(Game.world.call("is_safe")):
		Game.msg("[GM] Đang ở khu an toàn: hãy dịch chuyển sang map khác để gọi Boss", GM.OK_COLOR)
		return
	if Game.roaming.force(mid):
		Game.msg("[GM] Đã gọi Boss ngẫu nhiên: %s" % str(DB.monsters[mid].get("name", mid)), GM.OK_COLOR)


func _on_teleport() -> void:
	var map_id := _selected_id(_map_list)
	if map_id == "":
		Game.msg("[GM] Chọn một map trong danh sách trước", GM.OK_COLOR)
		return
	GM.teleport(map_id)


# ------------------------------------------------------------------ tab Chế độ thử
func _build_cheat_page() -> Control:
	var made := _scroll_box()
	var scroll: ScrollContainer = made[0]
	var box: VBoxContainer = made[1]
	box.add_child(UIKit.label("Chỉ có tác dụng trong lần chơi này, không lưu vào file save. HUD hiện dòng đỏ khi đang bật.", 12, COL_DIM, true))

	for key in GM.FLAG_NAMES.keys():
		var cb := CheckBox.new()
		cb.text = "%s  (%s)" % [str(GM.FLAG_NAMES[key]), str(FLAG_HELP.get(key, ""))]
		cb.toggled.connect(_on_flag.bind(str(key)))
		box.add_child(cb)
		_flag_boxes[str(key)] = cb

	box.add_child(HSeparator.new())
	for key in GM.NUM_NAMES.keys():
		var ob := OptionButton.new()
		for v in MULTS[key]:
			ob.add_item("x%s" % UIKit.num(float(v)))
		ob.item_selected.connect(_on_mult.bind(str(key)))
		_hrow(box, str(GM.NUM_NAMES[key]), [ob])
		_mult_boxes[str(key)] = ob

	box.add_child(_btn("Tắt tất cả chế độ thử", _on_reset_cheats))
	box.add_child(HSeparator.new())
	box.add_child(UIKit.label("Phó bản", 14, UIKit.COL_GOLD))
	box.add_child(_btn("Vào phó bản (không tốn lượt)", func() -> void: GM.enter_dungeon_free()))
	box.add_child(_btn("Đặt lại lượt vào hôm nay", func() -> void: GM.reset_dungeon_runs()))
	box.add_child(_btn("Bỏ qua đợt / thời gian chờ", func() -> void: GM.dungeon_skip_wave()))
	box.add_child(_btn("Hồi đầy máu thiên thạch", func() -> void: GM.dungeon_heal_core()))
	box.add_child(HSeparator.new())
	box.add_child(UIKit.label("Cảnh gục", 14, UIKit.COL_GOLD))
	_death_pick = OptionButton.new()
	for sid in DeathScenes.scenes().keys():
		_death_pick.add_item("%s  (%s)" % [str(DeathScenes.scene(str(sid)).get("name", sid)), str(sid)])
		_death_pick.set_item_metadata(_death_pick.item_count - 1, str(sid))
	_hrow(box, "Chọn cảnh", [_death_pick])
	box.add_child(_btn("Xem thử cảnh gục (không chết thật)", _on_preview_death))
	box.add_child(_btn("Gục ngay (chết thật, có phạt)", func() -> void: GM.die_now()))
	box.add_child(HSeparator.new())
	box.add_child(UIKit.label("Môi trường (ánh sáng, thời tiết, bóng)", 14, UIKit.COL_GOLD))
	_env_hour = SpinBox.new()
	_env_hour.min_value = 0.0
	_env_hour.max_value = 24.0
	_env_hour.step = 0.5
	_env_hour.value = 12.0
	_hrow(box, "Giờ trong game", [_env_hour, _btn("Đặt giờ", func() -> void: GM.env_set_hour(_env_hour.value)),
		_btn("Theo đồng hồ", func() -> void: GM.env_set_hour(-1.0))])
	_hrow(box, "Nhanh", [_btn("Sáng", func() -> void: GM.env_set_hour(7.0)), _btn("Trưa", func() -> void: GM.env_set_hour(12.0)),
		_btn("Chiều", func() -> void: GM.env_set_hour(18.0)), _btn("Đêm", func() -> void: GM.env_set_hour(23.0))])
	_env_weather = OptionButton.new()
	for i in ENV_WEATHER.size():
		_env_weather.add_item(str(ENV_WEATHER[i][1]))
	_env_weather.item_selected.connect(func(i: int) -> void: GM.env_set_weather(str(ENV_WEATHER[i][0])))
	_hrow(box, "Thời tiết", [_env_weather])
	_env_quality = OptionButton.new()
	for i in ENV_QUALITY.size():
		_env_quality.add_item(str(ENV_QUALITY[i][1]))
	_env_quality.item_selected.connect(func(i: int) -> void: GM.env_set_quality(str(ENV_QUALITY[i][0])))
	_hrow(box, "Chất lượng", [_env_quality])
	_env_shadow = OptionButton.new()
	for t in ["Bóng: theo map", "Bóng: tắt", "Bóng: bật"]:
		_env_shadow.add_item(str(t))
	_env_shadow.item_selected.connect(func(i: int) -> void: GM.env_set_shadows(i - 1))
	_hrow(box, "Bóng đổ", [_env_shadow])
	box.add_child(_btn("Môi trường về theo map", func() -> void:
		GM.env_reset()
		_env_weather.select(0)
		_env_quality.select(0)
		_env_shadow.select(0)))
	return scroll


func _on_preview_death() -> void:
	if _death_pick == null or _death_pick.item_count == 0:
		return
	GM.preview_death_scene(str(_death_pick.get_item_metadata(_death_pick.selected)))


func _on_flag(on: bool, key: String) -> void:
	Game.cheats[key] = on


func _on_mult(index: int, key: String) -> void:
	var values: Array = MULTS[key]
	Game.cheats[key] = float(values[clampi(index, 0, values.size() - 1)])


func _on_reset_cheats() -> void:
	Game.cheats.clear()
	_sync_cheats()


## Đồng bộ ô tick / danh sách chọn với Game.cheats (khi mở bảng hoặc sau khi tắt hết).
func _sync_cheats() -> void:
	for key in _flag_boxes.keys():
		(_flag_boxes[key] as CheckBox).set_pressed_no_signal(bool(Game.cheats.get(key, false)))
	for key in _mult_boxes.keys():
		var values: Array = MULTS[key]
		var cur := float(Game.cheats.get(key, 1.0))
		var pick := 0
		for i in values.size():
			if is_equal_approx(float(values[i]), cur):
				pick = i
		(_mult_boxes[key] as OptionButton).select(pick)
