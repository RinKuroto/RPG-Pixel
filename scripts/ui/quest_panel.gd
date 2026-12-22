class_name QuestPanel
extends VBoxContainer
## Phần nhiệm vụ trong tab "Nhiệm vụ & Phím tắt": nhiệm vụ đang làm (kèm tiến độ và phần thưởng),
## nhiệm vụ có thể nhận và số nhiệm vụ đã hoàn thành.

var _list: VBoxContainer = null


func _init() -> void:
	add_theme_constant_override("separation", 6)
	add_child(UIKit.label("Nhiệm vụ", 16, UIKit.COL_GOLD))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)


func refresh() -> void:
	if Game.pd == null:
		return
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var pd := Game.pd
	var active := 0
	var done := 0
	for qid in pd.quests.keys():
		if pd.quest_state(qid) == "done":
			done += 1
		else:
			active += 1
			_add_active_card(str(qid), pd)
	if active == 0:
		var l := UIKit.label("Bạn chưa nhận nhiệm vụ nào.\nHãy nói chuyện với NPC có dấu \"!\" trên đầu.", 13, Color(0.75, 0.8, 0.9), true)
		l.custom_minimum_size = Vector2(300, 0)
		_list.add_child(l)

	var available: Array = []
	for qid in DB.quests.keys():
		if pd.quest_available(str(qid)):
			available.append(str(qid))
	if not available.is_empty():
		_list.add_child(UIKit.label("Có thể nhận", 13, UIKit.COL_GOLD))
		for qid in available:
			var q: Dictionary = DB.quests[qid]
			var giver := str(DB.npcs.get(str(q.get("giver", "")), {}).get("name", "?"))
			_list.add_child(UIKit.label("- %s  (Cấp %d, gặp %s)" % [q.get("name", qid), int(q.get("min_level", 1)), giver], 12, Color(0.7, 0.78, 0.9)))
	_list.add_child(UIKit.label("Đã hoàn thành: %d nhiệm vụ" % done, 12, Color(0.6, 0.65, 0.75)))


func _add_active_card(qid: String, pd: PlayerData) -> void:
	var q: Dictionary = DB.quests.get(qid, {})
	var complete := pd.quest_complete(qid)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border := Color(0.4, 0.8, 0.5) if complete else UIKit.COL_BORDER.darkened(0.2)
	card.add_theme_stylebox_override("panel", UIKit.box(Color(0.11, 0.14, 0.23), border, 6, 1, 8))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	card.add_child(box)
	_list.add_child(card)

	var giver := str(DB.npcs.get(str(q.get("giver", "")), {}).get("name", "?"))
	box.add_child(UIKit.label("%s  (Cấp %d)" % [q.get("name", qid), int(q.get("min_level", 1))], 14,
			Color(0.5, 1.0, 0.6) if complete else UIKit.COL_GOLD))
	box.add_child(UIKit.label("Giao bởi: " + giver, 12, Color(0.7, 0.75, 0.85)))
	var brief := UIKit.label(str(q.get("offer", "")), 12, Color(0.62, 0.68, 0.8), true)
	brief.custom_minimum_size = Vector2(290, 0)
	box.add_child(brief)
	for i in q.get("objectives", []).size():
		var obj: Dictionary = q["objectives"][i]
		var need := int(obj["count"])
		var cur := pd.objective_progress(qid, i)
		var what := ""
		if obj["type"] == "kill":
			what = "Hạ " + str(DB.monsters.get(str(obj["target"]), {}).get("name", obj["target"]))
		else:
			what = "Thu thập " + DB.item_name(str(obj["item"]))
		var col := Color(0.6, 1.0, 0.6) if cur >= need else Color.WHITE
		box.add_child(UIKit.label("  - %s: %d/%d" % [what, mini(cur, need), need], 13, col))
	if complete:
		box.add_child(UIKit.label("  Hoàn thành! Hãy quay lại gặp %s." % giver, 13, Color(0.5, 1.0, 0.6)))
	box.add_child(UIKit.label("Thưởng: " + _reward_text(q.get("reward", {})), 12, Color(1.0, 0.88, 0.5)))


func _reward_text(r: Dictionary) -> String:
	var parts: Array = []
	if int(r.get("exp", 0)) > 0:
		parts.append("%d EXP" % int(r["exp"]))
	if int(r.get("gold", 0)) > 0:
		parts.append("%d vàng" % int(r["gold"]))
	if int(r.get("gems", 0)) > 0:
		parts.append("%d Gem" % int(r["gems"]))
	for it in r.get("items", []):
		parts.append("%dx %s" % [int(it.get("count", 1)), DB.item_name(str(it["id"]))])
	return ", ".join(parts) if not parts.is_empty() else "-"
