class_name SkillTreeTab
extends Control
## Tab "Kỹ năng": cây kỹ năng của lớp đang chơi (bên trái) và chi tiết kỹ năng được chọn (bên phải).
## Quan hệ cha - con lấy từ trường "parent" trong skills.json; kỹ năng tự mở khoá khi đạt cấp yêu cầu.
## Mỗi cấp nhân vật nhận 1 điểm kỹ năng: bấm "Nâng cấp" để tăng cấp kỹ năng (tối đa 10); cấp 10 mở hiệu ứng đặc biệt.

const GAP := Vector2(112.0, 98.0)  # khoảng cách giữa tâm các ô theo cột / hàng
const MARGIN := 24.0

var _header: Label = null
var _canvas: Control = null
var _d_name: Label = null
var _d_status: Label = null
var _d_body: Label = null
var _d_scroll: ScrollContainer = null  ## bọc phần mô tả: mô tả dài thì cuộn thay vì làm khung phình ra
var _d_shown: String = ""  ## kỹ năng đang hiện ở khung chi tiết (để cuộn về đầu khi đổi kỹ năng)
var _d_upgrade: Button = null
var _d_hint: Label = null
var _d_bar_row: HBoxContainer = null  ## hàng nút "Ô phím 1 2 3 4 5" để gán kỹ năng chủ động vào thanh phím tắt
var _d_bar_btns: Array = []
var _footer: Label = null

var _nodes: Dictionary = {}  # id kỹ năng -> SkillNode
var _pos: Dictionary = {}  # id kỹ năng -> Vector2(cột, hàng) trong lưới cây
var _links: Array = []  # [[id_cha, id_con], ...]
var _built_class: String = ""
var _selected: String = ""
var _leaf_x: float = 0.0
var _max_col: float = 0.0


func _init() -> void:
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	UiLayout.add_block(self, "skills.tree", left)  # khối cây kỹ năng
	_header = UIKit.label("Cây kỹ năng", 16, UIKit.COL_GOLD)
	left.add_child(_header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	_canvas = Control.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.draw.connect(_draw_links)
	_canvas.resized.connect(_reposition)
	scroll.add_child(_canvas)
	_footer = UIKit.label("", 12, Color(0.6, 0.66, 0.78))
	left.add_child(_footer)

	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(250, 0)
	right.add_theme_stylebox_override("panel", UIKit.sub_box(Color(0.09, 0.12, 0.2), UIKit.COL_BORDER.darkened(0.3), 8, 1, 10))
	UiLayout.add_block(self, "skills.detail", right)  # khối chi tiết kỹ năng
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	right.add_child(box)
	_d_name = UIKit.label("", 17, UIKit.COL_GOLD)
	box.add_child(_d_name)
	_d_status = UIKit.label("", 12)
	box.add_child(_d_status)
	box.add_child(HSeparator.new())
	_d_scroll = ScrollContainer.new()
	_d_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_d_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_d_scroll.custom_minimum_size = Vector2(0, 90)
	box.add_child(_d_scroll)
	_d_body = UIKit.label("", 13, Color(0.85, 0.9, 1.0), true)
	_d_body.custom_minimum_size = Vector2(210, 0)  # chừa chỗ cho thanh cuộn
	_d_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_d_scroll.add_child(_d_body)
	_d_upgrade = UIKit.button("Nâng cấp (-1 điểm)", Vector2(0, 36))
	_d_upgrade.pressed.connect(_on_upgrade)
	box.add_child(_d_upgrade)
	_d_hint = UIKit.label("", 12, Color(1.0, 0.7, 0.5), true)
	_d_hint.custom_minimum_size = Vector2(228, 0)
	box.add_child(_d_hint)
	_d_bar_row = HBoxContainer.new()
	_d_bar_row.add_theme_constant_override("separation", 4)
	_d_bar_row.add_child(UIKit.label("Ô phím:", 12, Color(0.75, 0.82, 0.95)))
	for i in PlayerData.HOTBAR_SIZE:
		var bb := UIKit.button(str(i + 1), Vector2(32, 28))
		bb.pressed.connect(_on_bar_pressed.bind(i))
		_d_bar_row.add_child(bb)
		_d_bar_btns.append(bb)
	box.add_child(_d_bar_row)


func refresh() -> void:
	var pd := Game.pd
	if pd == null or not is_visible_in_tree():
		return
	if _built_class != _signature(pd):
		_rebuild(pd)
	_header.text = "Cây kỹ năng - %s   (điểm kỹ năng: %d)" % [pd.class_def().get("name", "?"), pd.skill_points]
	_footer.text = "Mỗi cấp nhân vật +%d điểm kỹ năng. Kỹ năng đạt cấp %d mở hiệu ứng đặc biệt." % [
			int(DB.cfg("points_per_level", {}).get("skill", 1)), int(DB.cfg("special_level", 10))]
	var bar: Array = pd.hotbar()
	for id in _nodes.keys():
		var n: SkillNode = _nodes[id]
		n.unlocked = pd.level >= int(DB.skills[id].get("unlock_level", 1))
		n.selected = (str(id) == _selected)
		var slot := bar.find(id)
		n.key_hint = str(slot + 1) if slot >= 0 else ""
		n.skill_lv = pd.skill_level(str(id))
		n.queue_redraw()
	_canvas.queue_redraw()
	_refresh_detail(pd)


# ------------------------------------------------------------------ dựng cây
## Dấu hiệu để biết khi nào cần dựng lại cây: đổi lớp hoặc học thêm kỹ năng.
func _signature(pd: PlayerData) -> String:
	return pd.class_id + ":" + ",".join(pd.class_skills())


func _rebuild(pd: PlayerData) -> void:
	_built_class = _signature(pd)
	for c in _canvas.get_children():
		_canvas.remove_child(c)
		c.queue_free()
	_nodes.clear()
	_pos.clear()
	_links.clear()
	_leaf_x = 0.0

	var ids: Array = []
	for s in pd.class_skills():
		if DB.skills.has(str(s)):
			ids.append(str(s))
	var children: Dictionary = {}
	var roots: Array = []
	for id in ids:
		var parent := str(DB.skills[id].get("parent", ""))
		if parent != "" and parent != id and parent in ids:
			if not children.has(parent):
				children[parent] = []
			children[parent].append(id)
			_links.append([parent, id])
		else:
			roots.append(id)
	for r in roots:
		_place(str(r), 0, children)
	for id in ids:  # kỹ năng nằm trong vòng lặp cha - con (dữ liệu sai) vẫn được hiện như một gốc
		if not _pos.has(id):
			_place(str(id), 0, children)

	var max_row := 0.0
	_max_col = 0.0
	for id in ids:
		var p: Vector2 = _pos[id]
		_max_col = maxf(_max_col, p.x)
		max_row = maxf(max_row, p.y)
		var node := SkillNode.new(str(id))
		node.pressed.connect(_on_node_pressed)
		_canvas.add_child(node)
		_nodes[id] = node
	_canvas.custom_minimum_size = Vector2(
			MARGIN * 2.0 + _max_col * GAP.x + SkillNode.NODE_SIZE,
			MARGIN * 2.0 + max_row * GAP.y + SkillNode.NODE_SIZE)
	if not _nodes.has(_selected):
		_selected = str(ids[0]) if not ids.is_empty() else ""
	_reposition()


## Xếp vị trí: lá lần lượt chiếm một cột, nút cha nằm giữa các nút con. Trả về cột của nút.
func _place(id: String, depth: int, children: Dictionary) -> float:
	_pos[id] = Vector2(0.0, float(depth))  # đánh dấu đã thăm, chặn vòng lặp
	var xs: Array = []
	for k in children.get(id, []):
		if not _pos.has(k):
			xs.append(_place(str(k), depth + 1, children))
	var x := 0.0
	if xs.is_empty():
		x = _leaf_x
		_leaf_x += 1.0
	else:
		x = (float(xs[0]) + float(xs[xs.size() - 1])) * 0.5
	_pos[id] = Vector2(x, float(depth))
	return x


## Đặt các ô vào toạ độ thật, căn giữa cây theo chiều ngang của khung.
func _reposition() -> void:
	if _nodes.is_empty():
		return
	var tree_w := _max_col * GAP.x + SkillNode.NODE_SIZE
	var off_x := maxf(MARGIN, (_canvas.size.x - tree_w) * 0.5)
	for id in _nodes.keys():
		var p: Vector2 = _pos[id]
		var n: SkillNode = _nodes[id]
		n.position = Vector2(off_x + p.x * GAP.x, MARGIN + p.y * GAP.y)
	_canvas.queue_redraw()


## Vẽ đường nối cha -> con (gấp khúc); sáng vàng khi cả hai đầu đã mở khóa.
func _draw_links() -> void:
	for l in _links:
		var a: SkillNode = _nodes.get(l[0])
		var b: SkillNode = _nodes.get(l[1])
		if a == null or b == null:
			continue
		var p1 := a.position + Vector2(SkillNode.NODE_SIZE * 0.5, SkillNode.NODE_SIZE)
		var p2 := b.position + Vector2(SkillNode.NODE_SIZE * 0.5, 0.0)
		var mid_y := (p1.y + p2.y) * 0.5
		var lit := a.unlocked and b.unlocked
		var pts := PackedVector2Array([p1, Vector2(p1.x, mid_y), Vector2(p2.x, mid_y), p2])
		_canvas.draw_polyline(pts, Color(1.0, 0.88, 0.3, 0.9) if lit else Color(0.4, 0.45, 0.55, 0.7), 3.0 if lit else 2.0)


func _on_upgrade() -> void:
	if Game.pd != null and _selected != "":
		Game.pd.upgrade_skill(_selected)


func _on_bar_pressed(slot: int) -> void:
	if Game.pd != null and _selected != "":
		Game.pd.set_hotbar(_selected, slot)


func _on_node_pressed(skill_id: String) -> void:
	_selected = skill_id
	refresh()


# ------------------------------------------------------------------ chi tiết kỹ năng
func _refresh_detail(pd: PlayerData) -> void:
	var s: Dictionary = DB.skills.get(_selected, {})
	if s.is_empty():
		_d_name.text = ""
		_d_status.text = ""
		_d_body.text = "Lớp này chưa có kỹ năng."
		_d_upgrade.visible = false
		_d_hint.text = ""
		_d_bar_row.visible = false
		return
	var need := int(s.get("unlock_level", 1))
	_d_name.text = str(s.get("name", _selected))
	_d_name.add_theme_color_override("font_color", Color.from_string(str(s.get("color", "#ffe066")), UIKit.COL_GOLD))
	if pd.level >= need:
		_d_status.text = "Đã mở khóa"
		_d_status.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6))
	else:
		_d_status.text = "Mở khóa ở cấp %d (bạn đang cấp %d)" % [need, pd.level]
		_d_status.add_theme_color_override("font_color", Color(1.0, 0.7, 0.5))
	_d_body.text = _describe(_selected, s, pd)
	if _d_shown != _selected:
		_d_shown = _selected
		_d_scroll.set_deferred("scroll_vertical", 0)
	var on_bar := str(s.get("kind", "")) != "passive"  # kỹ năng chủ động gán được vào ô phím 1-5
	_d_bar_row.visible = on_bar
	if on_bar:
		var cur := pd.hotbar_slot(_selected)
		for i in _d_bar_btns.size():
			(_d_bar_btns[i] as Button).disabled = i == cur
	var upgradable := str(s.get("kind", "")) in PlayerData.ATTACK_SKILL_KINDS
	_d_upgrade.visible = upgradable
	if upgradable:
		var why := pd.upgrade_blocker(_selected)
		_d_upgrade.disabled = why != ""
		_d_hint.text = why if pd.level >= need else ""
	else:
		_d_hint.text = ""


func _describe(id: String, s: Dictionary, pd: PlayerData) -> String:
	var lines: Array = [str(s.get("desc", ""))]
	var slot := pd.hotbar_slot(id)
	if slot >= 0:
		lines.append("Phím tắt: " + " / ".join(ShortcutGuide.key_names("skill_%d" % (slot + 1))))
	if SkillLearn.learn_only(id):
		lines.append("Kỹ năng học được từ sách / NPC dạy.")
	var parent := str(s.get("parent", ""))
	if parent != "" and DB.skills.has(parent):
		lines.append("Nhánh từ: " + str(DB.skills[parent].get("name", parent)))
	lines.append("")
	var kind := str(s.get("kind", ""))
	if kind == "passive" or kind in PlayerData.ATTACK_SKILL_KINDS:
		var bonus := pd.skill_bonus_level(id)
		var lv_text := "Cấp kỹ năng: %d" % pd.skill_level(id)
		if kind != "passive":
			lv_text = "Cấp kỹ năng: %d / %d" % [pd.skill_base_level(id), pd.skill_max_level(id)]
			if bonus > 0:
				lv_text += "  (+%d từ trang bị = cấp %d)" % [bonus, pd.skill_level(id)]
		elif bonus > 0:
			lv_text += "  (+%d từ trang bị)" % bonus
		lines.append(lv_text)
	if kind == "passive":
		lines.append("Kỹ năng bị động: luôn có hiệu lực sau khi mở khóa, không cần dùng.")
		lines.append("Hiệu quả hiện tại:")
		var effects := pd.passive_effects(id)
		for k in effects.keys():
			lines.append("  " + ItemGen.line_text({"k": str(k), "v": float(effects[k])}))
		lines.append("Mỗi cấp cộng thêm từ trang bị tăng hiệu quả +%d%%." % int(round(float(DB.stat_rules.get("passive_level_scale", 0.5)) * 100.0)))
		return "\n".join(lines)
	lines.append("Tiêu hao: %d MP" % int(s.get("mp", 0)))
	lines.append("Hồi chiêu: %s giây" % UIKit.num(float(s.get("cooldown", 0.0))))
	var mult := pd.skill_damage_mult(id) if float(s.get("damage_mult", 0.0)) > 0.0 else 0.0
	if mult > 0.0:
		var each := ""
		if kind == "projectile" and int(s.get("count", 1)) > 1:
			each = " mỗi tia"
		elif kind in ["area", "volley", "chain_dash", "lightning_strike", "chain_lightning", "turret", "meteor", "shockwave", "cone", "orbit", "vortex", "boomerang"]:
			each = " mỗi lần trúng"
		lines.append("Sát thương: %d%% Tấn công (khoảng %d%s)" % [int(round(mult * 100.0)), int(round(float(pd.atk()) * mult * pd.dmg_mult())), each])
		lines.append("Mỗi cấp kỹ năng tăng thêm %d%% sát thương gốc." % int(round(float(s.get("level_scale", DB.stat_rules.get("skill_level_scale", 0.12))) * 100.0)))
	match kind:
		"target_hit":
			lines.append("Tầm đánh: %d" % int(s.get("range", 0)))
		"aoe_self":
			lines.append("Bán kính: %d" % int(s.get("radius", 0)))
		"aoe_target":
			lines.append("Tầm: %d   Bán kính: %d" % [int(s.get("range", 0)), int(s.get("radius", 0))])
		"projectile":
			lines.append("Số tia: %d   Tầm bắn: %d" % [int(s.get("count", 1)), int(s.get("range", 0))])
			if int(s.get("pierce", 0)) > 0:
				lines.append("Xuyên qua tối đa %d mục tiêu" % int(s["pierce"]))
		"beam":
			lines.append("Tia dài %d, rộng %d, trúng mọi kẻ địch trên đường" % [int(s.get("length", 0)), int(s.get("width", 0))])
		"dash":
			lines.append("Lướt tối đa %d, chém mọi kẻ địch trên đường lướt" % int(s.get("range", 0)))
		"chain_dash":
			lines.append("Bán kính: %d   Tối đa %d mục tiêu" % [int(s.get("radius", 0)), int(s.get("max_targets", 0))])
		"volley":
			lines.append("Bán kính: %d   Tối đa %d mục tiêu" % [int(s.get("radius", 0)), int(s.get("max_targets", 0))])
		"area":
			var where := "quanh bạn" if str(s.get("center", "target")) == "self" else "tại mục tiêu (tầm %d)" % int(s.get("range", 0))
			lines.append("Vùng %s, bán kính %d" % [where, int(s.get("radius", 0))])
			var ticks := int(s.get("ticks", 1))
			if ticks > 1:
				lines.append("%d nhịp, mỗi %s giây (tổng tối đa %d%% Tấn công mỗi mục tiêu)" % [ticks, UIKit.num(float(s.get("interval", 0.0))), int(round(mult * 100.0 * float(ticks)))])
			if int(s.get("max_targets", 0)) > 0:
				lines.append("Mỗi nhịp trúng tối đa %d mục tiêu gần nhất" % int(s["max_targets"]))
		"spike_line":
			lines.append("Phóng đường gai dài %d, %d gai (bán kính mỗi gai %d), mỗi kẻ địch trúng một lần" % [int(s.get("length", 0)), int(s.get("spikes", 0)), int(s.get("spike_radius", 0))])
		"lightning_strike":
			lines.append("Sét giáng xuống tối đa %d kẻ địch gần nhất trong %d, %d tia mỗi mục tiêu" % [int(s.get("max_targets", 0)), int(s.get("radius", 0)), int(s.get("bolts", 1))])
		"chain_lightning":
			lines.append("Tầm: %d   Nảy tối đa %d lần trong %d, sát thương còn %d%% sau mỗi lần nảy" % [int(s.get("range", 0)), int(s.get("jumps", 0)), int(s.get("jump_range", 0)), int(round(float(s.get("decay", 0.85)) * 100.0))])
		"turret":
			lines.append("Gọi %s tồn tại %s giây, bắn tối đa %d mục tiêu trong %d mỗi %s giây" % [_look_name(str(s.get("look", "tree"))), UIKit.num(float(s.get("duration", 0.0))), int(s.get("max_targets", 0)), int(s.get("radius", 0)), UIKit.num(float(s.get("interval", 0.0)))])
		"meteor":
			var cnt := int(s.get("count", 1))
			lines.append("Tầm: %d   Thiên thạch bán kính %d rơi sau %s giây%s" % [int(s.get("range", 0)), int(s.get("radius", 0)), UIKit.num(float(s.get("delay", 0.0))), (", %d quả" % cnt) if cnt > 1 else ""])
		"shockwave":
			var rings := int(s.get("rings", 1))
			lines.append("Sóng lan tới %d%s" % [int(s.get("radius", 0)), (", %d vòng" % rings) if rings > 1 else ""])
		"cone":
			var hits := int(s.get("hits", 1))
			lines.append("Chém quạt tầm %d, góc %d độ%s" % [int(s.get("range", 0)), int(s.get("angle", 0)), (", %d nhát" % hits) if hits > 1 else ""])
		"orbit":
			lines.append("%d tinh cầu xoay quanh bạn (bán kính %d) trong %s giây" % [int(s.get("count", 0)), int(s.get("orbit_radius", 0)), UIKit.num(float(s.get("duration", 0.0)))])
		"vortex":
			lines.append("Hố hút bán kính %d trong %s giây, kéo kẻ địch về tâm" % [int(s.get("radius", 0)), UIKit.num(float(s.get("duration", 0.0)))])
		"boomerang":
			lines.append("Ném đi xa %d rồi quay lại, trúng mỗi kẻ địch tối đa hai lần" % int(s.get("range", 0)))
		"leap":
			lines.append("Nhảy bổ tới mục tiêu trong %d, nổ vùng bán kính %d" % [int(s.get("range", 0)), int(s.get("radius", 0))])
		"buff":
			lines.append("%s %+d%% trong %s giây" % [UIKit.stat_name(str(s.get("stat", "atk"))),
					int(round(float(s.get("amount", 0.0)) * 100.0)), UIKit.num(float(s.get("duration", 0.0)))])
		"heal":
			var pct := float(s.get("heal_pct", 0.0))
			lines.append("Hồi %d%% máu tối đa (khoảng %d HP)" % [int(round(pct * 100.0)), int(round(pct * float(pd.max_hp())))])
	if kind in PlayerData.ATTACK_SKILL_KINDS:  # trạng thái dùng chung cho mọi loại tấn công
		if s.has("slow"):
			lines.append("Làm chậm %d%% trong %s giây" % [int(round(float(s["slow"]) * 100.0)), UIKit.num(float(s.get("slow_duration", 2.0)))])
		if s.has("root_dur"):
			lines.append("Trói chân %s giây" % UIKit.num(float(s["root_dur"])))
		if s.has("stun_dur"):
			lines.append("Gây choáng %s giây" % UIKit.num(float(s["stun_dur"])))
		if s.has("paralyze_dur"):
			lines.append("Gây tê liệt %s giây: giảm %d%% phòng thủ và tốc độ, %d%% không ra được đòn" % [
				UIKit.num(float(s["paralyze_dur"])),
				int(round(float(s.get("paralyze_def", 0.5)) * 100.0)),
				int(round(float(s.get("paralyze_miss", 0.5)) * 100.0))])
		if s.has("dot_pct"):
			lines.append("Mất %s%% HP tối đa mỗi giây trong %s giây" % [UIKit.num(float(s["dot_pct"])), UIKit.num(float(s.get("dot_dur", 0.0)))])
		if s.has("poison_def_pct"):
			lines.append("Trúng độc: mất HP bằng %d%% giáp mỗi giây trong %s giây" % [int(round(float(s["poison_def_pct"]) * 100.0)), UIKit.num(float(s.get("poison_dur", 5.0)))])
		if s.has("knockback"):
			lines.append("Hất lùi %d" % int(s["knockback"]))
	if s.has("special"):
		var sp: Dictionary = s["special"]
		lines.append("")
		if pd.special_active(id):
			lines.append("Hiệu ứng đặc biệt (cấp %d) - ĐANG BẬT:" % pd.special_level(id))
		else:
			lines.append("Hiệu ứng đặc biệt - mở ở cấp %d (hiện cấp %d):" % [pd.special_level(id), pd.skill_level(id)])
		lines.append(str(sp.get("desc", "")))
	return "\n".join(lines)


static func _look_name(look: String) -> String:
	match look:
		"crystal":
			return "tinh thể"
		"totem":
			return "trụ đá"
		"statue":
			return "tượng"
	return "cổ thụ"
