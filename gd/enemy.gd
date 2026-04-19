extends CharacterBody2D

# ==========================================
# 参数配置区
# ==========================================
@export var walk_speed: float = 50.0
@export var run_speed: float = 120.0
@export var attack_range: float = 40.0
@export var raycast_offset: float = 15.0  
@export var attack_damage: int = 15 
@export var max_health: int = 200 
@export var morn_sound_range: float = 300.0

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

enum State { IDLE, PATROL, CHASE, ATTACK, DEAD }
var current_state: State = State.PATROL

var is_doing_special_action: bool = false
var player_target: Node2D = null

var combo_step: int = 1
var action_timer: float = 0.0
var patrol_direction: float = 1.0
var current_idle_anim: String = "idle"

var current_health: int 
var is_dead: bool = false 
var hurt_audio_cooldown: float = 0.0
var _morn_connected: bool = false
var jump_attempt_count: int = 0
var max_jump_attempts: int = 2
var blocked_idle_timer: float = 0.0

# ==========================================
# 节点引用区
# ==========================================
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_area: Area2D = $Area2D
@onready var ledge_check: RayCast2D = $LedgeCheck
@onready var hitbox: Area2D = $Hitbox 
@onready var hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D 
@onready var morn_audio: AudioStreamPlayer2D = $MornAudio
@onready var hurt_audio: AudioStreamPlayer2D = $HurtAudio
@onready var died_audio: AudioStreamPlayer2D = $DiedAudio
@onready var health_bar: Control = $HealthBar
@onready var health_fill: ColorRect = $HealthBar/Fill
@onready var health_bar_bg: ColorRect = $HealthBar/Bg

func _ready() -> void:
	current_health = max_health 
	
	detection_area.body_entered.connect(_on_detection_area_body_entered)
	detection_area.body_exited.connect(_on_detection_area_body_exited)
	anim_sprite.animation_finished.connect(_on_animation_finished)
	
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	hitbox_shape.disabled = true 
	health_bar.visible = false
	
	# 像素风格血条：灰色边框背景 + 填充条1px边距
	health_bar_bg.color = Color("#8a8a8a")
	health_fill.offset_left = 1
	health_fill.offset_top = 1
	health_fill.offset_right = -1
	health_fill.offset_bottom = 4.0  # 原值5.0减去1px底部边距
	
	start_patrol()

func _physics_process(delta: float) -> void:
	if current_state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0, walk_speed) 
		if not is_on_floor(): velocity.y += gravity * delta
		move_and_slide()
		return

	if not is_on_floor():
		velocity.y += gravity * delta
	
	if hurt_audio_cooldown > 0:
		hurt_audio_cooldown -= delta

	if not is_doing_special_action:
		match current_state:
			State.IDLE:
				velocity.x = move_toward(velocity.x, 0, walk_speed)
				action_timer -= delta
				if action_timer <= 0:
					start_patrol()
			
			State.PATROL:
				ledge_check.force_raycast_update()
				
				if is_on_wall() or (is_on_floor() and not ledge_check.is_colliding()):
					patrol_direction *= -1.0
					
				velocity.x = patrol_direction * walk_speed
				
				if patrol_direction < 0:
					anim_sprite.flip_h = true
					ledge_check.position.x = -raycast_offset 
					hitbox.scale.x = -1
				elif patrol_direction > 0:
					anim_sprite.flip_h = false
					ledge_check.position.x = raycast_offset  
					hitbox.scale.x = 1
					
				action_timer -= delta
				if action_timer <= 0:
					start_idle()
					
			State.CHASE:
				if player_target:
					if player_target.get("is_dead") == true:
						player_target = null
						combo_step = 1
						start_patrol()
						return 
						
					var distance_to_player = global_position.distance_to(player_target.global_position)
					
					if distance_to_player <= attack_range:
						current_state = State.ATTACK
						velocity.x = 0
						jump_attempt_count = 0
						blocked_idle_timer = 0.0
						attack_player()
					else:
						var direction = sign(player_target.global_position.x - global_position.x)
						
						if direction < 0:
							anim_sprite.flip_h = true
							ledge_check.position.x = -raycast_offset
							hitbox.scale.x = -1
						elif direction > 0:
							anim_sprite.flip_h = false
							ledge_check.position.x = raycast_offset
							hitbox.scale.x = 1
						
						ledge_check.force_raycast_update()
						var is_blocked: bool = false
						
						if is_on_floor() and not ledge_check.is_colliding():
							is_blocked = true
						elif is_on_wall():
							is_blocked = true
						
						if is_blocked:
							velocity.x = 0
							if is_on_floor() and jump_attempt_count < max_jump_attempts:
								velocity.y = -300.0
								jump_attempt_count += 1
							else:
								blocked_idle_timer += delta
								if blocked_idle_timer >= 1.5:
									blocked_idle_timer = 0.0
									jump_attempt_count = 0
									current_state = State.IDLE
									action_timer = randf_range(2.0, 4.0)
									current_idle_anim = "idle"
						else:
							jump_attempt_count = 0
							blocked_idle_timer = 0.0
							velocity.x = direction * run_speed

	update_animation()
	move_and_slide()

# ==========================================
# 敌人受伤与死亡逻辑
# ==========================================
func take_damage(amount: int) -> void:
	if is_dead:
		return
		
	current_health -= amount
	print("敌人受到伤害！扣血：", amount, " 剩余血量：", current_health)
	
	if hurt_audio and hurt_audio_cooldown <= 0:
		hurt_audio.play()
		hurt_audio_cooldown = 1.0
	
	_update_health_bar()
	if current_health <= 0:
		die()
	else:
		velocity.x = 0
		is_doing_special_action = true
		anim_sprite.play("hurt")

func die() -> void:
	is_dead = true
	is_doing_special_action = true
	current_state = State.DEAD
	velocity.x = 0
	
	_release_morn_sound()
	
	if died_audio:
		died_audio.play()
	
	hitbox_shape.set_deferred("disabled", true)
	if $Area2D/CollisionShape2D:
		$Area2D/CollisionShape2D.set_deferred("disabled", true)
		
	anim_sprite.play("dead")
	health_bar.visible = false
	print("敌人死亡！")
	_show_drop_text()
	get_tree().create_timer(2.0).timeout.connect(queue_free)

func _show_drop_text() -> void:
	var drop = Global.roll_drop()
	Global.record_drop_count(drop)
	var player = get_parent().get_node_or_null("Player")
	if not player or player.is_dead:
		return
	match drop["type"]:
		"hp":
			var eff_max = Global.get_effective_max_hp(player.max_health)
			player.current_health = mini(player.current_health + drop["value"], eff_max)
		"ammo":
			player.total_ammo += drop["value"]
		"none":
			pass
		_:
			Global.apply_drop(drop)
	player.update_hud()
	if Global.add_exp(5):
		player.update_hud()
	var label = Label.new()
	label.text = drop["text"]
	label.add_theme_color_override("font_color", drop["color"])
	label.add_theme_font_size_override("font_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.anchor_left = 0.5
	label.anchor_right = 0.5
	label.z_index = 100
	add_child(label)
	label.position = Vector2(0, -35)
	var tween = get_tree().create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.3)
	tween.tween_property(label, "position:y", -45.0, 0.3)
	tween.tween_property(label, "modulate:a", 0.0, 0.8)
	tween.tween_property(label, "position:y", -60.0, 0.8)
	tween.tween_callback(label.queue_free)

# ==========================================
# 血条更新
# ==========================================
func _update_health_bar() -> void:
	var ratio = float(current_health) / float(max_health)
	health_fill.anchor_right = ratio
	health_fill.visible = ratio > 0
	if ratio > 0.5:
		health_fill.color = Color(0.36, 0.579, 0.139, 0.9)
	elif ratio > 0.25:
		health_fill.color = Color(0.9, 0.6, 0.1, 0.9)
	else:
		health_fill.color = Color(0.9, 0.1, 0.1, 1.0)
	health_bar.visible = true

# ==========================================
# 行为控制与信号回调区
# ==========================================
func start_patrol() -> void:
	if player_target and is_instance_valid(player_target) and player_target.get("is_dead") != true:
		current_state = State.CHASE
		jump_attempt_count = 0
		blocked_idle_timer = 0.0
		return
	current_state = State.PATROL
	action_timer = randf_range(2.0, 5.0)
	patrol_direction = [-1.0, 1.0].pick_random()
	ledge_check.position.x = raycast_offset * patrol_direction
	hitbox.scale.x = patrol_direction

func start_idle() -> void:
	current_state = State.IDLE
	action_timer = randf_range(2.0, 4.0)
	current_idle_anim = ["idle", "eating"].pick_random()

func attack_player() -> void:
	is_doing_special_action = true
	var attack_anim_name = "attack" + str(combo_step)
	anim_sprite.play(attack_anim_name)
	
	hitbox_shape.set_deferred("disabled", false)
	
	combo_step += 1
	if combo_step > 3:
		combo_step = 1

func update_animation() -> void:
	if is_doing_special_action or current_state == State.DEAD:
		return
		
	if not is_on_floor():
		anim_sprite.play("jump")
	else:
		match current_state:
			State.IDLE:
				anim_sprite.play(current_idle_anim)
			State.PATROL:
				anim_sprite.play("walk")
			State.CHASE:
				if velocity.x == 0:
					anim_sprite.play("idle")
				else:
					anim_sprite.play("run")

func _on_detection_area_body_entered(body: Node2D) -> void:
	if body.name == "Player" and current_state != State.DEAD:
		player_target = body
		current_state = State.CHASE
		jump_attempt_count = 0
		blocked_idle_timer = 0.0
		_request_morn_sound()

func _on_detection_area_body_exited(body: Node2D) -> void:
	if body == player_target:
		player_target = null
		combo_step = 1 
		start_patrol()
		_release_morn_sound()

# ==========================================
# 丧尸叫声优先级管理
# ==========================================
func _request_morn_sound() -> void:
	if not morn_audio or not player_target:
		return
	if Global.morn_sound_owner == self:
		return
	var dist = global_position.distance_to(player_target.global_position)
	if dist > morn_sound_range:
		return
	if Global.morn_sound_owner == null or not is_instance_valid(Global.morn_sound_owner):
		Global.morn_sound_owner = self
		if not morn_audio.playing:
			morn_audio.play()
		_connect_morn_finished()

func _connect_morn_finished() -> void:
	if not _morn_connected:
		if morn_audio.finished.is_connected(_on_morn_finished):
			morn_audio.finished.disconnect(_on_morn_finished)
		morn_audio.finished.connect(_on_morn_finished, Object.CONNECT_ONE_SHOT)
		_morn_connected = true

func _on_morn_finished() -> void:
	_morn_connected = false
	if Global.morn_sound_owner == self and is_instance_valid(player_target) and not is_dead:
		var dist = global_position.distance_to(player_target.global_position)
		if dist <= morn_sound_range:
			morn_audio.play()
			_connect_morn_finished()
		else:
			Global.morn_sound_owner = null
	else:
		if Global.morn_sound_owner == self:
			Global.morn_sound_owner = null

func _release_morn_sound() -> void:
	if Global.morn_sound_owner == self:
		Global.morn_sound_owner = null
		if morn_audio and morn_audio.playing:
			morn_audio.stop()
	_morn_connected = false

func _on_hitbox_body_entered(body: Node2D) -> void:
	if body.name == "Player" and body.has_method("take_damage"):
		if body.get("is_dead") == false:
			body.take_damage(attack_damage)

func _on_animation_finished() -> void:
	var current_anim = anim_sprite.animation
	
	if current_anim == "dead":
		return
		
	if current_anim in ["attack1", "attack2", "attack3", "hurt"]:
		is_doing_special_action = false
		
		hitbox_shape.set_deferred("disabled", true)
		
		if current_state == State.ATTACK:
			current_state = State.CHASE 
			
	elif current_anim in ["eating", "idle"] and current_state == State.IDLE:
		current_idle_anim = ["idle", "eating"].pick_random()
		anim_sprite.play(current_idle_anim)
