class_name SocketPanel
extends ForgeStagePanel
## Pháp sư: đục lỗ (tối đa 5 lỗ) và khảm đá vào lỗ. Trang bị ở giữa bàn rèn, các lỗ xếp thành vòng quanh nó.
## Đục lỗ tốn Đục huyền bí + vàng + Gem và có thể hụt (mất nguyên liệu); khảm đá luôn thành công,
## khảm đè lên lỗ đã có đá thì viên cũ bị phá huỷ. Số liệu: data/forge.json -> "socket". Hoạt ảnh: forge_fx.gd.

const STONE_SQ := 40.0
const STONE_COLUMNS := 5

var _hole: int = -1  ## lỗ đang chọn để khảm (bắt đầu từ 0)
var _stone: String = ""  ## id đá đang chọn trong túi
var _ghost: ForgeSlot = null  ## ô "lỗ mới" đang chờ được đục
var _hole_slots: Dictionary = {}  ## chỉ số lỗ -> ô trên bàn rèn
var _drill_slots: Array = []  ## các ô nguyên liệu đục lỗ (trong phần thông tin)
var _stone_icons: Dictionary = {}  ## id đá -> ô trong lưới đá khảm


func _panel_title() -> String:
	return "Đục lỗ & khảm đá"


func _stage_id() -> String:
	return "socket"


func _default_accent() -> Color:
	return Color(0.72, 0.5, 1.0)


func _on_selection_changed() -> void:
	super._on_selection_changed()
	_stone = ""
	_hole = _first_empty(selected())


func _extra_signature() -> Array:
	return [_hole, _stone]


## Lỗ trống đầu tiên của món (không có lỗ trống thì lấy lỗ cuối nếu có lỗ, ngược lại -1).
func _first_empty(inst: Dictionary) -> int:
	if inst.is_empty():
		return -1
	var holes := ItemGen.sockets_of(inst)
	for i in holes.size():
		if str(holes[i]) == "":
			return i
	return holes.size() - 1


func _center_caption(inst: Dictionary) -> String:
	return "%d / %d lỗ" % [ItemGen.sockets_of(inst).size(), Forge.max_sockets()]


func _build_stage(inst: Dictionary) -> void:
	_ghost = null
	_hole_slots.clear()
	var holes := ItemGen.sockets_of(inst)
	var maxn := Forge.max_sockets()
	for i in maxn:
		var ang := -90.0 + 360.0 * float(i) / float(maxn)
		if i < holes.size():
			var sid := str(holes[i])
			var hs := ForgeSlot.new(_slot_sq(), "hole")
			hs.set_hole(sid)
			hs.caption = "Lỗ %d" % (i + 1)
			hs.caption_col = Forge.stone_color(sid) if sid != "" else COL_DIM
			hs.clickable = true
			hs.selected = i == _hole
			hs.accent = _accent()
			hs.clicked.connect(_pick_hole.bind(i))
			_add_keyed(hs, "hole%d" % (i + 1), ang)
			_hole_slots[i] = hs
		elif i == holes.size():
			var g := ForgeSlot.new(_slot_sq(), "hole")
			g.set_hole("")
			g.dim = true
			g.caption = "Lỗ mới"
			g.caption_col = COL_DIM
			g.accent = _accent()
			g.set_pulse(true)
			_add_keyed(g, "hole%d" % (i + 1), ang)
			_ghost = g


func _pick_hole(i: int) -> void:
	if _busy or i == _hole:
		return
	_hole = i
	_sig = 0
	refresh()


func _pick_stone(sid: String) -> void:
	if _busy or sid == _stone:
		return
	_stone = sid
	_sig = 0
	refresh()


func _build_info(inst: Dictionary) -> void:
	var pd := Game.pd
	_drill_slots.clear()
	_stone_icons.clear()
	_info.add_child(UIKit.label(ItemGen.display_name(inst), 15, DB.quality_color_of(inst)))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	_info.add_child(cols)
	var holes := ItemGen.sockets_of(inst)

	# --- trái: đục lỗ
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(214.0, 0.0)
	left.add_theme_constant_override("separation", 4)
	cols.add_child(left)
	left.add_child(UIKit.label("Đục lỗ (%d/%d)" % [holes.size(), Forge.max_sockets()], 14, UIKit.COL_GOLD))
	if holes.size() >= Forge.max_sockets():
		left.add_child(UIKit.label("Đã đủ số lỗ tối đa.", 12, COL_DIM))
	else:
		var rate := Forge.drill_rate(inst)
		var cost := Forge.drill_cost(inst)
		var drill_id := str(DB.forge.get("socket", {}).get("drill_item", ""))
		var rate_row := HBoxContainer.new()
		var rl := UIKit.label("Tỉ lệ thành công", 12, COL_DIM)
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rate_row.add_child(rl)
		rate_row.add_child(UIKit.label("%s%%" % UIKit.num(rate), 16, COL_OK if rate >= 25.0 else (UIKit.COL_GOLD if rate >= 2.0 else COL_BAD)))
		left.add_child(rate_row)
		var mats := HBoxContainer.new()
		mats.add_theme_constant_override("separation", 0)
		left.add_child(mats)
		var d := ForgeSlot.new(36.0, "item")
		d.set_item(drill_id, pd.count_item(drill_id), int(cost["drill"]))
		mats.add_child(d)
		_drill_slots.append(d)
		var gd := ForgeSlot.new(36.0, "gold")
		gd.set_currency("gold", pd.gold, int(cost["gold"]))
		mats.add_child(gd)
		_drill_slots.append(gd)
		if int(cost["gems"]) > 0:
			var gm := ForgeSlot.new(36.0, "gems")
			gm.set_currency("gems", pd.gems, int(cost["gems"]))
			mats.add_child(gm)
			_drill_slots.append(gm)
		var go := UIKit.button("Đục lỗ", Vector2(0, 32))
		var why := Forge.drill_blocker(pd, inst)
		go.disabled = why != ""
		go.tooltip_text = why
		go.pressed.connect(_do_drill)
		left.add_child(go)
		if why != "":
			left.add_child(UIKit.label(why, 12, COL_BAD, true))
		else:
			left.add_child(UIKit.label("Hụt sẽ mất nguyên liệu, trang bị giữ nguyên.", 11, COL_DIM, true))

	# --- phải: khảm đá
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	cols.add_child(right)
	var head := "Khảm đá" if _hole < 0 else "Khảm đá (lỗ %d)" % (_hole + 1)
	right.add_child(UIKit.label(head, 14, UIKit.COL_GOLD))
	if holes.is_empty():
		right.add_child(UIKit.label("Trang bị chưa có lỗ nào, hãy đục lỗ trước.", 12, COL_DIM, true))
		_make_result_label(_info, 380.0, 30.0)
		return
	var stones := _stones_in_bag()
	if stones.is_empty():
		right.add_child(UIKit.label("Không có đá khảm trong túi. Đá rơi từ quái, mạnh hơn khi hạ Tinh Anh và Boss.", 12, COL_DIM, true))
	else:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(float(STONE_COLUMNS) * (STONE_SQ + 4.0) + 12.0, STONE_SQ * 2.0 + 6.0)
		var grid := GridContainer.new()
		grid.columns = STONE_COLUMNS
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		scroll.add_child(grid)
		right.add_child(scroll)
		for sid in stones.keys():
			var id := str(sid)
			var ic := IconRect.new(STONE_SQ)
			ic.mouse_filter = Control.MOUSE_FILTER_PASS
			ic.set_item(id, int(stones[sid]))
			ic.selected = id == _stone
			ic.dim = Forge.stone_fits(id, inst) != ""
			ic.clicked.connect(_pick_stone.bind(id))
			grid.add_child(ic)
			_stone_icons[id] = ic
	if _stone != "":
		var fit := Forge.stone_fits(_stone, inst)
		var line := "%s: %s" % [DB.item_name(_stone), Forge.stone_text(_stone)] if fit == "" else "%s: %s" % [DB.item_name(_stone), fit]
		right.add_child(UIKit.label(line, 12, Forge.stone_color(_stone) if fit == "" else COL_BAD, true))
	if _hole >= 0 and _hole < holes.size() and str(holes[_hole]) != "":
		right.add_child(UIKit.label("Lỗ %d đã có %s, khảm đá mới sẽ phá huỷ viên cũ." % [_hole + 1, DB.item_name(str(holes[_hole]))], 11, COL_BAD, true))

	_make_result_label(_info, 380.0, 30.0)
	var sock := UIKit.button("Khảm vào lỗ %d" % (_hole + 1) if _hole >= 0 else "Khảm đá", Vector2(0, 34))
	var why2 := ""
	if _hole < 0:
		why2 = "Chọn một lỗ"
	elif _stone == "":
		why2 = "Chọn một viên đá"
	else:
		why2 = Forge.socket_blocker(pd, inst, _hole, _stone)
	sock.disabled = why2 != ""
	sock.tooltip_text = why2
	sock.pressed.connect(_do_socket)
	_info.add_child(sock)


## Đá khảm trong túi: id -> tổng số lượng, xếp theo loại rồi theo cấp.
func _stones_in_bag() -> Dictionary:
	var found: Dictionary = {}
	for s in Game.pd.inventory:
		if typeof(s) == TYPE_DICTIONARY and Forge.is_stone(str(s.get("id", ""))):
			var sid := str(s["id"])
			found[sid] = int(found.get(sid, 0)) + int(s.get("count", 1))
	var ids: Array = found.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ka := Forge.stone_kind(str(a))
		var kb := Forge.stone_kind(str(b))
		return Forge.stone_level(str(a)) < Forge.stone_level(str(b)) if ka == kb else ka < kb)
	var sorted: Dictionary = {}
	for id in ids:
		sorted[id] = found[id]
	return sorted


func _do_drill() -> void:
	var inst := selected()
	if inst.is_empty() or _busy or _ghost == null:
		return
	var anim := _anim_enabled()
	var sources: Array = []
	var focus := Vector2.ZERO
	if anim:
		focus = _stage_point(_ghost, _ghost.sq)
		for s in _drill_slots:
			var sl: ForgeSlot = s
			if sl.need > 0:
				sources.append(_stage_point(sl, sl.sq))
	var n_before := ItemGen.sockets_of(inst).size()
	_busy = anim
	var res := Forge.drill(Game.pd, inst)
	if not bool(res.get("ok", false)):
		_busy = false
		set_result(str(res.get("text", "")), COL_BAD)
		_sig = 0
		refresh()
		return
	var success := bool(res.get("success", false))
	if success:
		_hole = n_before  # chọn sẵn lỗ vừa đục
	_pend = {"text": str(res.get("text", "")), "col": COL_OK if success else COL_BAD, "kind": "drill", "ok": success}
	if not anim:
		_on_fx_finished()
		return
	var big := "+1 lỗ" if success else "HỤT"
	var small := "Lỗ thứ %d" % (n_before + 1) if success else "Mất nguyên liệu"
	_play_fx("drill", success, _accent(), focus, sources, big, small)


func _do_socket() -> void:
	var inst := selected()
	if inst.is_empty() or _busy or _hole < 0 or _stone == "":
		return
	var hole := _hole
	var stone_id := _stone
	var anim := _anim_enabled()
	var sources: Array = []
	var focus := Vector2.ZERO
	if anim:
		var hs: ForgeSlot = _hole_slots.get(hole)
		if hs != null:
			focus = _stage_point(hs, hs.sq)
		var ic: IconRect = _stone_icons.get(stone_id)
		if ic != null:
			sources.append(_stage_point(ic))
	_busy = anim
	var res := Forge.socket_stone(Game.pd, inst, hole, stone_id)
	if not bool(res.get("ok", false)):
		_busy = false
		set_result(str(res.get("text", "")), COL_BAD)
		_sig = 0
		refresh()
		return
	if Game.pd.count_item(stone_id) <= 0:
		_stone = ""  # hết viên này thì bỏ chọn
	var col := Forge.stone_color(stone_id)
	_pend = {"text": str(res.get("text", "")), "col": col, "kind": "socket", "hole": hole, "stone": stone_id}
	if not anim:
		_on_fx_finished()
		return
	_play_fx("socket", true, col, focus, sources, "Khảm!", DB.item_name(stone_id))


func _on_reveal() -> void:
	match str(_pend.get("kind", "")):
		"drill":
			if bool(_pend.get("ok", false)) and _ghost != null and is_instance_valid(_ghost):
				_ghost.set_pulse(false)
				_ghost.dim = false
				_ghost.set_hole("")
				_ghost.caption = "Lỗ %d" % (ItemGen.sockets_of(selected()).size())
				_ghost.caption_col = COL_DIM
				_ghost.queue_redraw()
		"socket":
			var hs: ForgeSlot = _hole_slots.get(int(_pend.get("hole", -1)))
			if hs != null and is_instance_valid(hs):
				var sid := str(_pend.get("stone", ""))
				hs.set_hole(sid)
				hs.caption_col = Forge.stone_color(sid)
				hs.queue_redraw()
