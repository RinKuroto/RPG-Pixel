class_name BuffBar
extends HBoxContainer
## Hàng icon buff của vật phẩm tiêu hao, nằm ngay dưới khung trạng thái. Mỗi loại buff (EXP, sát thương, giáp, may mắn)
## một ô BuffIcon. Dữ liệu lấy từ PlayerData.item_buffs; không có buff nào thì cả hàng ẩn.

var _cells: Dictionary = {}  ## kind -> BuffIcon


func _init() -> void:
	add_theme_constant_override("separation", 4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Gọi mỗi khung hình: thêm ô cho buff mới, cập nhật thời gian, bỏ ô của buff đã hết.
func refresh(pd: PlayerData) -> void:
	for kind in ItemEffects.KIND_ORDER:
		var k := str(kind)
		var amt := pd.item_buff(k)
		var cell: BuffIcon = _cells.get(k)
		if amt <= 0.0:
			if cell != null:
				cell.queue_free()
				_cells.erase(k)
			continue
		if cell == null:
			cell = BuffIcon.new(k)
			_cells[k] = cell
			add_child(cell)
		var ib: Dictionary = pd.item_buffs.get(k, {})
		cell.set_data(amt, float(ib.get("time", 0.0)), float(ib.get("total", 1.0)), str(ib.get("item", "")))
	var idx := 0
	for kind in ItemEffects.KIND_ORDER:  # giữ thứ tự cố định: EXP, sát thương, giáp, may mắn
		var c: BuffIcon = _cells.get(str(kind))
		if c != null:
			move_child(c, idx)
			idx += 1
	visible = not _cells.is_empty()
