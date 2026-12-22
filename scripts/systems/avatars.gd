class_name Avatars
extends RefCounted
## Ảnh chân dung (avatar) hiện trong hộp thoại và cảnh của NPC / Boss.
##
## Tìm ảnh theo thứ tự (không cần ghi đuôi file, hỗ trợ png / webp / jpg):
##   assets/<avatar>_<nét mặt>.png   khi câu thoại có "face" (ví dụ "angry"), nếu có file đó
##   assets/<avatar>.png             ảnh chính
## <avatar> là trường "avatar" của NPC / quái (ví dụ "portraits/captain"); không khai thì dùng "portraits/<id>".
## Người chơi: assets/portraits/player_<id lớp>.png, rồi assets/portraits/player.png.
## Chưa có ảnh thì game vẽ hình bán thân tạm (NpcAvatar), nên thêm ảnh dần dần được.

const PORTRAIT_DIR := "portraits/"


static func enabled() -> bool:
	return bool(DB.cfg("dialogue_avatar", true))


## Đường dẫn ảnh chính (không đuôi) của một NPC / quái.
static func base_path(def: Dictionary, id: String) -> String:
	var a := str(def.get("avatar", "")).strip_edges()
	return a if a != "" else PORTRAIT_DIR + id


static func texture(def: Dictionary, id: String, face: String = "") -> Texture2D:
	var base := base_path(def, id)
	if face != "":
		var t := Assets.tex(base + "_" + face)
		if t != null:
			return t
	return Assets.tex(base)


## Ảnh của người chơi theo lớp nhân vật đang chơi.
static func player_texture(face: String = "") -> Texture2D:
	var cid := Game.pd.class_id if Game.pd != null else ""
	var bases: Array = [PORTRAIT_DIR + "player_" + cid, PORTRAIT_DIR + "player"]
	for b in bases:
		if face != "":
			var t := Assets.tex(str(b) + "_" + face)
			if t != null:
				return t
		var t2 := Assets.tex(str(b))
		if t2 != null:
			return t2
	return null


## Màu nền của hình tạm người chơi: màu của lớp.
static func player_color() -> Color:
	var cid := Game.pd.class_id if Game.pd != null else ""
	var c: Dictionary = DB.classes.get(cid, {})
	return Color.from_string(str(c.get("color", "#8aa4d8")), Color(0.54, 0.64, 0.85))
