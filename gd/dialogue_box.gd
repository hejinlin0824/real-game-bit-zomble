extends Control

signal dialogue_finished
signal line_finished

@onready var name_label: Label = $Panel/VBoxContainer/NameLabel
@onready var text_label: RichTextLabel = $Panel/VBoxContainer/TextLabel
@onready var continue_hint: Label = $Panel/VBoxContainer/ContinueHint

var _lines: Array[Dictionary] = []
var _current_index: int = 0
var _is_typing: bool = false
var _full_text: String = ""
var _char_index: int = 0
var _type_timer: Timer = null

const CHAR_DELAY: float = 0.05

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_type_timer = Timer.new()
	_type_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_type_timer.one_shot = false
	_type_timer.wait_time = CHAR_DELAY
	_type_timer.timeout.connect(_type_next_char)
	add_child(_type_timer)

func start_dialogue(lines: Array[Dictionary]) -> void:
	_lines = lines
	_current_index = 0
	show()
	_show_line()

func _show_line() -> void:
	if _current_index >= _lines.size():
		hide()
		dialogue_finished.emit()
		return

	var line_data = _lines[_current_index]
	var speaker = line_data.get("name", "")
	var text = line_data.get("text", "")

	if speaker == "":
		name_label.hide()
	else:
		name_label.show()
		name_label.text = speaker

	_full_text = text
	_char_index = 0
	text_label.text = ""
	_is_typing = true
	continue_hint.hide()
	_type_timer.start()

func _type_next_char() -> void:
	if _char_index >= _full_text.length():
		_type_timer.stop()
		_is_typing = false
		continue_hint.show()
		line_finished.emit()
		return

	text_label.text += _full_text[_char_index]
	_char_index += 1

func skip_typing() -> void:
	if _is_typing:
		_type_timer.stop()
		text_label.text = _full_text
		_is_typing = false
		continue_hint.show()
		line_finished.emit()

func advance() -> void:
	if _is_typing:
		skip_typing()
	else:
		_current_index += 1
		_show_line()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		advance()
		get_viewport().set_input_as_handled()

func is_active() -> bool:
	return visible
