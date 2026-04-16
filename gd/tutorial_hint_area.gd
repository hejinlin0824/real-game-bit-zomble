extends Area2D

@export var hint_text: String = "提示文字"
@export var type_speed: float = 0.05
@export var fade_speed: float = 2.0
@export var display_offset_y: float = -60.0
@export var trigger_direction: int = 1

var _label: Label = null
var _is_showing: bool = false
var _type_timer: float = 0.0
var _current_char_index: int = 0
var _full_text: String = ""
var _fade_alpha: float = 0.0
var _is_fading_out: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_create_label()

func _create_label() -> void:
	_label = Label.new()
	_label.text = ""
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("shadow_offset_x", 2)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	_label.position = Vector2(0, display_offset_y)
	_label.z_index = 100
	_label.visible = false
	add_child(_label)

func _on_body_entered(body: Node2D) -> void:
	if not body.has_method("take_damage"):
		return
	if _is_showing:
		return
	if trigger_direction != 0 and body is CharacterBody2D:
		if trigger_direction == 1 and body.velocity.x < 0:
			return
		if trigger_direction == -1 and body.velocity.x > 0:
			return
	_start_typewriter()

func _on_body_exited(body: Node2D) -> void:
	if not body.has_method("take_damage"):
		return
	_is_fading_out = true

func _start_typewriter() -> void:
	_is_showing = true
	_is_fading_out = false
	_current_char_index = 0
	_full_text = hint_text
	_type_timer = 0.0
	_fade_alpha = 0.0
	_label.text = ""
	_label.visible = true
	_label.modulate.a = 1.0

func _process(delta: float) -> void:
	if not _is_showing or not _label:
		return
	if _is_fading_out:
		_fade_alpha -= fade_speed * delta
		_label.modulate.a = maxf(_fade_alpha, 0.0)
		if _fade_alpha <= 0.0:
			_label.visible = false
			_is_showing = false
			_is_fading_out = false
		return
	if _current_char_index < _full_text.length():
		_type_timer += delta
		while _type_timer >= type_speed and _current_char_index < _full_text.length():
			_type_timer -= type_speed
			_current_char_index += 1
			_label.text = _full_text.substr(0, _current_char_index)
	else:
		_fade_alpha = 1.0
