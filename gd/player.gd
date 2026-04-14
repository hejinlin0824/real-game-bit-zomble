extends CharacterBody2D

# ==========================================
# 参数配置区
# ==========================================
@export var speed: float = 200.0          
@export var jump_velocity: float = -400.0 
@export var max_health: int = 100         
@export var invincibility_time: float = 1.0 
@export var gun_damage: int = 25 # 【新增】枪械伤害

var current_health: int
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

var is_doing_special_action: bool = false
var is_dead: bool = false
var is_invincible: bool = false 

# ==========================================
# 节点引用区
# ==========================================
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var muzzle: Marker2D = $Muzzle
@onready var attack_range: Area2D = $shoot # 射击雷达框
@onready var bullet_trail: Line2D = $shoot/BulletTrail # 子弹轨迹线

func _ready() -> void:
	current_health = max_health
	anim_sprite.animation_finished.connect(_on_animation_finished)

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = move_toward(velocity.x, 0, speed) 
		if not is_on_floor():
			velocity.y += gravity * delta
		move_and_slide()
		return

	if not is_on_floor():
		velocity.y += gravity * delta

	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = jump_velocity

	var direction: float = Input.get_axis("ui_left", "ui_right")
	if direction != 0:
		velocity.x = direction * speed
		if direction < 0:
			anim_sprite.flip_h = true
			if muzzle: muzzle.position.x = -abs(muzzle.position.x)
			if attack_range: attack_range.scale.x = -1 # 向左翻转射击区域
		elif direction > 0:
			anim_sprite.flip_h = false
			if muzzle: muzzle.position.x = abs(muzzle.position.x)
			if attack_range: attack_range.scale.x = 1 # 向右恢复射击区域
	else:
		velocity.x = move_toward(velocity.x, 0, speed)

	if not is_doing_special_action:
		if Input.is_action_just_pressed("shoot"): 
			if anim_sprite.sprite_frames.has_animation("shot1"):
				is_doing_special_action = true
				anim_sprite.play("shot1") 
				fire_at_nearest_enemy() # 【新增】触发扫描射击
				
		elif Input.is_action_just_pressed("grenade"): 
			if anim_sprite.sprite_frames.has_animation("grenade"):
				is_doing_special_action = true
				anim_sprite.play("grenade")

	update_animation(direction)
	move_and_slide()

# ==========================================
# 武器射击核心逻辑 (即时扫描型)
# ==========================================
func fire_at_nearest_enemy() -> void:
	if not attack_range:
		return
		
	var bodies_in_range = attack_range.get_overlapping_bodies()
	var nearest_enemy: Node2D = null
	var min_distance: float = INF 
	
	for body in bodies_in_range:
		# 确保有受伤函数，且还没死
		if body.has_method("take_damage") and body.get("is_dead") == false:
			var distance = global_position.distance_to(body.global_position)
			if distance < min_distance:
				min_distance = distance
				nearest_enemy = body
	
	# 显示子弹轨迹
	show_bullet_trail(nearest_enemy)
	
	# 如果找到了最近的敌人，造成伤害
	if nearest_enemy != null:
		nearest_enemy.take_damage(gun_damage)
		print("命中最近的敌人：", nearest_enemy.name, " 距离：", min_distance)

# ==========================================
# 子弹轨迹视觉效果
# ==========================================
func show_bullet_trail(target: Node2D) -> void:
	if not bullet_trail:
		return
	
	# 计算轨迹终点：如果有目标则指向目标，否则用默认长度
	var start_pos = Vector2(14, 7)  # 枪口位置（与Muzzle节点对齐）
	var end_pos: Vector2
	
	if target:
		# 将目标全局坐标转换为 shoot 节点的局部坐标
		end_pos = attack_range.to_local(target.global_position)
		# 限制在合理范围内
		end_pos.y = 7  # 保持水平
	else:
		end_pos = Vector2(184, 7)  # 默认射程终点
	
	bullet_trail.points = PackedVector2Array([start_pos, end_pos])
	bullet_trail.visible = true
	bullet_trail.modulate.a = 1.0
	
	# 用 tween 做快速淡出效果
	var tween = create_tween()
	tween.tween_property(bullet_trail, "modulate:a", 0.0, 0.15)
	tween.tween_callback(func(): bullet_trail.visible = false)

# ==========================================
# 玩家受伤与死亡处理接口
# ==========================================
func take_damage(amount: int) -> void:
	if is_dead or is_invincible: 
		return 
		
	current_health -= amount
	print("玩家受到伤害！扣血：", amount, " 剩余血量：", current_health)
	
	if current_health <= 0:
		die()
	else:
		velocity.x = 0 
		is_doing_special_action = true
		anim_sprite.play("hurt")
		become_invincible()

func become_invincible() -> void:
	is_invincible = true
	var tween = create_tween()
	tween.set_loops(5) 
	tween.tween_property(anim_sprite, "modulate:a", 0.3, 0.1) 
	tween.tween_property(anim_sprite, "modulate:a", 1.0, 0.1) 
	
	get_tree().create_timer(invincibility_time).timeout.connect(func():
		is_invincible = false
		anim_sprite.modulate.a = 1.0 
	)

func die() -> void:
	is_dead = true
	is_doing_special_action = true
	print("玩家阵亡！")
	if anim_sprite.sprite_frames.has_animation("dead"):
		anim_sprite.play("dead")

# ==========================================
# 动画控制与信号回调
# ==========================================
func update_animation(direction: float) -> void:
	if is_doing_special_action:
		return 
		
	if not is_on_floor():
		if anim_sprite.sprite_frames.has_animation("jump"):
			anim_sprite.play("jump")
		elif anim_sprite.sprite_frames.has_animation("walk"):
			anim_sprite.play("walk")
		else:
			anim_sprite.play("idle")
	else:
		if direction != 0:
			if anim_sprite.sprite_frames.has_animation("run"):
				anim_sprite.play("run")
			elif anim_sprite.sprite_frames.has_animation("walk"):
				anim_sprite.play("walk")
		else:
			anim_sprite.play("idle")

func change_skin(new_skin: SpriteFrames) -> void:
	if new_skin == null:
		return
	anim_sprite.sprite_frames = new_skin
	is_doing_special_action = false
	anim_sprite.play("idle")

func _on_animation_finished() -> void:
	var current_anim = anim_sprite.animation
	if current_anim == "dead":
		return
		
	if current_anim in ["shot1", "shot2", "grenade", "attack", "hurt", "recharge"]:
		is_doing_special_action = false
