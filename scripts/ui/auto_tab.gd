class_name AutoTab
extends ScrollContainer
## Tab "Auto" trong Menu: tự đánh, tự dùng kỹ năng (buff / hồi máu bật riêng từng kỹ năng), tự nhặt đồ theo phẩm chất tối thiểu.
## Mọi thay đổi ghi thẳng vào PlayerData.auto (lưu theo nhân vật); logic chạy ở AutoPlay và Player. HUD gọi refresh() mỗi lần mở tab.

const SIZE := Vector2(360, 330)
const ON_COLOR := Color(0.55, 1.0, 0.6)

var _col: VBoxContainer = null
var _b_attack: Button = null
var _b_skills: Button = null
var _b_pickup: Button = null
var _b_plain: Button = null
var _b_revive: Button = null
var _potion_switches: Dictionary = {}  ## "hp" / "mp" -> Button bật / tắt
var _potion_labels: Dictionary = {}  ## "hp" / "mp" -> Label "dưới 50%"
var _q_buttons: Array = []  ## [Button, id phẩm chất]
var _skill_box: VBoxContainer = null
var _skill_sig: String = ""
var _skill_btns: Dictionary = {}  ## id kỹ năng -> Button BẬT / TẮT


func _init() -> void:
	custom_minimum_size = SIZE
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_col = VBoxContainer.new()
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", 6)
	add_child(_col)
	_build()


func _build() -> void:
	_col.add_child(UIKit.label("Chiến đấu", 14, UIKit.COL_GOLD))
	_b_attack = _switch("attack")
	_b_skills = _switch("skills")
	_col.add_child(_hint("Tự đánh chọn quái gần nhất rồi đuổi đánh. Tạm dừng một lúc khi bạn tự di chuyển; không chạy khi đang cưỡi thú hoặc ở khu an toàn. Phím T bật / tắt tự đánh."))

	_col.add_child(UIKit.label("Bình thuốc", 14, UIKit.COL_GOLD))
	_col.add_child(_potion_row("hp"))
	_col.add_child(_potion_row("mp"))
	_col.add_child(_hint("Tự uống bình có trong túi khi HP / MP xuống dưới mức %% bạn đặt (bấm - / + đổi 5%%). Hai lần uống cách nhau ít nhất %.1f giây. Hết bình sẽ báo một lần trong nhật ký." % AutoPlay.num("potion_interval", 1.0)))

	_col.add_child(UIKit.label("Hồi sinh", 14, UIKit.COL_GOLD))
	_b_revive = _switch("revive")
	_col.add_child(_hint("Khi gục mà trong túi có vật phẩm hồi sinh (Bùa Hồi Sinh...), Auto tự dùng nó để hồi sinh ngay tại chỗ. Tắt thì game hiện hộp thoại hỏi bạn mỗi lần gục (không trả lời thì coi như không dùng)."))

	_col.add_child(UIKit.label("Kỹ năng tự dùng", 14, UIKit.COL_GOLD))
	_skill_box = VBoxContainer.new()
	_skill_box.add_theme_constant_override("separation", 4)
	_col.add_child(_skill_box)
	_col.add_child(_hint("Buff được dùng lại khi hết hiệu lực (chỉ khi có quái ở gần), hồi máu dùng khi máu thấp; cả hai tự dùng theo ô BẬT bên phải, không cần bật \"Tự dùng kỹ năng tấn công\". Kỹ năng tấn công chỉ tự dùng khi đã bật nó ở mục Chiến đấu."))

	_col.add_child(UIKit.label("Nhặt đồ", 14, UIKit.COL_GOLD))
	_b_pickup = _switch("pickup")
	_col.add_child(UIKit.label("Phẩm chất thấp nhất vẫn nhặt:", 12, Color(0.85, 0.92, 1.0)))
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	var ids: Array = DB.qualities.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool:
		return int(DB.qualities[a].get("rank", 0)) < int(DB.qualities[b].get("rank", 0)))
	for qid in ids:
		var q: Dictionary = DB.qualities[qid]
		var b := UIKit.button(str(q.get("name", qid)), Vector2(0, 30))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_group = group
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color.from_string(str(q.get("color", "#ffffff")), Color.WHITE))
		b.add_theme_color_override("font_pressed_color", Color.from_string(str(q.get("color", "#ffffff")), Color.WHITE))
		b.add_theme_color_override("font_hover_pressed_color", Color.from_string(str(q.get("color", "#ffffff")), Color.WHITE))
		var active_style := UIKit.active_box(Color(0.30, 0.38, 0.62), UIKit.COL_GOLD, 6, 2, 6)
		b.add_theme_stylebox_override("pressed", active_style)
		b.add_theme_stylebox_override("hover_pressed", active_style)
		b.pressed.connect(_on_quality.bind(str(qid)))
		qrow.add_child(b)
		_q_buttons.append([b, str(qid)])
	_col.add_child(qrow)
	_b_plain = _switch("pickup_plain")
	_col.add_child(_hint("Bật \"Tự nhặt đồ\" thì nhân vật tự đi tới nhặt đồ ở gần và chỉ nhặt vật phẩm, trang bị từ phẩm chất đã chọn trở lên; món thấp hơn nằm lại trên đất. Vàng và Gem luôn được nhặt. Tắt thì nhặt mọi thứ như bình thường."))


## Một hàng: nút bật / tắt tự dùng bình, rồi "- dưới N% +" để người chơi đặt ngưỡng.
func _potion_row(kind: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var sw := UIKit.button("", Vector2(0, 32))
	sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sw.pressed.connect(func() -> void:
		AutoPlay.set_flag("potion_" + kind, not AutoPlay.flag("potion_" + kind))
		refresh())
	row.add_child(sw)
	var minus := UIKit.button("-", Vector2(32, 32))
	minus.pressed.connect(func() -> void:
		AutoPlay.set_potion_pct(kind, AutoPlay.potion_pct(kind) - 5)
		refresh())
	row.add_child(minus)
	var lbl := UIKit.label("", 13, Color(0.9, 0.95, 1.0))
	lbl.custom_minimum_size = Vector2(74, 0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lbl)
	var plus := UIKit.button("+", Vector2(32, 32))
	plus.pressed.connect(func() -> void:
		AutoPlay.set_potion_pct(kind, AutoPlay.potion_pct(kind) + 5)
		refresh())
	row.add_child(plus)
	_potion_switches[kind] = sw
	_potion_labels[kind] = lbl
	return row


func _hint(text: String) -> Label:
	var l := UIKit.label(text, 11, Color(0.7, 0.78, 0.9), true)
	l.custom_minimum_size = Vector2(SIZE.x - 24.0, 0)
	return l


## Nút bật / tắt một cờ của Auto (hiện "<tên>: BẬT / TẮT").
func _switch(key: String) -> Button:
	var b := UIKit.button("", Vector2(0, 32))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		AutoPlay.set_flag(key, not AutoPlay.flag(key))
		refresh())
	_col.add_child(b)
	return b


func _flag_text(b: Button, label: String, on: bool) -> void:
	b.text = "%s: %s" % [label, "BẬT" if on else "TẮT"]
	if on:
		b.add_theme_color_override("font_color", ON_COLOR)
	else:
		b.remove_theme_color_override("font_color")


func _on_quality(qid: String) -> void:
	if Game.pd != null:
		Game.pd.auto["pickup_quality"] = qid


## Cập nhật chữ / trạng thái các nút theo cài đặt hiện tại và dựng lại danh sách kỹ năng nếu bộ kỹ năng đã đổi.
func refresh() -> void:
	if Game.pd == null:
		return
	_flag_text(_b_attack, "Tự đánh quái gần", AutoPlay.flag("attack"))
	_flag_text(_b_skills, "Tự dùng kỹ năng tấn công", AutoPlay.flag("skills"))
	for kind in _potion_switches:
		_flag_text(_potion_switches[kind], "Bình HP" if kind == "hp" else "Bình MP", AutoPlay.flag("potion_" + str(kind)))
		(_potion_labels[kind] as Label).text = "dưới %d%%" % AutoPlay.potion_pct(str(kind))
	_flag_text(_b_revive, "Tự dùng vật phẩm hồi sinh", AutoPlay.flag("revive"))
	_flag_text(_b_pickup, "Tự nhặt đồ theo phẩm chất", AutoPlay.flag("pickup"))
	_flag_text(_b_plain, "Nhặt cả đồ không có phẩm chất", AutoPlay.flag("pickup_plain"))
	var cur := str(AutoPlay.state().get("pickup_quality", "white"))
	for pair in _q_buttons:
		(pair[0] as Button).set_pressed_no_signal(str(pair[1]) == cur)
	_refresh_skills()


func _refresh_skills() -> void:
	var ids := AutoPlay.skill_ids()
	var sig := ",".join(ids) + "|" + str(Game.pd.level)
	if sig != _skill_sig:
		_skill_sig = sig
		for c in _skill_box.get_children():
			c.queue_free()
		_skill_btns.clear()
		if ids.is_empty():
			_skill_box.add_child(UIKit.label("Chưa có kỹ năng chủ động.", 12, Color(0.7, 0.75, 0.85)))
		for sid in ids:
			_skill_box.add_child(_skill_row(str(sid)))
	for sid in _skill_btns:
		var on := AutoPlay.skill_enabled(str(sid))
		var b: Button = _skill_btns[sid]
		b.text = "BẬT" if on else "TẮT"
		if on:
			b.add_theme_color_override("font_color", ON_COLOR)
		else:
			b.remove_theme_color_override("font_color")


func _skill_row(sid: String) -> HBoxContainer:
	var s: Dictionary = DB.skills.get(sid, {})
	var role := AutoPlay.skill_role(sid)
	var tag := "Buff" if role == "buff" else ("Hồi máu" if role == "heal" else "Tấn công")
	var need := int(s.get("unlock_level", 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var name_l := UIKit.label("%s  [%s]%s" % [str(s.get("name", sid)), tag, "  (cấp %d)" % need if Game.pd.level < need else ""], 13,
			Color.from_string(str(s.get("color", "#ffffff")), Color.WHITE) if Game.pd.level >= need else Color(0.55, 0.57, 0.62))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	row.add_child(name_l)
	var b := UIKit.button("", Vector2(60, 28))
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(func() -> void:
		AutoPlay.set_skill(sid, not AutoPlay.skill_enabled(sid))
		_refresh_skills())
	row.add_child(b)
	_skill_btns[sid] = b
	return row
