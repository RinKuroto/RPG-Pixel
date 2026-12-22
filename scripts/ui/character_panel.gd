class_name CharacterPanel
extends PanelContainer
## Bảng nhân vật có 5 tab: Thông tin, Hành trang, Kỹ năng, Thú cưng, Nhiệm vụ & Phím tắt.
## HUD mở bảng bằng open(tab): C -> Thông tin, I / B -> Hành trang, P -> Kỹ năng, N -> Thú cưng, Q -> Nhiệm vụ.
## Muốn thêm một tab: thêm id vào TAB_IDS và tên vào TAB_NAMES, thêm một trang vào _pages (cùng thứ tự) và một nhánh trong _refresh_page().
## Bố cục (UiLayout, data/ui_panels.json + ui_layout.json): kích thước vùng nội dung, tên / thứ tự / ẩn của tab và vị trí các khối trong từng tab
## chỉnh được trong map editor -> Thiết kế Bảng UI. Chưa chỉnh gì thì dùng mặc định trong ui_panels.json.

enum Tab { INFO, BAG, SKILLS, PETS, QUESTS }

const TAB_IDS := ["info", "bag", "skills", "pets", "quests"]
const TAB_NAMES := ["Thông tin", "Hành trang", "Kỹ năng", "Thú cưng", "Nhiệm vụ & Phím tắt"]
const PANEL_ID := "character"

var current_tab: int = Tab.INFO

var _tab_buttons: Array = []
var _pages: Array = []
var _info: CharacterInfoTab = null
var _bag: InventoryPanel = null
var _skills: SkillTreeTab = null
var _pets: PetTab = null
var _quests: QuestPanel = null
var _guide: ShortcutGuide = null


func _init() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	# --- thanh tab + nút đóng
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	root.add_child(bar)
	var group := ButtonGroup.new()
	_tab_buttons.resize(TAB_IDS.size())
	for tab_id in UiLayout.tab_order(PANEL_ID, TAB_IDS):  # thứ tự nút theo bố cục; _tab_buttons vẫn xếp theo thứ tự enum Tab
		var i: int = TAB_IDS.find(tab_id)
		var b := UIKit.button(UiLayout.tab_name(PANEL_ID, str(tab_id), str(TAB_NAMES[i])), Vector2(0, 34))
		b.toggle_mode = true
		b.button_group = group
		b.visible = UiLayout.tab_visible(PANEL_ID, str(tab_id))
		var active_style := UIKit.active_box(Color(0.30, 0.38, 0.62), UIKit.COL_GOLD, 6, 2, 8)
		b.add_theme_stylebox_override("pressed", active_style)
		b.add_theme_stylebox_override("hover_pressed", active_style)
		b.pressed.connect(_select_tab.bind(i))
		bar.add_child(b)
		_tab_buttons[i] = b
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	var close_btn := UIKit.button("Đóng", Vector2(70, 34))
	close_btn.pressed.connect(close)
	bar.add_child(close_btn)

	# --- khu vực nội dung: mỗi tab một trang, chỉ trang hiện tại được hiện
	var area := MarginContainer.new()
	area.custom_minimum_size = UiLayout.content_size(PANEL_ID)
	root.add_child(area)

	_info = CharacterInfoTab.new()
	_bag = InventoryPanel.new()
	_skills = SkillTreeTab.new()
	_pets = PetTab.new()
	var quest_page := Control.new()
	_quests = QuestPanel.new()
	_guide = ShortcutGuide.new()
	UiLayout.add_block(quest_page, "quests.list", _quests)
	UiLayout.add_block(quest_page, "quests.guide", _guide)

	_pages = [_info, _bag, _skills, _pets, quest_page]
	for p in _pages:
		area.add_child(p)
		p.hide()
	hide()


## Mở bảng ở tab chỉ định (-1 = giữ tab đang chọn).
func open(tab: int = -1) -> void:
	if Game.pd == null:
		return
	var pd := Game.pd
	if not pd.stats_changed.is_connected(refresh):
		pd.stats_changed.connect(refresh)
	if not pd.inventory_changed.is_connected(refresh):
		pd.inventory_changed.connect(refresh)
	if not pd.quests_changed.is_connected(refresh):
		pd.quests_changed.connect(refresh)
	if not pd.companions_changed.is_connected(refresh):
		pd.companions_changed.connect(refresh)
	if not pd.bonds_changed.is_connected(refresh):
		pd.bonds_changed.connect(refresh)
	_bag.reset_selection()
	_pets.reset_selection()  # mỗi lần mở bảng đều bỏ chọn ô túi đồ / món trang bị cũ
	_info.reset_selection()
	show()
	_select_tab(current_tab if tab < 0 else tab)


func close() -> void:
	hide()


## Tab đầu tiên đang hiện (theo thứ tự nút trên thanh tab); mọi tab bị ẩn thì lấy tab Thông tin.
func _first_visible_tab() -> int:
	for tab_id in UiLayout.tab_order(PANEL_ID, TAB_IDS):
		if UiLayout.tab_visible(PANEL_ID, str(tab_id)):
			return TAB_IDS.find(tab_id)
	return Tab.INFO


func _select_tab(i: int) -> void:
	i = clampi(i, 0, _pages.size() - 1)
	if not UiLayout.tab_visible(PANEL_ID, str(TAB_IDS[i])):
		i = _first_visible_tab()  # tab này đã bị ẩn trong bố cục: mở tab hiện đầu tiên
	if i == Tab.BAG and current_tab != Tab.BAG:
		_bag.reset_selection()  # vừa chuyển sang tab Hành trang từ tab khác
	if i == Tab.INFO and current_tab != Tab.INFO:
		_info.reset_selection()
	current_tab = i
	for k in _pages.size():
		_pages[k].visible = (k == i)
		(_tab_buttons[k] as Button).set_pressed_no_signal(k == i)
	_refresh_page()


## Làm mới trang đang hiện (nối với các signal stats / inventory / quests của PlayerData).
func refresh() -> void:
	if visible:
		_refresh_page()


func _refresh_page() -> void:
	match current_tab:
		Tab.INFO:
			_info.refresh()
		Tab.BAG:
			_bag.refresh()
		Tab.SKILLS:
			_skills.refresh()
		Tab.PETS:
			_pets.refresh()
		Tab.QUESTS:
			_quests.refresh()
			_guide.refresh()
