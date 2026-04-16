@tool
extends Node2D

@export var explosion_damage: int = 80
@export var explosion_radius: float = 80.0:
	set(value):
		explosion_radius = value
		if Engine.is_editor_hint():
			_update_shape_radius()

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D

func _update_shape_radius() -> void:
	var node = get_node_or_null("DamageArea/CollisionShape2D")
	if node:
		var shape = node.shape as CircleShape2D
		if shape:
			shape.radius = explosion_radius

func _ready() -> void:
	_update_shape_radius()

	if Engine.is_editor_hint():
		return

	anim_sprite.play("explosion")
	anim_sprite.animation_finished.connect(_on_animation_finished)

	await get_tree().process_frame
	_deal_explosion_damage()

	get_tree().create_timer(2.0).timeout.connect(queue_free)

func _deal_explosion_damage() -> void:
	var root = get_tree().current_scene
	if not root:
		return

	var hit_count: int = 0
	_scan_for_targets(root, hit_count)
	if hit_count > 0:
		print("手雷爆炸命中 ", hit_count, " 个目标")

func _scan_for_targets(node: Node, hit_count: int) -> void:
	if node == self:
		return

	if node.name == "Player":
		for child in node.get_children():
			_scan_for_targets(child, hit_count)
		return

	if node.has_method("take_damage") and node is CharacterBody2D:
		var dead_val = node.get("is_dead")
		if dead_val == false:
			var target_pos = (node as CharacterBody2D).global_position
			var dist = global_position.distance_to(target_pos)
			if dist <= explosion_radius:
				var damage_ratio = 1.0 - (dist / explosion_radius) * 0.7
				damage_ratio = maxf(damage_ratio, 0.3)
				var final_damage = int(explosion_damage * damage_ratio)
				node.take_damage(final_damage)
				hit_count += 1

	for child in node.get_children():
		_scan_for_targets(child, hit_count)

func _on_animation_finished() -> void:
	queue_free()
