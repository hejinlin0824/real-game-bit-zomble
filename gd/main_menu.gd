extends Control

@onready var settings_menu: Control = $SettingsMenu
@onready var continue_button: Button = $CenterContainer/VBoxContainer/ContinueButton

func _ready() -> void:
	if Global.has_save_data():
		continue_button.visible = true

func _on_continue_button_pressed() -> void:
	var save_data = Global.load_game()
	var level = save_data.get("level", "")
	match level:
		"world_1":
			get_tree().change_scene_to_file("res://scence/world_1.scn")
		_:
			get_tree().change_scene_to_file("res://scence/story_intro.tscn")

func _on_start_button_pressed() -> void:
	Global.delete_save()
	Global.reset_new_game()
	get_tree().change_scene_to_file("res://scence/story_intro.tscn")

func _on_settings_button_pressed() -> void:
	settings_menu.open_settings()

func _on_quit_button_pressed() -> void:
	get_tree().quit()
