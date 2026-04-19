extends Area2D

@export var next_level_path: String = "res://scence/world_1.tscn"
@export var fade_duration: float = 1.0

var _is_transitioning: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _is_transitioning:
		return
	if not body.has_method("take_damage"):
		return
	if body.get("is_dead") == true:
		return
	_start_level_transition()

func _start_level_transition() -> void:
	_is_transitioning = true
	Global.add_exp(30)
	var player = get_parent().get_node_or_null("Player")
	if player and player.has_method("take_damage"):
		player.update_hud()
		Global.save_player_runtime_data(
			player.current_mag_ammo,
			player.total_ammo,
			player.current_health
		)
	var canvas_layer = CanvasLayer.new()
	canvas_layer.layer = 200
	get_tree().current_scene.add_child(canvas_layer)
	var color_rect = ColorRect.new()
	color_rect.color = Color.BLACK
	color_rect.anchor_left = 0
	color_rect.anchor_top = 0
	color_rect.anchor_right = 1
	color_rect.anchor_bottom = 1
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	color_rect.modulate.a = 0.0
	canvas_layer.add_child(color_rect)
	var tween = create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, fade_duration)
	tween.tween_callback(_change_level.bind(canvas_layer))

func _change_level(canvas_layer: CanvasLayer) -> void:
	get_tree().change_scene_to_file(next_level_path)
	if is_instance_valid(canvas_layer):
		canvas_layer.queue_free()
