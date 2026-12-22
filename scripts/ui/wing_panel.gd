class_name WingPanel
extends ForgeStagePanel
## Thợ Cánh: chế tạo cánh (chọn 1 trong 6 loại, tốn lông xanh / vàng / tím / cam + xương cánh) và cường hóa cánh (tối đa cấp 10).
## Danh sách bên trái là các chiếc cánh đang mặc / trong túi. Phía trên bàn rèn có hai nút chọn chế độ:
##   Chế tạo:   ô giữa là bản xem trước của cánh sẽ làm, các nguyên liệu nằm rải như một chòm sao (bố cục "wing_craft" trong
##              data/forge_ui.json, có thể đặt ảnh nền tự vẽ). Hoạt ảnh: nguyên liệu bay về ô kết quả, chòm sao sáng lên, lông vũ rơi.
##   Cường hóa: giống bàn Cường hóa, cánh ở giữa, nguyên liệu xếp quanh (bố cục "wing_enhance").
## Số liệu: data/wings.json. Logic: scripts/systems/wings.gd. Hoạt ảnh: forge_fx.gd (kind "craft" và "wing").

const MODE_CRAFT := "craft"
const MODE_ENHANCE := "enhance"

var _mode: String = MODE_CRAFT
var _craft_type: String = ""  ## loại cánh đang chọn ở chế độ chế tạo
var _mode_btns: Dictionary = {}
var _slots_by_key: Dictionary = {}  ## khoá chi phí ("blue", "bone"...) -> ô trên bàn rèn
var _head_built: bool = false
var _glow_tw: Tween = null


func open(p_npc: NPC) -> void:
	_mode = MODE_CRAFT
	if _craft_type == "" or Wings.type_def(_craft_type).is_empty():
		var ids := Wings.type_ids()
		_craft_type = str(ids[0]) if not ids.is_empty() else ""
	_build_head()
	_kill_glow()
	super.open(p_npc)


func close() -> void:
	_kill_glow()
	super.close()


func _stage_id() -> String:
	return "wing_craft" if _mode == MODE_CRAFT else "wing_enhance"


func _default_accent() -> Color:
	return Color(0.56, 0.82, 1.0)


func _panel_title() -> String:
	return "Chế tạo & cường hóa Cánh"


func _list_caption() -> String:
	return "Cánh của bạn"


func _empty_text() -> String:
	return "Bạn chưa có chiếc cánh nào. Hãy chế tạo ở chế độ Chế tạo."


func _listed(inst: Dictionary) -> bool:
	return Wings.is_wing(str(inst.get("id", "")))


func _on_selection_changed() -> void:
	super._on_selection_changed()
	if _sel_key != "":
		_mode = MODE_ENHANCE  # bấm chọn một chiếc cánh thì chuyển sang cường hóa


func _extra_signature() -> Array:
	return [_mode, _craft_type]


func _custom_view() -> bool:
	return _mode == MODE_CRAFT


func _center_caption(inst: Dictionary) -> String:
	var lv := Wings.level_of(inst)
	if lv >= Wings.max_level():
		return "Cấp %d (tối đa)" % lv
	return "Cấp %d  ->  %d" % [lv, lv + 1]


# ------------------------------------------------------------------ hai nút chế độ
func _build_head() -> void:
	if _head_built:
		return
	_head_built = true
	var grp := ButtonGroup.new()
	_add_mode_button("Chế tạo", MODE_CRAFT, grp)
	_add_mode_button("Cường hóa", MODE_ENHANCE, grp)


func _add_mode_button(text: String, mode: String, grp: ButtonGroup) -> void:
	var b := UIKit.button(text, Vector2(110.0, 28.0))
	b.toggle_mode = true
	b.button_group = grp
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(_set_mode.bind(mode))
	_head.add_child(b)
	_mode_btns[mode] = b


func _sync_head() -> void:
	for k in _mode_btns:
		var b: Button = _mode_btns[k]
		b.set_pressed_no_signal(str(k) == _mode)


func _set_mode(mode: String) -> void:
	if _busy or mode == _mode:
		_sync_head()
		return
	_mode = mode
	if mode == MODE_CRAFT:
		_sel_key = ""
	elif _sel_key == "":
		var ents := _entries()  # sang cường hóa mà chưa chọn gì: chọn sẵn chiếc cánh đầu tiên
		if not ents.is_empty():
			var e: Dictionary = ents[0]
			_sel_key = str(e["key"])
	set_result("", COL_DIM)
	_pend = {}
	_sig = 0
	refresh()


func _before_stage_build() -> void:
	_sync_head()
	_slots_by_key.clear()
	_center.modulate = Color.WHITE


# ------------------------------------------------------------------ bàn rèn
## Ô nguyên liệu theo bảng chi phí ({"blue": 80, ...}); craft_mode chỉ ảnh hưởng vị trí dự phòng khi forge_ui.json thiếu khoá.
func _add_cost_slots(cost: Dictionary, craft_mode: bool) -> void:
	var pd := Game.pd
	var sq := _slot_sq()
	var keys: Array = []
	for k in Wings.COST_KEYS:
		if int(cost.get(k, 0)) > 0:
			keys.append(str(k))
	for i in keys.size():
		var key := str(keys[i])
		var need := int(cost.get(key, 0))
		var sl: ForgeSlot
		if key == "gold":
			sl = ForgeSlot.new(sq, "gold")
			sl.set_currency("gold", pd.gold, need)
		else:
			sl = ForgeSlot.new(sq, "item")
			var iid := Wings.cost_item(key)
			sl.set_item(iid, pd.count_item(iid), need)
		var fb: Vector2
		if craft_mode:
			fb = Vector2(170.0 + 56.0 * float(i), 70.0 + 56.0 * float(i % 2))
		else:
			var a := deg_to_rad(-90.0 + 360.0 * float(i) / float(maxi(1, keys.size())))
			fb = STAGE_CENTER + Vector2(cos(a) * RING_RX, sin(a) * RING_RY)
		_add_placed(sl, key, fb)
		_slots_by_key[key] = sl


func _build_custom_stage() -> void:
	if _craft_type == "":
		_center.caption = "Chọn loại cánh"
		_center.caption_col = COL_DIM
		return
	_center.set_instance({"id": Wings.item_of(_craft_type), "count": 1, "lines": []})
	_center.caption = Wings.type_name(_craft_type)
	_center.caption_col = Wings.type_color(_craft_type)
	_center.modulate = Color(1.0, 1.0, 1.0, 0.6)  # bóng mờ của chiếc cánh sẽ chế tạo
	_add_cost_slots(Wings.craft_cost(_craft_type), true)


func _build_stage(inst: Dictionary) -> void:
	if Wings.level_of(inst) >= Wings.max_level():
		return
	_add_cost_slots(Wings.step_cost(inst), false)


# ------------------------------------------------------------------ phần thông tin: chế tạo
func _build_custom_info() -> void:
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	var grp := ButtonGroup.new()
	for t in Wings.type_ids():
		var tid := str(t)
		var b := UIKit.button(Wings.stat_name(tid), Vector2(0.0, 26.0))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_group = grp
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = tid == _craft_type
		b.add_theme_color_override("font_color", Wings.type_color(tid))
		b.tooltip_text = Wings.type_name(tid)
		b.pressed.connect(_pick_type.bind(tid))
		grid.add_child(b)
	_info.add_child(grid)

	if _craft_type == "":
		_info.add_child(UIKit.label("Mỗi loại cánh cộng một chỉ số chính khác nhau. Có thể cường hóa tới cấp %d." % Wings.max_level(), 12, COL_DIM, true))
		_make_result_label(_info, 380.0, 32.0)
		return
	var key := Wings.stat_key(_craft_type)
	var preview := HBoxContainer.new()
	preview.add_theme_constant_override("separation", 18)
	_info.add_child(preview)
	preview.add_child(UIKit.label("Cấp 0: %s" % Wings.stat_text(key, Wings.stat_value(_craft_type, 0)), 13, COL_OK))
	preview.add_child(UIKit.label("Cấp %d: %s" % [Wings.max_level(), Wings.stat_text(key, Wings.stat_value(_craft_type, Wings.max_level()))], 13, UIKit.COL_GOLD))
	_make_result_label(_info, 380.0, 32.0)
	var go := UIKit.button("Chế tạo", Vector2(0.0, 38.0))
	var why := Wings.craft_blocker(Game.pd, _craft_type)
	go.disabled = why != ""
	go.tooltip_text = why
	go.pressed.connect(_do_craft)
	_info.add_child(go)
	if why != "":
		go.text = "Chế tạo  (%s)" % why


func _pick_type(tid: String) -> void:
	if _busy or tid == _craft_type:
		return
	_craft_type = tid
	set_result("", COL_DIM)
	_sig = 0
	refresh()


func _do_craft() -> void:
	if _busy or _craft_type == "":
		return
	var tid := _craft_type
	var anim := _anim_enabled()
	var sources: Array = []
	if anim:
		for k in _slots_by_key:
			var sl: ForgeSlot = _slots_by_key[k]
			sources.append(_stage_point(sl, sl.sq))
	_busy = anim
	var res := Wings.craft(Game.pd, tid)
	if not bool(res.get("ok", false)):
		_busy = false
		set_result(str(res.get("text", "")), COL_BAD)
		_sig = 0
		refresh()
		return
	_pend = {"text": str(res.get("text", "")), "col": COL_OK}
	if not anim:
		_on_fx_finished()
		return
	_start_glow()
	_play_fx("craft", true, Wings.type_color(tid), _stage_point(_center, _center.sq), sources, "Chế tạo xong!", Wings.type_name(tid))


# ------------------------------------------------------------------ phần thông tin: cường hóa
func _build_info(inst: Dictionary) -> void:
	var lv := Wings.level_of(inst)
	var tid := Wings.type_of(str(inst.get("id", "")))
	var key := Wings.stat_key(tid)
	_info.add_child(UIKit.label(DB.item_name(str(inst.get("id", ""))), 15, Wings.type_color(tid)))
	if lv >= Wings.max_level():
		_info.add_child(UIKit.label("Cánh đã đạt cấp tối đa (cấp %d)." % lv, 14, UIKit.COL_GOLD, true))
		_info.add_child(UIKit.label(Wings.stat_text(key, Wings.stat_value(tid, lv)), 13, COL_OK))
		_make_result_label(_info, 380.0, 36.0)
		return

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_info.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	cols.add_child(left)
	left.add_child(UIKit.label("Cấp %d  ->  Cấp %d" % [lv, lv + 1], 15, UIKit.COL_GOLD))
	left.add_child(UIKit.label("%s  ->  %s" % [
		Wings.stat_text(key, Wings.stat_value(tid, lv)), Wings.stat_text(key, Wings.stat_value(tid, lv + 1))], 13, COL_OK))
	if _sel_key.begins_with("inv:"):
		left.add_child(UIKit.label("Cánh đang nằm trong túi: hãy mặc vào để nhận chỉ số.", 11, COL_DIM, true))

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(190.0, 0.0)
	right.add_theme_constant_override("separation", 1)
	cols.add_child(right)
	var rate := Wings.enhance_rate(inst)
	right.add_child(UIKit.label("Tỉ lệ thành công", 12, COL_DIM))
	right.add_child(UIKit.label("%s%%" % UIKit.num(rate), 20, COL_OK if rate >= 50.0 else (UIKit.COL_GOLD if rate >= 15.0 else COL_BAD)))
	if rate < 100.0:
		right.add_child(UIKit.label("Hụt: mất nguyên liệu, cánh giữ nguyên cấp.", 12, COL_DIM, true))

	_make_result_label(_info, 380.0, 32.0)
	var go := UIKit.button("Cường hóa cánh", Vector2(0.0, 38.0))
	var why := Wings.enhance_blocker(Game.pd, inst)
	go.disabled = why != ""
	go.tooltip_text = why
	go.pressed.connect(_do_enhance)
	_info.add_child(go)
	if why != "":
		go.text = "Cường hóa cánh  (%s)" % why


func _do_enhance() -> void:
	var inst := selected()
	if inst.is_empty() or _busy:
		return
	var before := Wings.level_of(inst)
	var tid := Wings.type_of(str(inst.get("id", "")))
	var anim := _anim_enabled()
	var sources: Array = []
	if anim:
		for r in _ring:
			var sl: ForgeSlot = r
			if sl.need > 0:
				sources.append(_stage_point(sl, sl.sq))
	var snap := inst.duplicate(true)  # giữ cấp cũ trên ô giữa tới khi hoạt ảnh lộ kết quả
	_busy = anim
	var res := Wings.enhance(Game.pd, inst)
	if not bool(res.get("ok", false)):
		_busy = false
		set_result(str(res.get("text", "")), COL_BAD)
		_sig = 0
		refresh()
		return
	var success := bool(res.get("success", false))
	var after := int(res.get("after", before))
	_pend = {"text": str(res.get("text", "")), "col": COL_OK if success else COL_BAD, "after": after}
	if not anim:
		_on_fx_finished()
		return
	_center.set_instance(snap)
	_start_glow()
	var big := "Cấp %d" % after
	var small := "Thành công!"
	if not success:
		big = "HỤT"
		small = "Cánh giữ nguyên cấp %d" % before
	_play_fx("wing", success, Wings.type_color(tid), _stage_center(), sources, big, small)


# ------------------------------------------------------------------ hoạt ảnh
func _on_reveal() -> void:
	if _mode == MODE_CRAFT:
		_center.modulate = Color.WHITE  # chiếc cánh hiện rõ
	elif _pend.has("after"):
		_center.set_wing_level(int(_pend["after"]))


func _on_fx_finished() -> void:
	_kill_glow()
	super._on_fx_finished()


## Chòm sao / vòng phép sáng dần khi nạp nguyên liệu rồi dịu lại sau khi lộ kết quả.
func _start_glow() -> void:
	_kill_glow()
	var sp := _anim_speed()
	_glow_tw = create_tween()
	_glow_tw.tween_property(_stage, "glow", 1.0, 1.0 / sp)
	_glow_tw.tween_property(_stage, "glow", 0.0, 1.4 / sp)


func _kill_glow() -> void:
	if _glow_tw != null and _glow_tw.is_valid():
		_glow_tw.kill()
	_glow_tw = null
	if _stage != null:
		_stage.glow = 0.0
