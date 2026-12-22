class_name ItemRow
extends HBoxContainer
## Một hàng danh sách (cửa hàng...) có tooltip thông tin vật phẩm khi đưa trỏ chuột vào bất kỳ chỗ nào trên hàng.

var inst: Dictionary = {}
var tip_opts: Dictionary = {}


func _init(p_inst: Dictionary = {}, p_opts: Dictionary = {}) -> void:
	inst = p_inst
	tip_opts = p_opts
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "i"  # cần chuỗi không rỗng thì Godot mới gọi _make_custom_tooltip


func _make_custom_tooltip(_for_text: String) -> Object:
	return ItemInfo.tooltip(inst, tip_opts)
