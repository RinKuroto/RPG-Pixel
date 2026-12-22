class_name StoryScenes
extends RefCounted
## Cảnh cốt truyện: dữ liệu data/story_scenes.json. Mỗi cảnh là một chuỗi bước dựng sẵn để kể chuyện, dẫn dắt người chơi
## (màn hình đen hiện chữ, ảnh trượt dài kèm chữ, hộp thoại, trận đánh kịch bản, hồi sinh ở map khác).
##
## Mỗi cảnh ("scenes"/<id>) gồm:
##   name      tên gợi nhớ (hiện trong danh sách và map editor)
##   trigger   khi nào phát: {"type": "new_game" | "npc" | "boss_kill" | "map_enter" | "quest_done", ...}
##             "new_game"  lúc bắt đầu game mới (cảnh mở đầu)
##             "npc"       {"id": "npc_id"}      khi bấm nói chuyện với NPC đó (để trống id = mọi NPC)
##             "boss_kill" {"monster": "id"}     khi hạ Boss đó (để trống = mọi Boss)
##             "map_enter" {"map": "map_id"}     khi vào map đó
##             "quest_done"{"quest": "quest_id"} khi trả xong nhiệm vụ đó
##   once      true = chỉ phát một lần (đã phát ghi vào PlayerData.story_seen)
##   skippable true = có nút "Bỏ qua" nhỏ ở góc trên bên phải
##   steps     danh sách bước, phát lần lượt:
##     {"type": "text", "lines": ["..."], "speed": 42}                 màn hình đen, chữ kể chuyện hiện dần
##     {"type": "slide", "image": "story/ten_anh", "style": "void", "title": "...", "text": "...",
##      "seconds": 6, "color": "#ffd98a"}                                ảnh trượt dài kèm chữ (chưa có ảnh thì vẽ bằng code)
##     {"type": "map", "map": "map_id", "spawn": "default", "player_level": 50}   đổi sang map khác (có thể đặt cấp người chơi)
##     {"type": "dialogue", "speaker": "npc_id | monster_id", "lines": [{"who": "npc"|"player"|"narrator", "text": "...", "face": "..."}]}
##     {"type": "battle", "boss": "monster_id", "boss_pos": [x, y], "player_level": 50, "fight_seconds": 28, "weak_hp": 0.35,
##      "boss_hp_mult": 60, "boss_def": 40, "boss_speed": 70, "auto": true,
##      "weak_lines": [...], "ultimate": {"name": "...", "flash": "#a05cff", "shake": 18, "seconds": 2.0}, "defeat_lines": [...]}
##     {"type": "respawn", "map": "map_id", "spawn": "default", "reset_player": true, "lines": [...],
##      "npc": "npc_id", "npc_walk": 200, "npc_lines": [...], "quest": "quest_id"}
## Văn bản dùng được {player}.

const TRIGGERS := ["new_game", "npc", "boss_kill", "map_enter", "quest_done"]
const STEP_TYPES := ["text", "slide", "map", "dialogue", "battle", "respawn"]
const SLIDE_STYLES := ["void", "forest", "village", "battle", "dawn"]


static func data() -> Dictionary:
	var d: Variant = DB.story_scenes
	return d if typeof(d) == TYPE_DICTIONARY else {}


static func enabled() -> bool:
	return bool(data().get("enabled", true))


static func scenes() -> Dictionary:
	var s: Variant = data().get("scenes", {})
	return s if typeof(s) == TYPE_DICTIONARY else {}


static func scene(id: String) -> Dictionary:
	var s: Variant = scenes().get(id, {})
	return s if typeof(s) == TYPE_DICTIONARY else {}


## id cảnh mở đầu (phát khi bắt đầu game mới).
static func opening_id() -> String:
	return str(data().get("opening", ""))


static func seen(id: String) -> bool:
	return Game.pd != null and bool(Game.pd.story_seen.get(id, false))


static func mark_seen(id: String) -> void:
	if Game.pd != null:
		Game.pd.story_seen[id] = true


## Cảnh này có khớp sự kiện (type, info) không.
static func matches(def: Dictionary, type: String, info: Dictionary) -> bool:
	var tr: Variant = def.get("trigger", {})
	if typeof(tr) != TYPE_DICTIONARY:
		return false
	var t: Dictionary = tr
	if str(t.get("type", "")) != type:
		return false
	match type:
		"npc":
			var want := str(t.get("id", ""))
			return want == "" or want == str(info.get("npc", ""))
		"boss_kill":
			var want2 := str(t.get("monster", ""))
			return want2 == "" or want2 == str(info.get("monster", ""))
		"map_enter":
			var want3 := str(t.get("map", ""))
			return want3 == "" or want3 == str(info.get("map", ""))
		"quest_done":
			var want4 := str(t.get("quest", ""))
			return want4 == "" or want4 == str(info.get("quest", ""))
	return true


## Cảnh đầu tiên khớp sự kiện và chưa xem (nếu "once"). Trả về {"id", "def"}; id rỗng nếu không có.
static func pick(type: String, info: Dictionary = {}) -> Dictionary:
	if not enabled():
		return {"id": "", "def": {}}
	for k in scenes().keys():
		var id := str(k)
		var def := scene(id)
		if not matches(def, type, info):
			continue
		if bool(def.get("once", true)) and seen(id):
			continue
		return {"id": id, "def": def}
	return {"id": "", "def": {}}


## Phát cảnh khớp sự kiện (nếu có). Trả về true nếu đã bắt đầu phát.
static func try_trigger(type: String, info: Dictionary = {}) -> bool:
	if Game.story_active or Game.hud == null:
		return false
	var picked := pick(type, info)
	var id := str(picked["id"])
	if id == "":
		return false
	var def: Dictionary = picked["def"]
	mark_seen(id)
	StoryRunner.start(id, def)
	return true


## Thay {player} trong văn bản.
static func fmt(text: String, info: Dictionary = {}) -> String:
	var pname := Game.pd.player_name if Game.pd != null else "Bạn"
	return text.replace("{player}", pname).replace("{monster}", str(info.get("monster_name", "kẻ địch")))
