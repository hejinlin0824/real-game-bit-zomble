extends Control

# 画面设置
@onready var fullscreen_check: CheckBox = $PanelContainer/VBoxContainer/TabContainer/画面/ScrollContainer/VBoxContainer/FullscreenCheck
@onready var vsync_check: CheckBox = $PanelContainer/VBoxContainer/TabContainer/画面/ScrollContainer/VBoxContainer/VSyncCheck
@onready var resolution_option: OptionButton = $PanelContainer/VBoxContainer/TabContainer/画面/ScrollContainer/VBoxContainer/HBoxContainer/ResolutionOption

# 声音设置
@onready var master_slider: HSlider = $PanelContainer/VBoxContainer/TabContainer/声音/ScrollContainer/VBoxContainer/MasterSlider
@onready var master_value: Label = $PanelContainer/VBoxContainer/TabContainer/声音/ScrollContainer/VBoxContainer/MasterHBox/MasterValue
@onready var music_slider: HSlider = $PanelContainer/VBoxContainer/TabContainer/声音/ScrollContainer/VBoxContainer/MusicSlider
@onready var music_value: Label = $PanelContainer/VBoxContainer/TabContainer/声音/ScrollContainer/VBoxContainer/MusicHBox/MusicValue
@onready var sfx_slider: HSlider = $PanelContainer/VBoxContainer/TabContainer/声音/ScrollContainer/VBoxContainer/SFXSlider
@onready var sfx_value: Label = $PanelContainer/VBoxContainer/TabContainer/声音/ScrollContainer/VBoxContainer/SFXHBox/SFXValue

# 按键设置
@onready var key_grid: GridContainer = $PanelContainer/VBoxContainer/TabContainer/按键/ScrollContainer/VBoxContainer/KeyGrid

var _waiting_for_input: bool = false
var _current_action: String = ""
var _current_key_label: Label = null

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

const KEY_ACTIONS: Array[Dictionary] = [
	{"label": "射击", "action": "shoot"},
	{"label": "手雷", "action": "grenade"},
	{"label": "上移", "action": "move_up"},
	{"label": "下移", "action": "move_down"},
	{"label": "左移", "action": "move_left"},
	{"label": "右移", "action": "move_right"},
]

func _ready() -> void:
	_load_settings()
	_build_key_grid()
	hide()

func _load_settings() -> void:
	# 画面
	fullscreen_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	vsync_check.button_pressed = DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED

	var current_res = DisplayServer.window_get_size()
	resolution_option.clear()
	var selected_idx: int = 0
	for i in range(RESOLUTIONS.size()):
		var res = RESOLUTIONS[i]
		resolution_option.add_item("%d x %d" % [res.x, res.y], i)
		if res == Vector2i(current_res.x, current_res.y):
			selected_idx = i
	resolution_option.selected = selected_idx

	# 声音
	var master_vol = _get_bus_volume("Master")
	master_slider.value = master_vol
	master_value.text = "%d%%" % master_vol

	var music_vol = _get_bus_volume("Music")
	music_slider.value = music_vol
	music_value.text = "%d%%" % music_vol

	var sfx_vol = _get_bus_volume("SFX")
	sfx_slider.value = sfx_vol
	sfx_value.text = "%d%%" % sfx_vol

func _get_bus_volume(bus_name: String) -> int:
	var idx = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return 100
	var db = AudioServer.get_bus_volume_db(idx)
	return _db_to_percent(db)

func _set_bus_volume(bus_name: String, percent: int) -> void:
	var idx = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var db = _percent_to_db(percent)
	AudioServer.set_bus_volume_db(idx, db)

func _db_to_percent(db: float) -> int:
	if db <= -30.0:
		return 0
	return clamp(roundi((db + 30.0) / 30.0 * 100.0), 0, 100)

func _percent_to_db(percent: int) -> float:
	if percent <= 0:
		return -80.0
	return (float(percent) / 100.0) * 30.0 - 30.0

func _build_key_grid() -> void:
	for child in key_grid.get_children():
		child.queue_free()

	for action_data in KEY_ACTIONS:
		var action_label = Label.new()
		action_label.text = action_data["label"]
		action_label.add_theme_font_size_override("font_size", 24)
		key_grid.add_child(action_label)

		var key_label = Label.new()
		key_label.text = _get_action_key_name(action_data["action"])
		key_label.add_theme_font_size_override("font_size", 24)
		key_label.name = "KeyLabel_" + action_data["action"]
		key_grid.add_child(key_label)

		var bind_button = Button.new()
		bind_button.text = "绑定"
		bind_button.custom_minimum_size = Vector2(80, 40)
		bind_button.add_theme_font_size_override("font_size", 20)
		bind_button.pressed.connect(_on_bind_button_pressed.bind(action_data["action"], key_label))
		key_grid.add_child(bind_button)

func _get_action_key_name(action: String) -> String:
	var events = InputMap.action_get_events(action)
	if events.is_empty():
		return "未设置"
	var event = events[0]
	if event is InputEventKey:
		return OS.get_keycode_string(event.physical_keycode)
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				return "鼠标左键"
			MOUSE_BUTTON_RIGHT:
				return "鼠标右键"
			MOUSE_BUTTON_MIDDLE:
				return "鼠标中键"
			_:
				return "鼠标%d" % event.button_index
	return "未知"

func _on_bind_button_pressed(action: String, key_label: Label) -> void:
	_waiting_for_input = true
	_current_action = action
	_current_key_label = key_label
	key_label.text = "<按任意键>"

func _input(event: InputEvent) -> void:
	if not _waiting_for_input:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_apply_key_binding(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		_apply_key_binding(event)
		get_viewport().set_input_as_handled()

func _apply_key_binding(event: InputEvent) -> void:
	InputMap.action_erase_events(_current_action)
	InputMap.action_add_event(_current_action, event)
	_current_key_label.text = _get_action_key_name(_current_action)
	_waiting_for_input = false
	_current_action = ""
	_current_key_label = null

# ===== 画面信号 =====
func _on_fullscreen_check_toggled(toggled_on: bool) -> void:
	if toggled_on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _on_vsync_check_toggled(toggled_on: bool) -> void:
	if toggled_on:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

func _on_resolution_option_item_selected(index: int) -> void:
	var res = RESOLUTIONS[index]
	DisplayServer.window_set_size(res)
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_size(res)

# ===== 声音信号 =====
func _on_master_slider_value_changed(value: float) -> void:
	var vol = int(value)
	master_value.text = "%d%%" % vol
	_set_bus_volume("Master", vol)

func _on_music_slider_value_changed(value: float) -> void:
	var vol = int(value)
	music_value.text = "%d%%" % vol
	_set_bus_volume("Music", vol)

func _on_sfx_slider_value_changed(value: float) -> void:
	var vol = int(value)
	sfx_value.text = "%d%%" % vol
	_set_bus_volume("SFX", vol)

# ===== 按钮信号 =====
func _on_back_button_pressed() -> void:
	_waiting_for_input = false
	hide()

func open_settings() -> void:
	_load_settings()
	_build_key_grid()
	show()