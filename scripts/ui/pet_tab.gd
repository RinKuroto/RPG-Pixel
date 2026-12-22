class_name PetTab
extends Control
## Tab "Thú cưng": danh sách thú cưng, thú cưỡi và đồng hành (NPC đã chiêu mộ) ở bên trái, chi tiết mục đang chọn ở bên phải.
## Thú cưng: triệu hồi / cất, xem cấp, EXP và các chiêu (mở theo cấp). Thú cưỡi: chọn con để cưỡi, cưỡi / xuống.
## Con chưa có vẫn hiện (mờ) kèm cách kiếm. Mô tả dài thì cuộn.

const COL_DIM := Color(0.62, 0.68, 0.8)
const COL_OK := Color(0.55, 1.0, 0.6)
const COL_BAD := Color(1.0, 0.6, 0.5)

var _sel: String = ""  ## "pet:<id>", "mount:<id>" hoặc "ally:<id>"
var _list: VBoxContainer = null
var _detail: VBoxContainer = null
var _detail_scroll: ScrollContainer = null
var _actions: HBoxContainer = null  ## nút hành động ở đáy cột phải (triệu hồi, cưỡi...)
var _sig: int = 0


func _init() -> void:
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	UiLayout.add_block(self, "pets.list", left)  # khối danh sách thú
	left.add_child(UIKit.label("Thú cưng & thú cưỡi", 16, UIKit.COL_GOLD))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(250, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", UIKit.sub_box(Color(0.09, 0.12, 0.2), UIKit.COL_BORDER.darkened(0.3), 8, 1, 10))
	UiLayout.add_block(self, "pets.detail", right)  # khối chi tiết thú
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 6)
	right.add_child(rbox)
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rbox.add_child(_detail_scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 6)
	_detail_scroll.add_child(_detail)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 8)
	rbox.add_child(_actions)


func reset_selection() -> void:
	_sel = ""
	_sig = 0


func refresh() -> void:
	var pd := Game.pd
	if pd == null or not is_visible_in_tree():
		return
	if _sel == "" or not _exists(_sel):
		_sel = ("pet:" + pd.active_pet) if pd.active_pet != "" else ""
		if _sel == "" and not pd.pets.is_empty():
			_sel = "pet:" + str(pd.pets.keys()[0])
		if _sel == "" and not pd.mounts.is_empty():
			_sel = "mount:" + str(pd.mounts[0])
		if _sel == "" and not DB.pets.is_empty():
			_sel = "pet:" + str(DB.pets.keys()[0])
	var sig := str([pd.pets, pd.mounts, pd.active_pet, pd.active_mount, pd.mounted, pd.level, pd.atk(), _sel, pd.allies, pd.active_allies, pd.bonds]).hash()
	if sig == _sig:
		return
	_sig = sig
	_rebuild_list(pd)
	_rebuild_detail(pd)


func _exists(key: String) -> bool:
	var parts := key.split(":")
	if parts.size() != 2:
		return false
	if parts[0] == "ally":
		return Bonds.can_recruit(parts[1])
	return DB.pets.has(parts[1]) if parts[0] == "pet" else DB.mounts.has(parts[1])


func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


# ------------------------------------------------------------------ danh sách
func _rebuild_list(pd: PlayerData) -> void:
	_clear(_list)
	_list.add_child(UIKit.label("Thú cưng (%d / %d)" % [pd.pets.size(), DB.pets.size()], 13, Color(0.7, 0.85, 1.0)))
	for id in DB.pets.keys():
		var d: Dictionary = DB.pets[id]
		var owned := pd.owns_pet(str(id))
		var tag := ""
		if owned:
			tag = "Lv.%d" % pd.pet_level(str(id)) + ("  [Đang theo]" if pd.active_pet == str(id) else "")
		else:
			tag = "Chưa có"
		_list.add_child(_row("pet:" + str(id), d, tag, owned, str(d.get("name", id)) + "  (%s)" % Companions.move_name(str(id))))
	_list.add_child(UIKit.label("Thú cưỡi (%d / %d)" % [pd.mounts.size(), DB.mounts.size()], 13, Color(0.7, 0.85, 1.0)))
	for id in DB.mounts.keys():
		var d: Dictionary = DB.mounts[id]
		var owned := pd.owns_mount(str(id))
		var tag := "+%d%% tốc độ" % int(d.get("speed_pct", 0)) if owned else "Chưa có"
		if owned and pd.active_mount == str(id):
			tag += "  [Đang chọn]"
		_list.add_child(_row("mount:" + str(id), d, tag, owned, str(d.get("name", id))))
	var recruits := _recruitable()
	if not recruits.is_empty():
		_list.add_child(UIKit.label("Đồng hành (%d / %d)" % [pd.allies.size(), recruits.size()], 13, Color(0.7, 0.85, 1.0)))
		for nid in recruits:
			var nd: Dictionary = DB.npcs[nid]
			var owned2 := pd.is_ally(str(nid))
			var tag2 := "Chưa chiêu mộ"
			if owned2:
				tag2 = "Hảo hữu: %s" % Bonds.level_title(str(nid), pd.bond_level(str(nid))) + ("  [Đang đi cùng]" if pd.is_ally_active(str(nid)) else "")
			_list.add_child(_row("ally:" + str(nid), {"color": nd.get("color", "#ffffff")}, tag2, owned2, str(nd.get("name", nid))))


func _row(key: String, d: Dictionary, tag: String, owned: bool, title: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = key == _sel
	b.custom_minimum_size = Vector2(0, 48)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 6.0
	box.offset_right = -6.0
	box.add_theme_constant_override("separation", 8)
	var ic := CompanionIcon.new(38.0)
	ic.setup(d, not owned)
	box.add_child(ic)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_col := Color.from_string(str(d.get("color", "#ffffff")), Color.WHITE).lightened(0.3) if owned else COL_DIM
	col.add_child(UIKit.label(title, 13, name_col))
	col.add_child(UIKit.label(tag, 11, COL_OK if owned else COL_DIM))
	box.add_child(col)
	b.add_child(box)
	b.pressed.connect(func() -> void:
		_sel = key
		_sig = 0
		refresh())
	return b


# ------------------------------------------------------------------ chi tiết
func _rebuild_detail(pd: PlayerData) -> void:
	var keep_scroll := _detail_scroll.scroll_vertical
	_clear(_detail)
	_clear(_actions)
	if _sel == "":
		_detail.add_child(UIKit.label("Chưa có thú cưng hay thú cưỡi nào.", 13, COL_DIM, true))
		return
	var parts := _sel.split(":")
	if parts[0] == "pet":
		_detail_pet(pd, parts[1])
	elif parts[0] == "ally":
		_detail_ally(pd, parts[1])
	else:
		_detail_mount(pd, parts[1])
	_detail_scroll.set_deferred("scroll_vertical", keep_scroll)


func _head(d: Dictionary, owned: bool, name_text: String, sub: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var ic := CompanionIcon.new(54.0)
	ic.setup(d, not owned)
	row.add_child(ic)
	var col := VBoxContainer.new()
	col.add_child(UIKit.label(name_text, 17, Color.from_string(str(d.get("color", "#ffffff")), Color.WHITE).lightened(0.3)))
	col.add_child(UIKit.label(sub, 12, COL_DIM))
	row.add_child(col)
	_detail.add_child(row)
	_detail.add_child(HSeparator.new())


func _wrap(text: String, size: int = 13, col: Color = Color(0.85, 0.9, 1.0)) -> void:
	var l := UIKit.label(text, size, col, true)
	l.custom_minimum_size = Vector2(300, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_child(l)


func _detail_pet(pd: PlayerData, id: String) -> void:
	var d: Dictionary = DB.pets.get(id, {})
	var owned := pd.owns_pet(id)
	var lv := pd.pet_level(id)
	_head(d, owned, str(d.get("name", id)), "%s  -  %s" % [Companions.move_name(id), str(d.get("role", ""))])
	_wrap(str(d.get("desc", "")))
	if not owned:
		_wrap("Cách có: " + str(d.get("source", "")), 12, UIKit.COL_GOLD)
		return
	var need := Companions.exp_to_next(lv)
	_detail.add_child(UIKit.label("Cấp %d / %d" % [lv, Companions.max_level()], 13, UIKit.COL_GOLD))
	var bar := StatBar.new()
	bar.fill = Color(0.9, 0.75, 0.2)
	bar.custom_minimum_size = Vector2(200, 12)
	bar.font_size = 9
	bar.set_values(pd.pet_exp(id) if need > 0 else 1, need if need > 0 else 1)
	_detail.add_child(bar)
	var a: Dictionary = d.get("attack", {})
	var dmg := int(round(Companions.pet_attack(float(pd.atk()), id, lv)))
	_wrap("Tấn công cơ bản: khoảng %d (%s, tầm %d, mỗi %s giây). Sức mạnh tăng theo cấp thú cưng." % [
			dmg, "cận chiến" if str(a.get("kind", "melee")) == "melee" else "tầm xa", int(a.get("range", 34)), UIKit.num(float(a.get("cooldown", 1.0)))], 12, COL_DIM)
	_wrap("Chỉ ra tay khi bạn đang đánh hoặc bị quái đuổi; không tham chiến lúc bạn đang cưỡi thú.", 11, COL_DIM)
	_detail.add_child(UIKit.label("Chiêu thức", 14, UIKit.COL_GOLD))
	for raw in Companions.skills_of(id):
		var sk: Dictionary = raw
		var open := Companions.skill_unlocked(sk, lv)
		var scol := Color.from_string(str(sk.get("color", "#ffffff")), Color.WHITE)
		_detail.add_child(UIKit.label(str(sk.get("name", "?")) + ("" if open else "   (mở ở cấp %d)" % int(sk.get("unlock_level", 1))), 13, scol if open else COL_DIM))
		_wrap(str(sk.get("desc", "")), 12, Color(0.85, 0.9, 1.0) if open else COL_DIM)
		_wrap(Companions.skill_text(sk, lv), 11, COL_DIM)

	var active := pd.active_pet == id
	var b := UIKit.button("Cất thú cưng" if active else "Triệu hồi", Vector2(130, 34))
	b.pressed.connect(func() -> void: pd.summon_pet("" if active else id))
	_actions.add_child(b)


## Các NPC có thể chiêu mộ (có "recruit" trong khối "bond").
func _recruitable() -> Array:
	var out: Array = []
	for nid in DB.npcs.keys():
		if Bonds.can_recruit(str(nid)):
			out.append(str(nid))
	return out


func _detail_ally(pd: PlayerData, id: String) -> void:
	var nd: Dictionary = DB.npcs.get(id, {})
	var r := Bonds.recruit_def(id)
	var owned := pd.is_ally(id)
	var lv := Bonds.ally_level(id, pd)
	_head({"color": nd.get("color", "#ffffff")}, owned, str(nd.get("name", id)), "Đồng hành  -  %s" % str(r.get("role", "")))
	_wrap(str(r.get("desc", "")))
	var pts := pd.bond_points(id)
	var idx := Bonds.level_index(id, pts)
	var nxt := Bonds.next_at(id, idx)
	_detail.add_child(UIKit.label("Hảo hữu: %s  (%s)" % [Bonds.level_title(id, idx), "%d điểm, tối đa" % pts if nxt < 0 else "%d / %d" % [pts, nxt]], 13, Color(1.0, 0.72, 0.86)))
	if not owned:
		var need := int(r.get("at", 0))
		var cost_v: Variant = r.get("cost", {})
		var cost := int((cost_v as Dictionary).get("gold", 0)) if typeof(cost_v) == TYPE_DICTIONARY else 0
		_wrap("Cách có: tăng hảo hữu với %s tới %d điểm (trò chuyện mỗi ngày, tặng quà), rồi chọn \"Mời đi cùng\" khi nói chuyện%s." % [
				str(nd.get("name", id)), need, " (mất %d vàng lần đầu)" % cost if cost > 0 else ""], 12, UIKit.COL_GOLD)
	_detail.add_child(UIKit.label("Cấp đồng hành %d  -  sức mạnh x%s" % [lv, UIKit.num(Bonds.ally_power(lv))], 13, UIKit.COL_GOLD))
	var a: Dictionary = r.get("attack", {})
	var dmg := int(round(float(pd.atk()) * float(r.get("atk_ratio", 0.5)) * Bonds.ally_power(lv)))
	_wrap("Tấn công cơ bản: khoảng %d (%s, tầm %d, mỗi %s giây). Chỉ ra tay khi bạn đang đánh hoặc bị quái đuổi." % [
			dmg, "cận chiến" if str(a.get("kind", "melee")) == "melee" else "tầm xa", int(a.get("range", 34)), UIKit.num(float(a.get("cooldown", 1.0)))], 12, COL_DIM)
	_detail.add_child(UIKit.label("Chiêu thức", 14, UIKit.COL_GOLD))
	for raw in r.get("skills", []):
		var sk: Dictionary = raw
		var open := Companions.skill_unlocked(sk, lv)
		var scol := Color.from_string(str(sk.get("color", "#ffffff")), Color.WHITE)
		_detail.add_child(UIKit.label(str(sk.get("name", "?")) + ("" if open else "   (mở ở cấp %d)" % int(sk.get("unlock_level", 1))), 13, scol if open else COL_DIM))
		_wrap(str(sk.get("desc", "")), 12, Color(0.85, 0.9, 1.0) if open else COL_DIM)
		_wrap(Companions.skill_text(sk, lv), 11, COL_DIM)
	if owned:
		var active := pd.is_ally_active(id)
		var b := UIKit.button("Chia tay" if active else "Triệu tập", Vector2(130, 34))
		b.pressed.connect(func() -> void:
			if active:
				pd.dismiss_ally(id)
			else:
				pd.recruit(id))
		_actions.add_child(b)


func _detail_mount(pd: PlayerData, id: String) -> void:
	var d: Dictionary = DB.mounts.get(id, {})
	var owned := pd.owns_mount(id)
	_head(d, owned, str(d.get("name", id)), "Thú cưỡi  -  +%d%% tốc độ chạy" % int(d.get("speed_pct", 0)))
	_wrap(str(d.get("desc", "")))
	var need := int(d.get("req_level", 1))
	_wrap("Yêu cầu cấp %d. Khi cưỡi, đánh thường hoặc dùng kỹ năng sẽ tự xuống thú; thú cưng không tham chiến lúc bạn đang cưỡi." % need,
			12, COL_OK if pd.level >= need else COL_BAD)
	if not owned:
		_wrap("Cách có: " + str(d.get("source", "")), 12, UIKit.COL_GOLD)
		return
	var riding := pd.mounted and pd.active_mount == id
	var b := UIKit.button("Xuống thú" if riding else "Cưỡi", Vector2(130, 34))
	b.disabled = not riding and pd.level < need
	b.pressed.connect(func() -> void: _on_ride(id))
	_actions.add_child(b)
	if pd.active_mount != id:
		var b2 := UIKit.button("Chọn làm thú cưỡi", Vector2(160, 34))
		b2.pressed.connect(func() -> void: pd.select_mount(id))
		_actions.add_child(b2)


func _on_ride(id: String) -> void:
	var pd := Game.pd
	var me := Game.player
	if me == null or not is_instance_valid(me):
		return
	if pd.mounted and pd.active_mount == id:
		me.dismount()
		return
	pd.active_mount = id
	pd.mounted = false
	me.mount_up()
