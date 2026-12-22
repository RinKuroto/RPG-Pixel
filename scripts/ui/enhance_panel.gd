class_name EnhancePanel
extends ForgeStagePanel
## Thợ rèn: cường hóa trang bị tối đa +10. Trang bị ở giữa bàn rèn, nguyên liệu (Tinh thạch, Đá cường hóa, vàng) và Cỏ may mắn xếp quanh.
## Tốn Tinh thạch, Đá cường hóa và vàng; có thể thêm Cỏ 3 lá / Cỏ 4 lá (bấm vào cỏ để dùng) để tăng tỉ lệ.
## Từ +4 trở đi, hụt sẽ rớt 1 cấp (Cỏ 4 lá giữ nguyên cấp). Số liệu: data/forge.json -> "enhance". Hoạt ảnh: forge_fx.gd.

## Góc trên vòng (độ, 0 = phải, 90 = dưới, -90 = trên). Cỏ nằm cao và gần giữa, Tinh thạch / Đá hạ thấp một chút,
## để chữ dưới ô cỏ không chạm viền hai ô nguyên liệu bên cạnh.
const SHARD_ANGLE := 170.0
const STONE_ANGLE := 10.0
const CLOVER_ANGLE_FROM := -125.0
const CLOVER_ANGLE_TO := -55.0

var _clover: String = ""  ## id cỏ đang chọn ("" = không dùng)


func _panel_title() -> String:
	return "Cường hóa trang bị"


func _stage_id() -> String:
	return "enhance"


func _default_accent() -> Color:
	return Color(1.0, 0.8, 0.3)


func _on_selection_changed() -> void:
	super._on_selection_changed()
	_clover = ""


func _extra_signature() -> Array:
	return [_clover]


func _center_caption(inst: Dictionary) -> String:
	var plus := ItemGen.plus_of(inst)
	if plus >= Forge.max_plus():
		return "+%d (tối đa)" % plus
	return "+%d  ->  +%d" % [plus, plus + 1]


func _build_stage(inst: Dictionary) -> void:
	var pd := Game.pd
	if ItemGen.plus_of(inst) >= Forge.max_plus():
		return
	var cfg: Dictionary = DB.forge.get("enhance", {})
	var cost := Forge.enhance_cost(inst)
	var shard_id := str(cfg.get("shard_item", ""))
	var stone_id := str(cfg.get("stone_item", ""))
	var sq := _slot_sq()
	var shard := ForgeSlot.new(sq, "item")
	shard.set_item(shard_id, pd.count_item(shard_id), int(cost["shard"]))
	_add_keyed(shard, "shard", SHARD_ANGLE)
	var stone := ForgeSlot.new(sq, "item")
	stone.set_item(stone_id, pd.count_item(stone_id), int(cost["stone"]))
	_add_keyed(stone, "stone", STONE_ANGLE)
	var gold := ForgeSlot.new(sq, "gold")
	gold.set_currency("gold", pd.gold, int(cost["gold"]))
	_add_keyed(gold, "gold", 90.0)
	var clovers: Array = Forge.clover_ids()
	for i in clovers.size():
		var cid := str(clovers[i])
		var have := pd.count_item(cid)
		var info: Dictionary = Forge.clover_def(cid)
		var cs := ForgeSlot.new(sq, "item")
		cs.set_item(cid, have, 1 if cid == _clover else 0)
		cs.caption = "+%s%%  x%d" % [UIKit.num(float(info.get("luck", 0.0))), have]
		cs.caption_col = UIKit.COL_GOLD if cid == _clover else (COL_DIM if have > 0 else COL_BAD)
		cs.clickable = true
		cs.selected = cid == _clover
		cs.dim = have <= 0
		cs.accent = _accent()
		cs.clicked.connect(_toggle_clover.bind(cid))
		var ang := -90.0
		if clovers.size() > 1:
			ang = lerpf(CLOVER_ANGLE_FROM, CLOVER_ANGLE_TO, float(i) / float(clovers.size() - 1))
		_add_keyed(cs, "clover%d" % (i + 1), ang)


func _toggle_clover(cid: String) -> void:
	if _busy:
		return
	var have := Game.pd.count_item(cid)
	if _clover == cid:
		_clover = ""
	elif have > 0:
		_clover = cid
	_sig = 0
	refresh()


func _build_info(inst: Dictionary) -> void:
	var pd := Game.pd
	var id := str(inst.get("id", ""))
	var plus := ItemGen.plus_of(inst)
	var cfg: Dictionary = DB.forge.get("enhance", {})
	_info.add_child(UIKit.label(ItemGen.display_name(inst), 15, DB.quality_color_of(inst)))
	if plus >= Forge.max_plus():
		_info.add_child(UIKit.label("Đã đạt cấp cường hóa tối đa (+%d)." % plus, 14, UIKit.COL_GOLD, true))
		_make_result_label(_info, 380.0, 36.0)
		return

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_info.add_child(cols)

	# --- trái: chỉ số sau khi nâng
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	cols.add_child(left)
	var mult_now := ItemGen.enhance_mult(inst)
	var mult_next := 1.0 + float(plus + 1) * Forge.bonus_per_level()
	left.add_child(UIKit.label("+%d  ->  +%d" % [plus, plus + 1], 15, UIKit.COL_GOLD))
	for line in inst.get("lines", []):
		var k := str(line.get("k", ""))
		var d := ItemGen.stat_def(k)
		var base := float(line.get("v", 0.0))
		var unit := str(d.get("unit", ""))
		left.add_child(UIKit.label("%s  %s%s  ->  %s%s" % [
			str(d.get("name", k)), ItemGen.fmt_value(k, base * mult_now), unit, ItemGen.fmt_value(k, base * mult_next), unit], 13, COL_OK))

	# --- phải: tỉ lệ và rủi ro
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(190.0, 0.0)
	right.add_theme_constant_override("separation", 1)
	cols.add_child(right)
	var rate := Forge.enhance_rate(inst, _clover)
	var luck := float(Forge.clover_def(_clover).get("luck", 0.0)) if _clover != "" else 0.0
	right.add_child(UIKit.label("Tỉ lệ thành công", 12, COL_DIM))
	var rate_text := "%s%%" % UIKit.num(rate)
	if luck > 0.0:
		rate_text += "  (+%s%% cỏ)" % UIKit.num(luck)
	right.add_child(UIKit.label(rate_text, 20, COL_OK if rate >= 50.0 else (UIKit.COL_GOLD if rate >= 15.0 else COL_BAD)))
	if Forge.will_downgrade(inst, _clover):
		right.add_child(UIKit.label("Hụt: rớt xuống +%d" % (plus - 1), 12, COL_BAD))
	elif plus >= int(cfg.get("downgrade_from_level", 4)):
		right.add_child(UIKit.label("Hụt: giữ nguyên +%d (cỏ 4 lá bảo hộ)" % plus, 12, COL_OK, true))
	else:
		right.add_child(UIKit.label("Hụt: giữ nguyên cấp (từ +%d sẽ rớt 1 cấp)" % int(cfg.get("downgrade_from_level", 4)), 12, COL_DIM, true))

	_make_result_label(_info, 380.0, 32.0)
	var go := UIKit.button("Cường hóa", Vector2(0, 38))
	var why := Forge.enhance_blocker(pd, inst, _clover)
	go.disabled = why != ""
	go.tooltip_text = why
	go.pressed.connect(_do_enhance)
	_info.add_child(go)
	if why != "":
		go.text = "Cường hóa  (%s)" % why


func _do_enhance() -> void:
	var inst := selected()
	if inst.is_empty() or _busy:
		return
	var pd := Game.pd
	var before := ItemGen.plus_of(inst)
	var anim := _anim_enabled()
	var sources: Array = []
	if anim:
		for r in _ring:
			var sl: ForgeSlot = r
			if sl.need > 0:  # nguyên liệu bị tiêu (cỏ chỉ tính khi đang chọn)
				sources.append(_stage_point(sl, sl.sq))
	var snap := inst.duplicate(true)  # giữ hình "+N" cũ cho tới khi hoạt ảnh lộ kết quả
	_busy = anim
	var res := Forge.enhance(pd, inst, _clover)
	if not bool(res.get("ok", false)):
		_busy = false
		set_result(str(res.get("text", "")), COL_BAD)
		_sig = 0
		refresh()
		return
	var success := bool(res.get("success", false))
	var after := int(res.get("after", before))
	if _clover != "" and pd.count_item(_clover) <= 0:
		_clover = ""  # hết cỏ thì tự bỏ chọn
	_pend = {"text": str(res.get("text", "")), "col": COL_OK if success else COL_BAD, "after": after}
	if not anim:
		_on_fx_finished()
		return
	_center.set_instance(snap)
	var big := "+%d" % after
	var small := "Thành công!"
	if not success:
		small = "Thất bại, rớt cấp"
		if after >= before:
			big = "THẤT BẠI"
			small = "Giữ nguyên +%d" % before
	_play_fx("enhance", success, _accent(), _stage_center(), sources, big, small)


func _on_reveal() -> void:
	if _pend.has("after"):
		_center.set_plus(int(_pend["after"]))
