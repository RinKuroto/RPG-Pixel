extends Node
## Điểm vào của game: màn hình chính -> vào game -> chuyển map (có hiệu ứng tối dần).

var _world: World = null
var _hud: HUD = null
var _title: TitleScreen = null
var _fade: ColorRect = null
var _transitioning: bool = false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.05, 0.06, 0.10))
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 100
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(_fade)

	Game.request_change_map.connect(_on_change_map)
	Game.request_title.connect(_show_title)
	_show_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if Game.pd != null and Game.world != null:
			Game.save_game()


# ------------------------------------------------------------------ màn hình chính
func _show_title() -> void:
	_cleanup_game()
	_fade.color.a = 0.0
	_transitioning = false
	_title = TitleScreen.new()
	add_child(_title)
	_title.new_game_requested.connect(_on_new_game)
	_title.continue_requested.connect(_on_continue)


func _cleanup_game() -> void:
	if _world != null:
		remove_child(_world)
		_world.queue_free()
		_world = null
	if _hud != null:
		remove_child(_hud)
		_hud.queue_free()
		_hud = null
	if _title != null:
		remove_child(_title)
		_title.queue_free()
		_title = null
	Game.world = null
	Game.player = null
	Game.hud = null
	Game.ui_blocking = false
	Game.dying = false
	Engine.time_scale = 1.0  # đề phòng cảnh gục đang làm chậm lúc thoát


func _on_new_game(player_name: String, class_id: String) -> void:
	Game.new_game(player_name, class_id)
	_start_game(false)
	# cảnh mở đầu (cảnh cốt truyện có trigger "new_game"): phát ngay sau khi vào game
	var opening := StoryScenes.opening_id()
	if opening != "" and StoryScenes.scene(opening).size() > 0:
		StoryScenes.try_trigger("new_game", {})


func _on_continue() -> void:
	if Game.load_game():
		_start_game(true)


func _start_game(restore_position: bool) -> void:
	if _title != null:
		remove_child(_title)
		_title.queue_free()
		_title = null
	_hud = HUD.new()
	add_child(_hud)
	var pd := Game.pd
	var restore: Variant = null
	if restore_position and pd.pos != Vector2.ZERO:
		restore = pd.pos
	_load_world(pd.map_id, "default", restore)
	Game.msg("Chào mừng, %s!" % pd.player_name, Color(1.0, 0.9, 0.5))
	Game.msg("WASD / joystick: di chuyển.  Bấm quái hoặc nút ĐÁNH để chiến đấu.", Color(0.8, 0.9, 1.0))


func _load_world(map_id: String, spawn_id: String, restore_pos: Variant = null) -> void:
	if _world != null:
		remove_child(_world)
		_world.queue_free()
	_world = World.new()
	add_child(_world)
	_world.setup(map_id, spawn_id, restore_pos)


# ------------------------------------------------------------------ đổi map
func _on_change_map(map_id: String, spawn_id: String) -> void:
	if _transitioning or _hud == null:
		return
	_transitioning = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.25)
	await tw.finished
	if Game.pd == null or _hud == null:
		_transitioning = false
		return
	_load_world(map_id, spawn_id)
	Game.save_game()
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.3)
	await tw2.finished
	_transitioning = false
	Game.map_loaded.emit(map_id)
