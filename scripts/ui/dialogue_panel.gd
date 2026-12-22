class_name DialoguePanel
extends PanelContainer
## Hộp thoại NPC: lời chào, nhận / trả nhiệm vụ, mở cửa hàng và các dịch vụ (cường hóa, đục lỗ & khảm đá).
## NPC có khối "bond" (xem Bonds) còn có: trò chuyện, tặng quà, cảnh riêng và mời đi cùng.

## Dịch vụ của NPC (trường "services" trong npcs.json) -> chữ trên nút.
const SERVICE_NAMES := {"enhance": "Cường hóa trang bị", "socket": "Đục lỗ & khảm đá", "wings": "Chế tạo & cường hóa Cánh", "storage": "Kho đồ (rương đồ)"}

signal shop_requested(npc: NPC)
signal service_requested(npc: NPC, kind: String)
signal closed

var npc: NPC = null
const COL_BOND := Color(1.0, 0.72, 0.86)

var _avatar: NpcAvatar = null  ## ảnh chân dung bên trái (xem Avatars); null khi config.dialogue_avatar tắt
var _name: Label = null
var _bond_line: Label = null
var _text: Label = null
var _options: VBoxContainer = null


func _init() -> void:
	var with_avatar := Avatars.enabled()
	custom_minimum_size = Vector2(580 + (108 if with_avatar else 0), 0)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if with_avatar:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		add_child(row)
		_avatar = NpcAvatar.new()
		row.add_child(_avatar)
		row.add_child(root)
	else:
		add_child(root)
	_name = UIKit.label("", 16, UIKit.COL_GOLD)
	root.add_child(_name)
	_bond_line = UIKit.label("", 12, COL_BOND)
	_bond_line.visible = false
	root.add_child(_bond_line)
	_text = UIKit.label("", 14, Color.WHITE, true)
	_text.custom_minimum_size = Vector2(540, 64)
	root.add_child(_text)
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 6)
	root.add_child(_options)
	hide()


func start(p_npc: NPC) -> void:
	npc = p_npc
	show()
	_set_face("npc")
	_show_main()


func close() -> void:
	hide()
	npc = null
	closed.emit()


func _clear_options() -> void:
	for c in _options.get_children():
		c.queue_free()


func _add_option(text: String, callback: Callable) -> void:
	var b := UIKit.button(text, Vector2(0, 34))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(callback)
	_options.add_child(b)


## Đổi ảnh chân dung theo người đang nói: "npc" (kèm nét mặt tuỳ chọn như "angry"), "player" hoặc "narrator" (ẩn ảnh người, giữ ảnh NPC làm tối).
func _set_face(who: String, face: String = "") -> void:
	if _avatar == null or npc == null:
		return
	if who == "player":
		_avatar.dimmed = false
		_avatar.show_portrait(Avatars.player_texture(face), Avatars.player_color(), Game.pd.player_name)
		return
	_avatar.dimmed = who == "narrator"
	_avatar.show_portrait(Avatars.texture(npc.def, npc.npc_id, face), npc.color, npc.display_name())


func _show_main() -> void:
	if npc == null:
		return
	var pd := Game.pd
	_set_face("npc")
	_name.text = npc.display_name()
	var lines: Array = npc.def.get("greeting", ["..."])
	if Bonds.has_bond(npc.npc_id):
		lines = Bonds.greeting_lines(npc.npc_id, pd.bond_level(npc.npc_id))
	_set_bond_line()
	_text.text = "\n".join(lines)
	_clear_options()
	for qid in npc.def.get("quests", []):
		var q: Dictionary = DB.quests.get(qid, {})
		if pd.quest_complete(qid):
			_add_option("[?]  %s  -  Trả nhiệm vụ" % q.get("name", qid), _show_done.bind(qid))
		elif pd.quest_state(qid) == "active":
			_add_option("[...]  %s  (đang làm)" % q.get("name", qid), _show_progress.bind(qid))
		elif pd.quest_available(qid):
			_add_option("[!]  %s" % q.get("name", qid), _show_offer.bind(qid))
	if npc.def.get("shop", null) != null:
		_add_option("Cửa hàng", func() -> void: shop_requested.emit(npc))
	for kind in npc.def.get("services", []):
		var service := str(kind)
		_add_option(str(SERVICE_NAMES.get(service, service)), func() -> void: service_requested.emit(npc, service))
	if not SkillLearn.taught_by(npc.npc_id).is_empty():  # NPC nằm trong "learn.npcs" của ít nhất một kỹ năng
		_add_option("Học kỹ năng", _show_trainer)
	var did := str(npc.def.get("dungeon", ""))
	if did != "" and Dungeons.def_of(did).size() > 0:
		_add_dungeon_options(did)
	_add_bond_options()
	_add_boss_form_option()
	_add_option("Tạm biệt", close)


# ------------------------------------------------------------------ hóa Boss (NPC có khối "boss_form", xem NpcForm)
func _add_boss_form_option() -> void:
	var bf := NpcForm.def_of(npc.def)
	if bf.is_empty() or npc.transformed or (Game.world != null and bool(Game.world.call("is_safe_form_blocked"))):
		return
	var why := NpcForm.blocker(bf)
	var label := str(bf.get("prompt", "Khiêu chiến")).replace("{name}", npc.display_name())
	_add_option(label if why == "" else "%s  (%s)" % [label, why], _show_boss_ask)
	(_options.get_child(_options.get_child_count() - 1) as Button).disabled = why != ""


func _show_boss_ask() -> void:
	var bf := NpcForm.def_of(npc.def)
	if bf.is_empty():
		_show_main()
		return
	_set_face("npc", "angry")
	_name.text = npc.display_name()
	_bond_line.visible = false
	_text.text = _fill(str(bf.get("ask", "Ngươi muốn thử sức với ta sao?")))
	_clear_options()
	var n := npc
	_add_option(str(bf.get("confirm", "Chiến!")), func() -> void:
		close()
		if Game.world != null and is_instance_valid(n):
			Game.world.call("npc_transform", n))
	_add_option(str(bf.get("cancel", "Để sau")), _show_main)


# ------------------------------------------------------------------ phó bản (NPC có trường "dungeon" trong npcs.json)
## Ở làng: thông tin + vào phó bản. Đang ở trong phó bản: bắt đầu đợt sớm / rời phó bản.
func _add_dungeon_options(did: String) -> void:
	var df: Variant = Game.world.get("defense") if Game.world != null else null
	if df != null:
		var mode := df as DefenseMode
		if mode.is_over():
			_add_option("Rời phó bản", _dungeon_leave.bind(mode))
			return
		if mode.phase == DefenseMode.Phase.PREP or mode.phase == DefenseMode.Phase.BREAK:
			_add_option("Bắt đầu đợt kế tiếp ngay", _dungeon_skip.bind(mode))
		_add_option("Rời phó bản (bỏ cuộc, mất lượt)", _dungeon_leave.bind(mode))
		return
	var d := Dungeons.def_of(did)
	_add_option("Phó bản: %s  (hôm nay còn %d / %d lượt)" % [str(d.get("name", did)), Dungeons.runs_left(did), Dungeons.max_per_day(did)], _show_dungeon.bind(did))


func _dungeon_skip(mode: DefenseMode) -> void:
	mode.skip_wait()
	close()


func _dungeon_leave(mode: DefenseMode) -> void:
	close()
	mode.leave()


func _show_dungeon(did: String) -> void:
	var d := Dungeons.def_of(did)
	var pd := Game.pd
	_name.text = "%s - %s" % [npc.display_name(), str(d.get("name", did))]
	var boss_txt := ""
	for f in Dungeons.boss_floors(did):
		boss_txt += ("" if boss_txt == "" else ", ") + str(f)
	var costs: Array = Dungeons.entry_cfg(did).get("gem_costs", [])
	var cost_txt := ""
	for c in costs:
		cost_txt += ("" if cost_txt == "" else " / ") + str(int(c))
	var lines: Array = [str(d.get("desc", "")), ""]
	lines.append("Yêu cầu: cấp %d.  Gồm %d tầng%s." % [int(d.get("min_level", 1)), Dungeons.floor_count(did), (", Boss ở tầng " + boss_txt) if boss_txt != "" else ""])
	lines.append("Mỗi ngày %d lượt miễn phí, các lượt thêm tốn %s Gem (tối đa %d lượt)." % [Dungeons.free_per_day(did), cost_txt if cost_txt != "" else "0", Dungeons.max_per_day(did)])
	lines.append("Hôm nay đã vào %d lượt.  Kỷ lục: tầng %d.  Thông quan: %d lần.  Bạn có %d Gem." % [Dungeons.runs_today(did), int(pd.dungeon_best.get(did, 0)), int(pd.dungeon_clears.get(did, 0)), pd.gems])
	_text.text = "\n".join(lines)
	_clear_options()
	var why := Dungeons.entry_blocker(did)
	var label := "Vào phó bản  (%s)" % Dungeons.cost_text(did)
	if why != "":
		label += "  -  " + why
	_add_option(label, _dungeon_enter.bind(did))
	if why != "":
		(_options.get_child(_options.get_child_count() - 1) as Button).modulate = Color(1, 1, 1, 0.6)
	_add_option("Quay lại", _show_main)


func _dungeon_enter(did: String) -> void:
	var why := Dungeons.entry_blocker(did)
	if why != "":
		_text.text = why
		return
	close()
	Game.enter_dungeon(did)


func _reward_text(qid: String) -> String:
	var rw: Dictionary = DB.quests.get(qid, {}).get("reward", {})
	var parts: Array = []
	if int(rw.get("exp", 0)) > 0:
		parts.append("%d kinh nghiệm" % int(rw["exp"]))
	if int(rw.get("gold", 0)) > 0:
		parts.append("%d vàng" % int(rw["gold"]))
	if int(rw.get("gems", 0)) > 0:
		parts.append("%d Gem" % int(rw["gems"]))
	for it in rw.get("items", []):
		parts.append("%s x%d" % [DB.item_name(str(it["id"])), int(it["count"])])
	return "Phần thưởng: " + ", ".join(parts)


func _show_offer(qid: String) -> void:
	var q: Dictionary = DB.quests[qid]
	_name.text = "%s - %s" % [npc.display_name(), q["name"]]
	_text.text = "%s\n\n%s" % [q.get("offer", ""), _reward_text(qid)]
	_clear_options()
	_add_option("Nhận nhiệm vụ", func() -> void:
		Game.pd.accept_quest(qid)
		_show_main())
	_add_option("Để sau", _show_main)


func _show_progress(qid: String) -> void:
	var q: Dictionary = DB.quests[qid]
	_name.text = "%s - %s" % [npc.display_name(), q["name"]]
	_text.text = str(q.get("progress", ""))
	_clear_options()
	_add_option("Quay lại", _show_main)


func _show_done(qid: String) -> void:
	var q: Dictionary = DB.quests[qid]
	var reward := _reward_text(qid)
	if not Game.pd.turn_in_quest(qid):
		_show_main()
		return
	_name.text = "%s - %s" % [npc.display_name(), q["name"]]
	_text.text = "%s\n\n%s" % [q.get("done", ""), reward]
	_clear_options()
	_add_option("Cảm ơn", _show_main)


# ------------------------------------------------------------------ hảo hữu
func _set_bond_line() -> void:
	var id := npc.npc_id
	if not Bonds.has_bond(id):
		_bond_line.visible = false
		return
	var pts := Game.pd.bond_points(id)
	var idx := Bonds.level_index(id, pts)
	var nxt := Bonds.next_at(id, idx)
	var progress := "%d điểm (tối đa)" % pts if nxt < 0 else "%d / %d" % [pts, nxt]
	_bond_line.text = "Hảo hữu: %s  -  %s" % [Bonds.level_title(id, idx), progress]
	_bond_line.visible = true


func _add_bond_options() -> void:
	var id := npc.npc_id
	if not Bonds.has_bond(id):
		return
	var pd := Game.pd
	var chat_tag := "  (+%d hảo hữu hôm nay)" % int(Bonds.cfg().get("talk_points", 2)) if pd.can_chat_today(id) else ""
	_add_option("Trò chuyện" + chat_tag, _show_chat)
	var left := pd.gifts_left(id)
	_add_option("Tặng quà  (còn %d lần hôm nay)" % left, _show_gifts)
	var scenes := Bonds.scenes(id)
	if not scenes.is_empty():
		var tag := "  [Mới]" if Bonds.has_new_scene(id, pd) else ""
		_add_option("Cảnh riêng" + tag, _show_scenes)
	if Bonds.can_recruit(id):
		if pd.is_ally_active(id):
			_add_option("Chia tay (đang đi cùng bạn)", _show_recruit)
		else:
			var why := pd.recruit_blocker(id)
			var label := "Mời đi cùng" if not pd.is_ally(id) else "Triệu tập đi cùng"
			if why != "":
				label += "  -  " + why
			_add_option(label, _show_recruit)
			if why != "":
				(_options.get_child(_options.get_child_count() - 1) as Button).modulate = Color(1, 1, 1, 0.6)


func _show_chat() -> void:
	var id := npc.npc_id
	var gained := Game.pd.chat_with(id)
	var lines := Bonds.chat_lines(id)
	var text := str(lines[randi() % lines.size()]) if not lines.is_empty() else "..."
	if gained > 0:
		text += "\n\n(+%d hảo hữu)" % gained
	elif not Game.pd.can_chat_today(id):
		text += "\n\n(Hôm nay bạn đã trò chuyện rồi, mai sẽ có thêm điểm hảo hữu.)"
	_name.text = npc.display_name()
	_set_bond_line()
	_text.text = _fill(text)
	_clear_options()
	_add_option("Quay lại", _show_main)


func _show_gifts(reply: String = "") -> void:
	var id := npc.npc_id
	var pd := Game.pd
	_name.text = "%s - Tặng quà" % npc.display_name()
	_set_bond_line()
	var intro := "Chọn món quà muốn tặng. Còn %d lần tặng hôm nay." % pd.gifts_left(id)
	_text.text = reply if reply != "" else intro
	_clear_options()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 190)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	_options.add_child(scroll)
	var any := false
	for i in pd.inventory.size():
		var s: Variant = pd.inventory[i]
		if s == null or not Bonds.is_giftable(id, str(s["id"])):
			continue
		any = true
		var item_id := str(s["id"])
		var value := Bonds.gift_value(id, item_id)
		var kind := Bonds.taste(id, item_id)
		var tag := "  [Thích]" if kind == "like" else ("  [Không thích]" if kind == "dislike" else "")
		var b := UIKit.button("%s x%d    %s%d hảo hữu%s" % [DB.item_name(item_id), int(s["count"]), "+" if value >= 0 else "", value, tag], Vector2(0, 32))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = pd.gifts_left(id) <= 0
		b.pressed.connect(_give.bind(i))
		list.add_child(b)
	if not any:
		list.add_child(UIKit.label("Bạn không có món quà nào hợp để tặng. Thương nhân Bo bán hoa và quà tặng.", 12, Color(0.7, 0.75, 0.85), true))
	_add_option("Quay lại", _show_main)


# ------------------------------------------------------------------ NPC dạy kỹ năng (khối "learn" trong skills.json)
func _show_trainer(reply: String = "") -> void:
	var id := npc.npc_id
	var pd := Game.pd
	_name.text = "%s - Học kỹ năng" % npc.display_name()
	_set_bond_line()
	_text.text = reply if reply != "" else "Ta có thể truyền dạy những chiêu này nếu ngươi đủ cấp và đủ học phí."
	_clear_options()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 190)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	_options.add_child(scroll)
	var any := false
	for sid in SkillLearn.taught_by(id):
		var key := str(sid)
		if not SkillLearn.class_allowed(key, pd.class_id):
			continue  # chiêu của lớp khác: không hiện
		any = true
		var sk: Dictionary = DB.skills[key]
		var learned := pd.learned_skills.has(key)
		var why := "" if learned else pd.npc_learn_blocker(key, id)
		var label := "%s   (cấp %d)   -   %s" % [str(sk.get("name", key)), SkillLearn.min_level(key), "Đã học" if learned else SkillLearn.cost_text(key)]
		var b := UIKit.button(label, Vector2(0, 32))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = learned or why != ""
		b.pressed.connect(_learn.bind(key))
		list.add_child(b)
		var info := str(sk.get("desc", ""))
		if not learned and why != "":
			info = (info + "\n" if info != "" else "") + "(" + why + ")"
		if info != "":
			list.add_child(UIKit.label(info, 12, Color(0.7, 0.75, 0.85), true))
	if not any:
		list.add_child(UIKit.label("Ta chưa có gì để dạy lớp của ngươi.", 12, Color(0.7, 0.75, 0.85), true))
	_add_option("Quay lại", _show_main)


func _learn(skill_id: String) -> void:
	var pd := Game.pd
	var sname := str(DB.skills.get(skill_id, {}).get("name", skill_id))
	if pd.learn_from_npc(skill_id, npc.npc_id):
		_show_trainer("Tốt lắm. Ngươi đã học được %s." % sname)
	else:
		_show_trainer(pd.npc_learn_blocker(skill_id, npc.npc_id))


func _give(index: int) -> void:
	var id := npc.npc_id
	var res := Game.pd.give_gift(id, index)
	if not bool(res.get("ok", false)):
		_show_gifts(Bonds.gift_reply(id, "full") if str(res.get("taste", "")) == "full" else "")
		return
	var delta := int(res["delta"])
	var reply := Bonds.gift_reply(id, str(res["taste"]))
	_show_gifts("%s\n\n(%s%d hảo hữu)" % [reply, "+" if delta >= 0 else "", delta])


func _show_scenes() -> void:
	var id := npc.npc_id
	var pd := Game.pd
	_set_face("npc")
	_name.text = "%s - Cảnh riêng" % npc.display_name()
	_set_bond_line()
	_text.text = "Những khoảnh khắc riêng với %s. Cảnh mới mở khi hảo hữu đủ cao." % npc.display_name()
	_clear_options()
	for raw in Bonds.scenes(id):
		var sc: Dictionary = raw
		var title := str(sc.get("name", sc.get("id", "Cảnh")))
		if Bonds.scene_unlocked(id, sc, pd):
			var tag := "  (xem lại)" if pd.scene_seen(str(sc.get("id", ""))) else "  [Mới]"
			_add_option(title + tag, _play_scene.bind(sc, 0))
		else:
			var need := "Cần %d hảo hữu" % int(sc.get("at", 0))
			var q := str(sc.get("quest", ""))
			if q != "" and pd.quest_state(q) != "done":
				need += " và hoàn thành nhiệm vụ \"%s\"" % str(DB.quests.get(q, {}).get("name", q))
			_add_option("???  -  " + need, _show_scenes)
			(_options.get_child(_options.get_child_count() - 1) as Button).disabled = true
	_add_option("Quay lại", _show_main)


func _speaker(who: String) -> String:
	match who:
		"npc", "":
			return npc.display_name()
		"player":
			return Game.pd.player_name
		"narrator":
			return ""
	return who


func _fill(text: String) -> String:
	return text.replace("{player}", Game.pd.player_name)


## Phát từng câu thoại của cảnh. Xong cảnh thì lần đầu nhận thưởng.
func _play_scene(sc: Dictionary, idx: int) -> void:
	var lines: Array = sc.get("lines", [])
	if idx >= lines.size():
		_end_scene(sc)
		return
	var line: Dictionary = lines[idx]
	var who_key := str(line.get("who", "npc"))
	_set_face(who_key if who_key in ["npc", "player", "narrator"] else "npc", str(line.get("face", "")))
	var who := _speaker(who_key)
	_name.text = "%s - %s" % [npc.display_name(), str(sc.get("name", ""))] if who == "" else who
	_bond_line.visible = false
	_text.text = _fill(str(line.get("text", "")))
	_clear_options()
	var last := idx + 1 >= lines.size()
	_add_option("Kết thúc" if last else "Tiếp tục", _play_scene.bind(sc, idx + 1))


func _end_scene(sc: Dictionary) -> void:
	_set_face("npc")
	var id := npc.npc_id
	var first := not Game.pd.scene_seen(str(sc.get("id", "")))
	var rw: Variant = sc.get("reward", {})
	var rw_text := ""
	if first and typeof(rw) == TYPE_DICTIONARY:
		rw_text = Bonds.reward_text(rw as Dictionary)
	Game.pd.finish_scene(id, sc)
	_name.text = "%s - %s" % [npc.display_name(), str(sc.get("name", ""))]
	_set_bond_line()
	_text.text = "Cảnh kết thúc." + ("\n\nPhần thưởng: " + rw_text if rw_text != "" else "")
	_clear_options()
	_add_option("Quay lại", _show_scenes)


func _show_recruit() -> void:
	var id := npc.npc_id
	var pd := Game.pd
	var r := Bonds.recruit_def(id)
	_name.text = "%s - Đồng hành" % npc.display_name()
	_set_bond_line()
	var lines: Variant = r.get("lines", {})
	var text := str(r.get("desc", ""))
	var skills: Array = r.get("skills", [])
	if not skills.is_empty():
		var names: Array = []
		for sk in skills:
			names.append("%s (cấp %d)" % [str(sk.get("name", "")), int(sk.get("unlock_level", 1))])
		text += "\nChiêu: " + ", ".join(names)
	text += "\nCấp đồng hành hiện tại: %d (tăng khi hảo hữu cao hơn)." % Bonds.ally_level(id, pd)
	_clear_options()
	if pd.is_ally_active(id):
		_text.text = text
		_add_option("Chia tay", func() -> void:
			pd.dismiss_ally(id)
			_say_line(lines, "leave", "Hẹn gặp lại."))
	else:
		var why := pd.recruit_blocker(id)
		var cost_v: Variant = r.get("cost", {})
		var cost := int((cost_v as Dictionary).get("gold", 0)) if typeof(cost_v) == TYPE_DICTIONARY else 0
		if cost > 0 and not pd.is_ally(id):
			text += "\nChi phí mời lần đầu: %d vàng." % cost
		_text.text = text if why == "" else text + "\n\n" + why
		var b := UIKit.button("Mời đi cùng" if not pd.is_ally(id) else "Triệu tập", Vector2(0, 34))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = why != ""
		b.pressed.connect(func() -> void:
			if pd.recruit(id):
				_say_line(lines, "join", "Được, ta đi cùng."))
		_options.add_child(b)
	_add_option("Quay lại", _show_main)


func _say_line(lines: Variant, key: String, fallback: String) -> void:
	var s := fallback
	if typeof(lines) == TYPE_DICTIONARY and (lines as Dictionary).has(key):
		s = str((lines as Dictionary)[key])
	_set_face("npc")
	_name.text = npc.display_name()
	_set_bond_line()
	_text.text = _fill(s)
	_clear_options()
	_add_option("Quay lại", _show_main)
