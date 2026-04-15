extends Control

@onready var settings_menu: Control = $SettingsMenu

func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scence/story_intro.tscn")

func _on_settings_button_pressed() -> void:
	settings_menu.open_settings()

func _on_quit_button_pressed() -> void:
	get_tree().quit()
