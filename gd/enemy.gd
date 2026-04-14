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

# ==========================================
# 节点引用区
# ==========================================
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_area: Area2D = $Area2D
@onready var ledge_check: RayCast2D = $LedgeCheck
@onready var hitbox: Area2D = $Hitbox 
@onready var hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D 

func _ready() -> void:
	current_health = max_health 
	
	detection_area.body_entered.connect(_on_detection_area_body_entered)
	detection_area.body_exited.connect(_on_detection_area_body_exited)
	anim_sprite.animation_finished.connect(_on_animation_finished)
	
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	hitbox_shape.disabled = true 
	
	start_patrol()

func _physics_process(delta: float) -> void:
	if current_state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0, walk_speed) 
		if not is_on_floor(): velocity.y += gravity * delta
		move_and_slide()
		return

	if not is_on_floor():
		velocity.y += gravity * delta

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
						
					var distance_to_player = abs(player_target.global_position.x - global_position.x)
					
					if distance_to_player <= attack_range:
						current_state = State.ATTACK
						velocity.x = 0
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
						
						if is_on_floor() and not ledge_check.is_colliding():
							velocity.x = 0 
						elif is_on_wall():
							velocity.x = 0 
						else:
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
	
	hitbox_shape.set_deferred("disabled", true)
	if $Area2D/CollisionShape2D:
		$Area2D/CollisionShape2D.set_deferred("disabled", true)
		
	anim_sprite.play("dead")
	print("敌人死亡！")

# ==========================================
# 行为控制与信号回调区
# ==========================================
func start_patrol() -> void:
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

func _on_detection_area_body_exited(body: Node2D) -> void:
	if body == player_target:
		player_target = null
		combo_step = 1 
		start_patrol()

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
