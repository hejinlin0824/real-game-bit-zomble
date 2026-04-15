extends Control

@onready var fade_rect: ColorRect = $FadeRect
@onready var center_label: Label = $CenterLabel
@onready var skip_hint: Label = $SkipHint

var _story_lines: Array[Dictionary] = [
	{"name": "", "text": "2026年，丧尸危机爆发...."},
	{"name": "", "text": "新疆大学327宿舍四个好兄弟本来毕业后都在不同的地方工作..."},
	{"name": "", "text": "突然有一天，何锦琳接到侯沛远的电话..."},
	{"name": "侯沛远", "text": "哥！！岩冰和哈力联系不上了！（电流声）"},
	{"name": "侯沛远", "text": "哥你要藏好！我的城市丧尸病毒爆发，我家楼下全是丧尸！"},
	{"name": "侯沛远", "text": "哥！！我在浣熊市树懒区康庄府！救我！"},
	{"name": "", "text": "嘟...嘟...嘟..."},
	{"name": "何锦琳", "text": "喂！喂！！！可恶！得出发了！"},
	{"name": "", "text": "于是，何锦琳换上了行头，出发前往浣熊市..."},
]

var _current_index: int = 0
var _fading: bool = false
var _can_advance: bool = false

const FADE_DURATION: float = 0.8

func _ready() -> void:
	# 黑底保持不变
	fade_rect.color = Color(0, 0, 0, 1)
	# 文字初始透明
	center_label.modulate.a = 0.0
	center_label.text = ""
	skip_hint.text = "点击任意处跳过"
	
	# 等一小段时间后开始显示第一条
	await get_tree().create_timer(0.5).timeout
	_show_next_line()

func _show_next_line() -> void:
	if _current_index >= _story_lines.size():
		_fade_out_to_game()
		return
	
	var line = _story_lines[_current_index]
	var speaker = line.get("name", "")
	var text = line.get("text", "")
	
	if speaker == "":
		center_label.text = text
	else:
		center_label.text = "%s：%s" % [speaker, text]
	
	_can_advance = false
	_fading = true
	
	# 文字淡入（alpha 0 → 1），黑底不变
	var tween = create_tween()
	tween.tween_property(center_label, "modulate:a", 1.0, FADE_DURATION)
	tween.tween_callback(func():
		_fading = false
		_can_advance = true
	)

func _advance() -> void:
	if _fading or not _can_advance:
		return
	
	_can_advance = false
	_fading = true
	
	# 文字淡出（alpha 1 → 0），黑底不变
	var tween = create_tween()
	tween.tween_property(center_label, "modulate:a", 0.0, FADE_DURATION)
	tween.tween_callback(func():
		_fading = false
		_current_index += 1
		_show_next_line()
	)

func _fade_out_to_game() -> void:
	_fading = true
	_can_advance = false
	# 文字淡出后进入游戏
	var tween = create_tween()
	tween.tween_property(center_label, "modulate:a", 0.0, FADE_DURATION)
	tween.tween_callback(func():
		get_tree().change_scene_to_file("res://scence/world_1.tscn")
	)

func _skip_all() -> void:
	if _fading:
		return
	get_tree().change_scene_to_file("res://scence/world_1.tscn")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _can_advance:
			_advance()
		else:
			_skip_all()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if _can_advance:
			_advance()
		else:
			_skip_all()
		get_viewport().set_input_as_handled()
