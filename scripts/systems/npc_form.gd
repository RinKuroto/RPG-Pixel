class_name NpcForm
extends RefCounted
## NPC có khả năng hóa thành Boss: người chơi chọn "khiêu chiến" trong hội thoại, NPC biến thành Boss tại chỗ và đánh người chơi.
## Hạ Boss xong thì NPC quay lại (đứng đúng chỗ cũ) hoặc biến mất hẳn, tuỳ cài đặt. Soạn trong map editor: Sửa NPC > tab "Hóa Boss".
##
## Khối "boss_form" của NPC trong npcs.json:
##   monster       id quái (monsters.json) dùng làm Boss; kỹ năng, đồ rơi, sprite lấy từ quái đó (hạng luôn tính là Boss)
##   prompt        chữ trên nút chọn trong hội thoại (mặc định "Khiêu chiến")
##   ask           lời NPC khi người chơi vừa chọn, trước nút xác nhận
##   confirm       chữ nút đồng ý (mặc định "Chiến!");  cancel  chữ nút từ chối (mặc định "Để sau")
##   min_level     cấp người chơi tối thiểu (mặc định 0)
##   scene         cảnh hóa thân phát trước khi NPC biến thành Boss (xem BossScene); bỏ trống = hóa thân luôn
##   outro         cảnh phát sau khi Boss bị hạ (tuỳ chọn)
##   after         "return" = hạ xong NPC quay lại làm NPC (mặc định);  "vanish" = biến mất hẳn, không xuất hiện lại ở map đó nữa
##   return_delay  giây từ lúc hạ Boss tới lúc NPC quay lại (mặc định 3)
##   return_text   câu nhật ký khi NPC quay lại; vanish_text  câu nhật ký khi biến mất
## "vanish" được ghi vào file save (PlayerData.npc_gone, khoá "id map:id NPC") nên NPC không xuất hiện lại khi vào lại map.

static func def_of(npc_def: Dictionary) -> Dictionary:
	var bf: Variant = npc_def.get("boss_form", {})
	if typeof(bf) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = bf
	if not DB.monsters.has(str(d.get("monster", ""))):
		return {}
	return d


static func key(map_id: String, npc_id: String) -> String:
	return "%s:%s" % [map_id, npc_id]


static func is_gone(map_id: String, npc_id: String) -> bool:
	return Game.pd != null and bool(Game.pd.npc_gone.get(key(map_id, npc_id), false))


## "" nếu người chơi được khiêu chiến, ngược lại là lý do không được (hiện trên nút bị khoá).
static func blocker(bf: Dictionary) -> String:
	var need := int(bf.get("min_level", 0))
	if Game.pd != null and Game.pd.level < need:
		return "cần cấp %d" % need
	return ""
