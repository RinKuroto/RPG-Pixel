class_name HUD
extends CanvasLayer
## Giao diện chơi game: trạng thái, mục tiêu, joystick ảo, nút đánh / kỹ năng / bình thuốc,
## nhật ký thông báo và các bảng (túi đồ, nhiệm vụ, hội thoại, cửa hàng, menu).
## Cưỡi thú và triệu hồi thú cưng không còn nút ngoài màn hình: nằm trong Menu (Esc), phím tắt R / V vẫn dùng.

var root: Control = null
var joystick: TouchJoystick = null
var message_log: MessageLog = null
var char_panel: CharacterPanel = null  ## bảng nhân vật 4 tab (thông tin, hành trang, kỹ năng, nhiệm vụ)
var dialogue_panel: DialoguePanel = null
var shop_panel: ShopPanel = null
var enhance_panel: EnhancePanel = null  ## Thợ rèn: cường hóa trang bị
var socket_panel: SocketPanel = null  ## Pháp sư: đục lỗ và khảm đá
var wing_panel: WingPanel = null  ## Thợ Cánh: chế tạo và cường hóa cánh
var teleport_panel: TeleportPanel = null  ## Đá dịch chuyển: chọn khu vực đã khám phá để đi tới
var storage_panel: StoragePanel = null  ## Rương đồ: kho riêng ngoài túi đồ (mặc định 50 ô)
var boss_scene: BossScene = null  ## cảnh Boss ngẫu nhiên / NPC hóa Boss (lớp phủ toàn màn hình)
var chest_anim: ChestAnim = null  ## hoạt ảnh mở rương báu (lớp phủ toàn màn hình)
var menu_panel: PanelContainer = null
var _btn_joystick: Button = null  ## nút bật / tắt joystick ảo trong Menu
var gm_panel: GMPanel = null  ## bảng GM (cheat), chỉ có khi "gm_enabled" trong config.json

var _name_label: Label = null
var _bar_hp: StatBar = null
var _bar_mp: StatBar = null
var _bar_exp: StatBar = null
var _gold_label: Label = null
var _gem_label: Label = null
var _map_label: Label = null
var _target_box: PanelContainer = null
var _target_name: Label = null
var _target_bar: StatBar = null
var _boss_box: PanelContainer = null  ## thanh máu Boss ở giữa phía trên màn hình
var _boss_name: Label = null
var _boss_bar: StatBar = null
var _boss_cast: Label = null
var _btn_attack: ActionButton = null
var _skill_btns: Array = []
var _btn_potion_hp: ActionButton = null
var _btn_potion_mp: ActionButton = null
var _btn_dash: ActionButton = null  ## kỹ năng di chuyển của lớp (phím Shift)
var _btn_menu_mount: Button = null  ## nút cưỡi / xuống thú cưỡi trong Menu (tab Chung)
var _btn_menu_pet: Button = null  ## nút triệu hồi / cất thú cưng trong Menu (tab Chung)
var _menu_general: VBoxContainer = null  ## trang "Chung" của Menu
var _auto_tab: AutoTab = null  ## trang "Auto" của Menu
var _menu_tab_btns: Array = []
var _menu_tab: int = 0
var _roam_label: Label = null  ## dòng đỏ: Boss ngẫu nhiên đang xuất hiện ("[BOSS] Tên · Map · còn 12:30"), ẩn khi không có
var _roam_t: float = 0.0
var _announce_box: VBoxContainer = null  ## thông báo lớn giữa phía trên màn hình (announce)
var _announce_title: Label = null
var _announce_sub: Label = null
var _announce_queue: Array = []
var _announce_busy: bool = false
var _auto_label: Label = null  ## dòng xanh dưới tên map: "AUTO: Đánh · Kỹ năng · Nhặt" (ẩn khi không bật gì)
var _pet_label: Label = null  ## dòng thú cưng đang theo dưới thanh EXP
var _bar_hunger: StatBar = null  ## thanh điểm đói dưới thanh EXP (ẩn khi tắt config.json -> hunger.enabled)
var _status_panel: PanelContainer = null  ## khung trạng thái (hàng icon buff bám theo nó)
var _buff_bar: BuffBar = null  ## hàng icon buff của vật phẩm tiêu hao (EXP x2, sát thương +30%...), nằm dưới khung trạng thái
var _spare_label: Label = null  ## dòng vàng dưới thanh EXP: còn điểm chỉ số / kỹ năng chưa dùng (ẩn khi không còn)
var _cheat_label: Label = null  ## dòng đỏ báo các chế độ thử của GM đang bật
var _defense_hud: DefenseHUD = null  ## bảng phó bản phòng thủ (chỉ tạo khi World có DefenseMode)
var _btn_leave_dungeon: Button = null  ## nút "Rời phó bản" trong menu (chỉ hiện khi đang ở phó bản)
var _leave_dungeon_armed: float = 0.0
var _skill_shown: Array = []  ## bố cục HUD: nút kỹ năng i có được hiện không (HudLayout), nút còn tự ẩn khi ô trống
var _dash_shown: bool = true
var _target_shown: bool = true
var _boss_shown: bool = true
var _target_dodges_boss: bool = true  ## khung mục tiêu neo ở nửa trên thì dịch xuống khi thanh Boss hiện


func _ready() -> void:
	layer = 10
	Game.hud = self
	root = Control.new()
	root.theme = UIKit.build_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_joystick()
	_build_status()
	_build_target()
	_build_boss_bar()
	_build_top_right()
	_build_action_buttons()
	_build_log()
	_build_panels()
	Game.message.connect(message_log.add)


## Thông báo lớn giữa phía trên màn hình, tự mờ dần (xếp hàng nếu có nhiều thông báo liên tiếp). Dùng cho Boss ngẫu nhiên xuất hiện.
func announce(title: String, sub: String = "", color: Color = Color(1.0, 0.4, 0.3), seconds: float = 4.0) -> void:
	if not HudLayout.shown("announce"):  # bố cục HUD đã ẩn chữ lớn (nhật ký vẫn ghi)
		return
	_announce_queue.append({"title": title, "sub": sub, "color": color, "secs": seconds})
	if not _announce_busy:
		_next_announce()


func _build_announce() -> void:
	_announce_box = VBoxContainer.new()
	HudLayout.place(_announce_box, "announce")
	_announce_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_announce_box.modulate.a = 0.0
	_announce_title = UIKit.label("", 28, Color(1.0, 0.4, 0.3))
	_announce_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_announce_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_announce_title.add_theme_constant_override("outline_size", 6)
	_announce_box.add_child(_announce_title)
	_announce_sub = UIKit.label("", 16, Color(0.95, 0.95, 1.0))
	_announce_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_announce_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_announce_sub.add_theme_constant_override("outline_size", 4)
	_announce_box.add_child(_announce_sub)
	root.add_child(_announce_box)


func _next_announce() -> void:
	if _announce_queue.is_empty():
		_announce_busy = false
		return
	_announce_busy = true
	var a: Dictionary = _announce_queue.pop_front()
	_announce_title.text = str(a["title"])
	_announce_title.add_theme_color_override("font_color", a["color"])
	_announce_sub.text = str(a["sub"])
	_announce_sub.visible = str(a["sub"]) != ""
	_announce_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_announce_box, "modulate:a", 1.0, 0.35)
	tw.tween_interval(maxf(0.5, float(a["secs"])))
	tw.tween_property(_announce_box, "modulate:a", 0.0, 0.6)
	tw.tween_callback(_next_announce)


func set_map_name(map_name: String, safe: bool) -> void:
	if _map_label != null:
		_map_label.text = map_name + ("  [Khu an toàn]" if safe else "")


# ------------------------------------------------------------------ dựng giao diện
func _build_joystick() -> void:
	joystick = TouchJoystick.new()
	var z: Array = HudLayout.zone()  # vùng chạm theo bố cục HUD (mặc định: 45% bên trái, từ 38% chiều cao xuống đáy)
	joystick.anchor_left = float(z[0])
	joystick.anchor_top = float(z[1])
	joystick.anchor_right = float(z[2])
	joystick.anchor_bottom = float(z[3])
	joystick.radius = HudLayout.joystick_radius()
	root.add_child(joystick)
	joystick.visible = UserSettings.joystick_on()  # mặc định: có màn hình cảm ứng (hoặc force_touch_ui); người chơi chỉnh trong Menu


## Bật / tắt joystick ảo và nhớ lựa chọn (user://settings.json). Tắt thì nhả cần điều khiển ngay để nhân vật không đi tiếp.
func set_joystick_enabled(on: bool) -> void:
	joystick.visible = on
	if not on:
		joystick.reset()
	UserSettings.set_value("joystick", on)
	_refresh_joystick_btn()


func _refresh_joystick_btn() -> void:
	if _btn_joystick != null and joystick != null:
		_btn_joystick.text = "Joystick ảo: " + ("BẬT" if joystick.visible else "TẮT")


func _build_status() -> void:
	var panel := PanelContainer.new()
	_status_panel = panel
	HudLayout.place(panel, "status")
	# bấm vào khung trạng thái = mở / đóng bảng nhân vật (tab Thông tin); các tab khác chọn trong bảng hoặc dùng phím tắt
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.tooltip_text = "Bấm để mở bảng nhân vật (phím C)"
	panel.gui_input.connect(_on_status_input)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)
	_name_label = UIKit.label("", 14, Color(0.85, 0.92, 1.0))
	box.add_child(_name_label)
	_bar_hp = StatBar.new()
	_bar_hp.fill = Color(0.82, 0.2, 0.2)
	box.add_child(_bar_hp)
	_bar_mp = StatBar.new()
	_bar_mp.fill = Color(0.25, 0.45, 0.9)
	box.add_child(_bar_mp)
	_bar_exp = StatBar.new()
	_bar_exp.fill = Color(0.9, 0.75, 0.2)
	_bar_exp.custom_minimum_size = Vector2(120, 10)
	_bar_exp.font_size = 9
	box.add_child(_bar_exp)
	_bar_hunger = StatBar.new()
	_bar_hunger.fill = Color(0.85, 0.5, 0.15)
	_bar_hunger.prefix = "Đói "
	_bar_hunger.custom_minimum_size = Vector2(120, 10)
	_bar_hunger.font_size = 9
	box.add_child(_bar_hunger)
	_spare_label = UIKit.label("", 11, UIKit.COL_GOLD)
	_spare_label.visible = false
	box.add_child(_spare_label)
	_pet_label = UIKit.label("", 11, Color(0.8, 0.9, 1.0))
	_pet_label.visible = false
	box.add_child(_pet_label)
	root.add_child(panel)
	_buff_bar = BuffBar.new()
	root.add_child(_buff_bar)


func _on_status_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_toggle_char_tab(CharacterPanel.Tab.INFO)


func _build_target() -> void:
	_target_box = PanelContainer.new()
	HudLayout.place(_target_box, "target")
	_target_shown = HudLayout.shown("target")
	_target_dodges_boss = HudLayout.anchor_of("target").y <= 0.5
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_target_box.add_child(box)
	_target_name = UIKit.label("", 13, Color(1.0, 0.85, 0.85))
	_target_name.custom_minimum_size = Vector2(170, 0)
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_target_name)
	_target_bar = StatBar.new()
	box.add_child(_target_bar)
	_target_box.visible = false
	root.add_child(_target_box)


func _build_boss_bar() -> void:
	_boss_box = PanelContainer.new()
	HudLayout.place(_boss_box, "boss")
	_boss_shown = HudLayout.shown("boss")
	_boss_box.add_theme_stylebox_override("panel", UIKit.box(Color(0.12, 0.04, 0.04, 0.88), Color(0.95, 0.35, 0.2), 6, 2, 8))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_boss_box.add_child(box)
	_boss_name = UIKit.label("", 15, Color(1.0, 0.55, 0.35))
	_boss_name.custom_minimum_size = Vector2(290, 0)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_boss_name)
	_boss_bar = StatBar.new()
	_boss_bar.fill = Color(0.9, 0.15, 0.12)
	_boss_bar.custom_minimum_size = Vector2(290, 18)
	box.add_child(_boss_bar)
	_boss_cast = UIKit.label(" ", 12, Color(1.0, 0.85, 0.4))
	_boss_cast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_boss_cast)
	_boss_box.visible = false
	root.add_child(_boss_box)


func _build_top_right() -> void:
	# Nút Menu (và GM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_END
	var b_menu := UIKit.button("Menu", Vector2(60, 36))
	b_menu.pressed.connect(func() -> void: _toggle_panel(menu_panel))
	if GM.enabled():
		var b_gm := UIKit.button("GM", Vector2(46, 36))
		b_gm.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
		b_gm.pressed.connect(func() -> void: _toggle_panel(gm_panel))
		row.add_child(b_gm)
	row.add_child(b_menu)
	HudLayout.place(row, "menu")
	root.add_child(row)

	# Vàng và Gem
	var cur := VBoxContainer.new()
	cur.add_theme_constant_override("separation", 6)
	HudLayout.place(cur, "currency")
	cur.visible = HudLayout.shown("currency")
	root.add_child(cur)
	_gold_label = UIKit.label("", 15, UIKit.COL_GOLD)
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cur.add_child(_gold_label)
	_gem_label = UIKit.label("", 15, Forge.GEM_COLOR)
	_gem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cur.add_child(_gem_label)

	# Tên map, dòng AUTO, Boss ngẫu nhiên, chế độ thử của GM
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	HudLayout.place(info, "mapinfo")
	info.visible = HudLayout.shown("mapinfo")
	root.add_child(info)
	_map_label = UIKit.label("", 13, Color(0.8, 0.9, 1.0))
	_map_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(_map_label)
	_auto_label = UIKit.label("", 12, Color(0.55, 1.0, 0.6))
	_auto_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_auto_label.visible = false
	info.add_child(_auto_label)
	_roam_label = UIKit.label("", 12, Color(1.0, 0.5, 0.4))
	_roam_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_roam_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roam_label.custom_minimum_size = Vector2(260, 0)
	_roam_label.visible = false
	info.add_child(_roam_label)
	_cheat_label = UIKit.label("", 12, Color(1.0, 0.45, 0.4))
	_cheat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cheat_label.custom_minimum_size = Vector2(240, 0)
	_cheat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cheat_label.visible = false
	info.add_child(_cheat_label)


func _build_action_buttons() -> void:
	# nút đánh thường (to) ở góc dưới bên phải
	_btn_attack = ActionButton.new(84.0)
	_btn_attack.label_text = "ĐÁNH"
	_btn_attack.color = Color(0.85, 0.3, 0.25)
	_btn_attack.pressed.connect(func() -> void:
		if Game.player != null:
			Game.player.attack_held = true
			Game.player.try_attack_once())
	_btn_attack.released.connect(func() -> void:
		if Game.player != null:
			Game.player.attack_held = false)
	HudLayout.place(_btn_attack, "attack")
	_btn_attack.visible = HudLayout.shown("attack")
	root.add_child(_btn_attack)

	# 5 kỹ năng xếp hình cung quanh nút đánh (phím 1-5)
	for i in 5:
		var b := ActionButton.new(56.0)
		b.color = Color(0.3, 0.45, 0.8)
		b.pressed.connect(func() -> void:
			if Game.player != null:
				Game.player.use_skill(i))
		HudLayout.place(b, "skill%d" % (i + 1))
		root.add_child(b)
		_skill_btns.append(b)
		_skill_shown.append(HudLayout.shown("skill%d" % (i + 1)))

	# bình thuốc nhanh
	_btn_potion_hp = ActionButton.new(46.0)
	_btn_potion_hp.label_text = "HP"
	_btn_potion_hp.color = Color(0.85, 0.25, 0.25)
	_btn_potion_hp.pressed.connect(func() -> void:
		if Game.player != null:
			Game.player.use_potion("hp"))
	HudLayout.place(_btn_potion_hp, "potion_hp")
	_btn_potion_hp.visible = HudLayout.shown("potion_hp")
	root.add_child(_btn_potion_hp)
	_btn_potion_mp = ActionButton.new(46.0)
	_btn_potion_mp.label_text = "MP"
	_btn_potion_mp.color = Color(0.25, 0.4, 0.9)
	_btn_potion_mp.pressed.connect(func() -> void:
		if Game.player != null:
			Game.player.use_potion("mp"))
	HudLayout.place(_btn_potion_mp, "potion_mp")
	_btn_potion_mp.visible = HudLayout.shown("potion_mp")
	root.add_child(_btn_potion_mp)

	# kỹ năng di chuyển (Shift): lướt / dịch chuyển / nước rút tuỳ lớp, nằm giữa bình thuốc và nút đánh
	_btn_dash = ActionButton.new(46.0)
	_btn_dash.label_text = "LƯỚT"
	_btn_dash.color = Color(0.9, 0.6, 0.3)
	_btn_dash.pressed.connect(func() -> void:
		if Game.player != null:
			Game.player.use_movement())
	HudLayout.place(_btn_dash, "dash")
	_dash_shown = HudLayout.shown("dash")
	root.add_child(_btn_dash)


func _build_log() -> void:
	message_log = MessageLog.new()
	HudLayout.place(message_log, "log")
	message_log.visible = HudLayout.shown("log")
	root.add_child(message_log)


func _build_panels() -> void:
	char_panel = CharacterPanel.new()
	shop_panel = ShopPanel.new()
	enhance_panel = EnhancePanel.new()
	socket_panel = SocketPanel.new()
	wing_panel = WingPanel.new()
	teleport_panel = TeleportPanel.new()
	storage_panel = StoragePanel.new()
	var placed: Dictionary = {"character": char_panel, "shop": shop_panel, "enhance": enhance_panel, "socket": socket_panel,
			"wing": wing_panel, "teleport": teleport_panel, "storage": storage_panel}
	for panel_id in placed.keys():  # vị trí và tỉ lệ từng bảng theo UiLayout (mặc định: giữa màn hình)
		var p: Control = placed[panel_id]
		UiLayout.place_panel(p, str(panel_id))
		root.add_child(p)
	if GM.enabled():
		gm_panel = GMPanel.new()
		_center(gm_panel)
		root.add_child(gm_panel)

	dialogue_panel = DialoguePanel.new()
	UiLayout.place_panel(dialogue_panel, "dialogue")  # mặc định: giữa, cách mép dưới 24px
	dialogue_panel.shop_requested.connect(_on_shop_requested)
	dialogue_panel.service_requested.connect(_on_service_requested)
	root.add_child(dialogue_panel)

	_build_menu()

	_build_announce()
	boss_scene = BossScene.new()
	root.add_child(boss_scene)
	chest_anim = ChestAnim.new()  # thêm cuối cùng để nằm trên mọi bảng khác
	root.add_child(chest_anim)


const MENU_TABS := ["Chung", "Auto"]


## Menu (Esc): tab "Chung" (cưỡi thú, triệu hồi thú cưng, joystick, lưu game, thoát) và tab "Auto" (AutoTab).
func _build_menu() -> void:
	menu_panel = PanelContainer.new()
	UiLayout.place_panel(menu_panel, "menu")
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(AutoTab.SIZE.x, 0)
	box.add_theme_constant_override("separation", 8)
	box.add_child(UIKit.label("Menu", 16, UIKit.COL_GOLD))

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	for i in MENU_TABS.size():
		var tb := UIKit.button(str(MENU_TABS[i]), Vector2(0, 34))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.toggle_mode = true
		tb.button_group = group
		var active_style := UIKit.active_box(Color(0.30, 0.38, 0.62), UIKit.COL_GOLD, 6, 2, 8)
		tb.add_theme_stylebox_override("pressed", active_style)
		tb.add_theme_stylebox_override("hover_pressed", active_style)
		tb.pressed.connect(_select_menu_tab.bind(i))
		bar.add_child(tb)
		_menu_tab_btns.append(tb)
	box.add_child(bar)

	# --- tab Chung
	_menu_general = VBoxContainer.new()
	_menu_general.custom_minimum_size = AutoTab.SIZE
	_menu_general.add_theme_constant_override("separation", 8)
	_btn_menu_mount = UIKit.button("", Vector2(0, 38))
	_btn_menu_mount.pressed.connect(func() -> void:
		var pl := Game.player as Player
		if pl != null:
			pl.toggle_mount()
		menu_panel.hide())
	_menu_general.add_child(_btn_menu_mount)
	_btn_menu_pet = UIKit.button("", Vector2(0, 38))
	_btn_menu_pet.pressed.connect(func() -> void:
		if Game.pd != null:
			Game.pd.toggle_pet()
		menu_panel.hide())
	_menu_general.add_child(_btn_menu_pet)
	_btn_leave_dungeon = UIKit.button("Rời phó bản", Vector2(0, 38))
	_btn_leave_dungeon.pressed.connect(_on_leave_dungeon)
	_btn_leave_dungeon.visible = false
	_menu_general.add_child(_btn_leave_dungeon)
	_btn_joystick = UIKit.button("", Vector2(0, 38))
	_btn_joystick.pressed.connect(func() -> void: set_joystick_enabled(not joystick.visible))  # không đóng Menu để thấy ngay kết quả
	_refresh_joystick_btn()
	_menu_general.add_child(_btn_joystick)
	var b_save := UIKit.button("Lưu game", Vector2(0, 38))
	b_save.pressed.connect(func() -> void:
		Game.save_game()
		Game.msg("Đã lưu game.", Color(0.6, 1.0, 0.6))
		menu_panel.hide())
	_menu_general.add_child(b_save)
	var b_title := UIKit.button("Về màn hình chính", Vector2(0, 38))
	b_title.pressed.connect(func() -> void:
		menu_panel.hide()
		Game.save_game()
		Game.request_title.emit())
	_menu_general.add_child(b_title)
	box.add_child(_menu_general)

	# --- tab Auto
	_auto_tab = AutoTab.new()
	box.add_child(_auto_tab)

	var b_back := UIKit.button("Tiếp tục chơi", Vector2(0, 38))
	b_back.pressed.connect(func() -> void: menu_panel.hide())
	box.add_child(b_back)
	menu_panel.add_child(box)
	menu_panel.hide()
	menu_panel.visibility_changed.connect(func() -> void:
		if menu_panel.visible:
			_select_menu_tab(_menu_tab))
	root.add_child(menu_panel)
	_select_menu_tab(0)


func _select_menu_tab(i: int) -> void:
	_menu_tab = clampi(i, 0, MENU_TABS.size() - 1)
	for k in _menu_tab_btns.size():
		(_menu_tab_btns[k] as Button).set_pressed_no_signal(k == _menu_tab)
	_menu_general.visible = _menu_tab == 0
	_auto_tab.visible = _menu_tab == 1
	if _menu_tab == 1:
		_auto_tab.refresh()


## Phím T: bật / tắt Auto đánh.
func _toggle_auto_attack() -> void:
	var on := not AutoPlay.flag("attack")
	AutoPlay.set_flag("attack", on)
	Game.msg("Auto đánh: " + ("BẬT" if on else "TẮT"), Color(0.6, 1.0, 0.6) if on else Color(0.8, 0.85, 0.9))
	if _auto_tab != null and _auto_tab.visible:
		_auto_tab.refresh()


func _center(c: Control) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH


# ------------------------------------------------------------------ điều khiển bảng
func _all_panels() -> Array:
	var list: Array = [char_panel, shop_panel, enhance_panel, socket_panel, wing_panel, teleport_panel, storage_panel, dialogue_panel, menu_panel]
	if gm_panel != null:
		list.append(gm_panel)
	if chest_anim != null:
		list.append(chest_anim)
	if boss_scene != null:
		list.append(boss_scene)
	return list


func close_all_panels() -> void:
	for p in _all_panels():
		if p == boss_scene:
			continue  # cảnh Boss tự đóng khi phát xong (hoặc người chơi bỏ qua), không bảng nào được đóng ngang giữa chừng
		if p.visible:
			if p == dialogue_panel:
				dialogue_panel.close()
			else:
				p.hide()


func _toggle_panel(p: Control) -> void:
	var was_open := p.visible
	close_all_panels()
	if was_open:
		return
	p.show()


## Mở bảng nhân vật ở tab chỉ định; bấm lại đúng tab đang mở thì đóng bảng.
func _toggle_char_tab(tab: int) -> void:
	var same := char_panel.visible and char_panel.current_tab == tab
	close_all_panels()
	if not same:
		char_panel.open(tab)


func open_dialogue(npc: NPC) -> void:
	close_all_panels()
	dialogue_panel.start(npc)


## Đá dịch chuyển: không qua hội thoại, mở thẳng bảng chọn khu vực (World.talk_to_npc đã ghi nhớ đá).
func open_teleport(npc: NPC) -> void:
	var why := Teleports.blocker()
	if why != "":
		Game.msg(why, Color(1.0, 0.6, 0.5))
		return
	close_all_panels()
	teleport_panel.open(npc)


## Rương đồ: không qua hội thoại, mở thẳng bảng Kho đồ.
func open_storage(npc: NPC) -> void:
	close_all_panels()
	storage_panel.open(npc)


func _on_shop_requested(npc: NPC) -> void:
	dialogue_panel.hide()
	shop_panel.open(npc)


func _on_service_requested(npc: NPC, kind: String) -> void:
	dialogue_panel.hide()
	match kind:
		"enhance":
			enhance_panel.open(npc)
		"socket":
			socket_panel.open(npc)
		"wings":
			wing_panel.open(npc)
		"storage":
			storage_panel.open(npc)


func _unhandled_input(event: InputEvent) -> void:
	if Game.story_active:
		return  # đang phát cảnh cốt truyện: khoá mọi phím tắt giao diện
	if event.is_action_pressed("toggle_character"):
		_toggle_char_tab(CharacterPanel.Tab.INFO)
	elif event.is_action_pressed("toggle_inventory"):
		_toggle_char_tab(CharacterPanel.Tab.BAG)
	elif event.is_action_pressed("toggle_skills"):
		_toggle_char_tab(CharacterPanel.Tab.SKILLS)
	elif event.is_action_pressed("toggle_pets"):
		_toggle_char_tab(CharacterPanel.Tab.PETS)
	elif event.is_action_pressed("toggle_quests"):
		_toggle_char_tab(CharacterPanel.Tab.QUESTS)
	elif event.is_action_pressed("toggle_gm") and gm_panel != null:
		_toggle_panel(gm_panel)
	elif event.is_action_pressed("auto_toggle"):
		_toggle_auto_attack()
	elif event.is_action_pressed("cancel"):
		if Game.ui_blocking:
			close_all_panels()
		else:
			_toggle_panel(menu_panel)


# ------------------------------------------------------------------ cập nhật mỗi khung hình
func _on_leave_dungeon() -> void:
	var df: Variant = Game.world.get("defense") if Game.world != null else null
	if df == null:
		return
	var mode := df as DefenseMode
	if mode.is_over() or _leave_dungeon_armed > 0.0:
		menu_panel.hide()
		mode.leave()
		return
	_leave_dungeon_armed = 3.0
	_btn_leave_dungeon.text = "Bấm lại để rời (mất lượt)!"


## Tạo / cập nhật / gỡ bảng phó bản theo World hiện tại.
func _update_defense(delta: float) -> void:
	var df: Variant = Game.world.get("defense") if Game.world != null else null
	if df == null:
		if _defense_hud != null:
			_defense_hud.queue_free()
			_defense_hud = null
		_btn_leave_dungeon.visible = false
		return
	var mode := df as DefenseMode
	if _defense_hud == null or _defense_hud.mode != mode:
		if _defense_hud != null:
			_defense_hud.queue_free()
		_defense_hud = DefenseHUD.new()
		root.add_child(_defense_hud)
		_defense_hud.set_mode(mode)
	_btn_leave_dungeon.visible = true
	if _leave_dungeon_armed > 0.0:
		_leave_dungeon_armed -= delta
		if _leave_dungeon_armed <= 0.0:
			_btn_leave_dungeon.text = "Rời phó bản"


func _process(_delta: float) -> void:
	var pd := Game.pd
	if pd == null:
		return
	Game.ui_blocking = false
	for p in _all_panels():
		if p.visible:
			Game.ui_blocking = true
	var player := Game.player
	if player != null and is_instance_valid(player):
		player.joystick = joystick.value if joystick.visible and not Game.story_active else Vector2.ZERO
		if Game.story_active:
			player.attack_held = false
			player.auto_chase = false
			player.move_target = null

	_name_label.text = "%s  -  %s  Lv.%d" % [pd.player_name, pd.class_def().get("name", ""), pd.level]
	_bar_hp.set_values(pd.hp, pd.max_hp())
	_bar_mp.set_values(pd.mp, pd.max_mp())
	_bar_exp.set_values(pd.xp, maxi(1, pd.exp_to_next()))
	_update_hunger_and_buffs(pd)
	_gold_label.text = "Vàng: %d" % pd.gold
	_gem_label.text = "Gem: %d" % pd.gems

	_update_defense(_delta)
	var boss := _find_engaged_boss(player)
	_update_boss(boss)
	_update_target(player, boss)
	_update_skill_buttons(player, pd)
	_btn_potion_hp.sub_text = "x%d" % _count_potions("hp")
	_btn_potion_mp.sub_text = "x%d" % _count_potions("mp")
	_btn_potion_hp.set_cooldown(pd.potion_cd_ratio("hp"))
	_btn_potion_mp.set_cooldown(pd.potion_cd_ratio("mp"))
	_btn_potion_hp.cooldown_text = _cd_text(pd.potion_wait("hp"))
	_btn_potion_mp.cooldown_text = _cd_text(pd.potion_wait("mp"))
	_btn_potion_hp.queue_redraw()
	_btn_potion_mp.queue_redraw()
	_update_companion_ui(pd)
	_update_dash_button(player, pd)
	var spare := pd.attr_points + pd.skill_points
	var spare_parts: Array = []
	if pd.attr_points > 0:
		spare_parts.append("%d điểm chỉ số" % pd.attr_points)
	if pd.skill_points > 0:
		spare_parts.append("%d điểm kỹ năng" % pd.skill_points)
	_spare_label.text = "! Chưa dùng: " + ", ".join(spare_parts) if spare > 0 else ""
	_spare_label.visible = spare > 0
	var auto_txt := AutoPlay.summary_text()
	_auto_label.text = auto_txt
	_auto_label.visible = auto_txt != ""
	_roam_t -= _delta
	if _roam_t <= 0.0:
		_roam_t = 1.0
		var roam_txt := Game.roaming.status_text() if Game.roaming != null else ""
		_roam_label.text = roam_txt
		_roam_label.visible = roam_txt != ""
	var cheats_on := GM.active_text()
	_cheat_label.text = "GM: " + cheats_on
	_cheat_label.visible = cheats_on != ""


## Thanh điểm đói (đỏ khi sắp hết) và danh sách buff vật phẩm còn hiệu lực.
func _update_hunger_and_buffs(pd: PlayerData) -> void:
	_bar_hunger.visible = pd.hunger_enabled()
	if _bar_hunger.visible:
		var low := pd.hunger_now() <= pd.hunger_num("warn_below", 20.0)
		_bar_hunger.fill = Color(0.9, 0.25, 0.2) if low else Color(0.85, 0.5, 0.15)
		_bar_hunger.set_values(pd.hunger_now(), pd.hunger_max())
	_buff_bar.refresh(pd)
	_place_buff_bar()


## Đặt hàng icon buff ngay dưới khung trạng thái (cùng tỉ lệ với khung). Nếu khung nằm sát mép dưới màn hình
## (người chơi đã kéo xuống trong "Thiết kế HUD") thì đặt phía trên khung để không bị cắt.
func _place_buff_bar() -> void:
	if _status_panel == null or _buff_bar == null or not _buff_bar.visible:
		return
	var xf := _status_panel.get_global_transform()
	var s := _status_panel.scale
	_buff_bar.scale = s
	var bar_h := BuffIcon.H * s.y
	var gap := 4.0 * s.y
	var below := xf * Vector2(0.0, _status_panel.size.y)
	var pos := below + Vector2(0.0, gap)
	if pos.y + bar_h > root.get_viewport_rect().size.y:
		pos = xf * Vector2.ZERO - Vector2(0.0, bar_h + gap)
	_buff_bar.global_position = pos


## Nút kỹ năng di chuyển: tên ngắn, MP tốn (hoặc tên phím), vòng hồi chiêu; ẩn nếu lớp không có.
func _update_dash_button(player: Actor, pd: PlayerData) -> void:
	var mv: Dictionary = pd.class_def().get("movement", {})
	_btn_dash.visible = not mv.is_empty() and _dash_shown
	if mv.is_empty() or player == null or not is_instance_valid(player):
		return
	var kind := str(mv.get("kind", "dash"))
	_btn_dash.label_text = str(mv.get("short", "LƯỚT"))
	var cost := int(mv.get("mp", 0))
	_btn_dash.sub_text = "%d MP" % cost if cost > 0 else "Shift"
	_btn_dash.color = Color.from_string(str(mv.get("color", "#e0a060")), Color(0.9, 0.6, 0.3)).darkened(0.1)
	_btn_dash.locked = pd.level < int(mv.get("unlock_level", 1))
	_btn_dash.set_cooldown(player.movement_cooldown_ratio())
	var keys := ShortcutGuide.key_names("dash")
	var key_text := str(keys[0]) if not keys.is_empty() else ""
	_btn_dash.tooltip_text = "%s (%s): %s" % [str(mv.get("name", kind)), key_text, str(mv.get("desc", ""))]
	_btn_dash.queue_redraw()


## Nút cưỡi / thú cưng và dòng thú cưng đang theo.
func _update_companion_ui(pd: PlayerData) -> void:
	if menu_panel != null and menu_panel.visible:
		var has_mount := not pd.mounts.is_empty()
		_btn_menu_mount.disabled = not has_mount
		if not has_mount:
			_btn_menu_mount.text = "Cưỡi thú (chưa có thú cưỡi)"
		elif pd.mounted:
			_btn_menu_mount.text = "Xuống thú cưỡi"
		else:
			_btn_menu_mount.text = "Cưỡi %s  (+%d%% tốc độ)" % [str(Companions.mount_def(pd.active_mount).get("name", "thú cưỡi")), int(Companions.mount_speed_pct(pd.active_mount))]
		var has_pet := not pd.pets.is_empty()
		_btn_menu_pet.disabled = not has_pet
		if not has_pet:
			_btn_menu_pet.text = "Triệu hồi thú cưng (chưa có thú cưng)"
		else:
			_btn_menu_pet.text = "Cất thú cưng" if pd.active_pet != "" else "Triệu hồi thú cưng"
	_pet_label.visible = pd.active_pet != ""
	if pd.active_pet != "":
		var need := Companions.exp_to_next(pd.pet_level(pd.active_pet))
		var pct := "tối đa" if need <= 0 else "EXP %d%%" % int(100.0 * float(pd.pet_exp(pd.active_pet)) / float(need))
		_pet_label.text = "%s Lv.%d  (%s)" % [str(DB.pets.get(pd.active_pet, {}).get("name", "")), pd.pet_level(pd.active_pet), pct]


## Boss đang giao chiến và ở gần người chơi (để hiện thanh máu Boss); không có thì trả về null.
func _find_engaged_boss(player: Actor) -> Monster:
	if player == null or not is_instance_valid(player):
		return null
	for grp in ["bosses", "chieftains"]:  # Thủ lĩnh cũng dùng thanh máu lớn như Boss
		for b in get_tree().get_nodes_in_group(grp):
			var boss := b as Monster
			if boss != null and boss.is_engaged() and boss.global_position.distance_to(player.global_position) <= 700.0:
				return boss
	return null


func _update_boss(boss: Monster) -> void:
	if boss == null:
		_boss_box.visible = false
		return
	_boss_box.visible = _boss_shown
	_boss_name.text = boss.display_name()
	_boss_name.add_theme_color_override("font_color", boss.label_color)
	_boss_bar.fill = boss.bar_color
	_boss_bar.set_values(boss.hp, boss.max_hp)
	var cast := boss.cast_label()
	_boss_cast.text = ("Đang tung: " + cast) if cast != "" else " "


func _update_target(player: Actor, boss: Monster) -> void:
	var t: Variant = null
	if player != null and is_instance_valid(player):
		t = player.get("target")
	# Boss đã có thanh máu riêng nên không hiện lại ở khung mục tiêu; khung mục tiêu nhường chỗ cho thanh Boss.
	if t != null and is_instance_valid(t) and not t.dead and t != boss:
		_target_box.visible = _target_shown
		var dodge: float = 64.0 * _boss_box.scale.y if boss != null and _target_dodges_boss else 0.0  # nhường chỗ thanh Boss
		HudLayout.shift_y(_target_box, dodge)
		_target_name.text = t.display_name()
		_target_name.add_theme_color_override("font_color", t.label_color)
		# Bù nhìn tập luyện: không có thanh máu (bất tử), số liệu đã hiện trên đầu nó.
		var dummy: bool = bool(t.get("is_dummy"))
		_target_bar.visible = not dummy
		if not dummy:
			_target_bar.set_values(t.hp, t.max_hp)
	else:
		_target_box.visible = false


func _update_skill_buttons(player: Actor, pd: PlayerData) -> void:
	for i in _skill_btns.size():
		var b: ActionButton = _skill_btns[i]
		var sid := ""
		if player != null and is_instance_valid(player):
			sid = player.skill_id_at(i)
		var s: Dictionary = DB.skills.get(sid, {})
		if s.is_empty():
			b.visible = false
			continue
		b.visible = bool(_skill_shown[i])
		b.icon_path = str(s.get("icon", ""))
		var words: PackedStringArray = str(s.get("name", "?")).split(" ")
		var initials := ""
		for w in words:
			initials += w.substr(0, 1).to_upper()
		b.label_text = initials.substr(0, 2)
		var need_lv := int(s.get("unlock_level", 1))
		b.locked = pd.level < need_lv or (pd.mp < int(s.get("mp", 0)) and not Game.cheat("inf_mp"))
		b.sub_text = "Lv%d" % need_lv if pd.level < need_lv else ""
		b.set_cooldown(player.skill_cooldown_ratio(sid) if player != null else 0.0)
		b.queue_redraw()


## Chữ đếm ngược trên nút bình: "3.2" khi dưới 10 giây, "12" khi lâu hơn; trống khi không hồi chiêu.
func _cd_text(sec: float) -> String:
	if sec <= 0.0:
		return ""
	return "%.1f" % sec if sec < 10.0 else "%d" % int(ceil(sec))


func _count_potions(kind: String) -> int:
	var total := 0
	for s in Game.pd.inventory:
		if s == null:
			continue
		var d: Dictionary = DB.item(str(s["id"]))
		if str(d.get("type", "")) == "consumable" and float(d.get("effect", {}).get(kind, 0)) > 0.0:
			total += int(s["count"])
	return total
