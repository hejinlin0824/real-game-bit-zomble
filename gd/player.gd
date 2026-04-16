extends CharacterBody2D

@export var speed: float = 200.0
@export var jump_velocity: float = -400.0
@export var max_health: int = 100
@export var invincibility_time: float = 1.0
@export var gun_damage: int = 25
@export var auto_fire_speed: float = 8.0
@export var grenade_damage: int = 80
@export var grenade_throw_distance: float = 200.0
@export var grenade_explosion_radius: float = 80.0
@export var magazine_size: int = 30
@export var max_total_ammo: int = 300

var current_health: int
var current_mag_ammo: int
var total_ammo: int
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

var is_doing_special_action: bool = false
var is_dead: bool = false
var is_invincible: bool = false
var is_continuous_fire: bool = false
var is_reloading: bool = false
var last_shot_anim: String = ""

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var muzzle: Marker2D = $Muzzle
@onready var attack_range: Area2D = $shoot
@onready var bullet_trail: Line2D = $shoot/BulletTrail
@onready var bullet_trail_auto: Line2D = $shoot/BulletTrailAuto
@onready var gun_audio: AudioStreamPlayer2D = $GunAudio
@onready var health_bar: ProgressBar = $HUD/PanelContainer/VBoxContainer/HealthBar
@onready var ammo_label: Label = $HUD/PanelContainer/VBoxContainer/AmmoLabel
@onready var stats_label: RichTextLabel = $HUD/StatsLabel
var trail_auto_tween: Tween
var grenade_explosion_scene: PackedScene = preload("res://scence/grenade_explosion.tscn")

func _ready() -> void:
	var effective_max_hp = Global.get_effective_max_hp(max_health)
	current_health = effective_max_hp
	current_mag_ammo = magazine_size
	total_ammo = Global.get_effective_max_ammo(max_total_ammo)
	if Global.is_transitioning_from_level:
		var data = Global.consume_runtime_data()
		if data.get("hp", -1) >= 0:
			current_health = mini(data["hp"], effective_max_hp)
		if data.get("mag", -1) >= 0:
			current_mag_ammo = data["mag"]
		if data.get("total", -1) >= 0:
			total_ammo = data["total"]
	anim_sprite.animation_finished.connect(_on_animation_finished)
	if bullet_trail:
		bullet_trail.visible = false
	if bullet_trail_auto:
		bullet_trail_auto.visible = false
	update_hud()

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = move_toward(velocity.x, 0, speed)
		if not is_on_floor():
			velocity.y += gravity * delta
		move_and_slide()
		return

	if not is_on_floor():
		velocity.y += gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	if not Input.is_action_pressed("shoot"):
		is_continuous_fire = false

	if Input.is_action_just_pressed("reload") and not is_reloading and not is_doing_special_action:
		if current_mag_ammo < magazine_size and total_ammo > 0:
			start_reload()

	if not is_doing_special_action:
		if Input.is_action_just_pressed("shoot"):
			if is_reloading:
				pass
			elif current_mag_ammo <= 0:
				if total_ammo > 0:
					start_reload()
			elif anim_sprite.sprite_frames.has_animation("shot1"):
				is_doing_special_action = true
				is_continuous_fire = true
				last_shot_anim = "shot1"
				velocity.x = 0
				anim_sprite.speed_scale = 1.0
				anim_sprite.play("shot1")
				fire_at_nearest_enemy()
		elif Input.is_action_just_pressed("grenade"):
			if not is_reloading and anim_sprite.sprite_frames.has_animation("grenade"):
				is_doing_special_action = true
				velocity.x = 0
				anim_sprite.play("grenade")

	var direction: float = 0.0
	if is_doing_special_action:
		velocity.x = move_toward(velocity.x, 0, speed)
	else:
		direction = Input.get_axis("move_left", "move_right")
		if direction != 0:
			velocity.x = direction * speed
			if direction < 0:
				anim_sprite.flip_h = true
				if muzzle: muzzle.position.x = -abs(muzzle.position.x)
				if attack_range: attack_range.scale.x = -1
			elif direction > 0:
				anim_sprite.flip_h = false
				if muzzle: muzzle.position.x = abs(muzzle.position.x)
				if attack_range: attack_range.scale.x = 1
		else:
			velocity.x = move_toward(velocity.x, 0, speed)

	update_animation(direction)
	move_and_slide()

func start_reload() -> void:
	if is_reloading or is_dead:
		return
	if current_mag_ammo >= magazine_size:
		return
	if total_ammo <= 0:
		return
	is_reloading = true
	is_doing_special_action = true
	is_continuous_fire = false
	anim_sprite.speed_scale = 1.0
	if anim_sprite.sprite_frames.has_animation("reload"):
		anim_sprite.play("reload")
	else:
		_finish_reload()

func _finish_reload() -> void:
	var needed = magazine_size - current_mag_ammo
	var to_add = mini(needed, total_ammo)
	current_mag_ammo += to_add
	total_ammo -= to_add
	is_reloading = false
	is_doing_special_action = false
	update_hud()

func fire_at_nearest_enemy(is_auto: bool = false) -> void:
	if not attack_range:
		return
	current_mag_ammo -= 1
	update_hud()
	var bodies_in_range = attack_range.get_overlapping_bodies()
	var nearest_enemy: Node2D = null
	var min_distance: float = INF
	for body in bodies_in_range:
		if body.has_method("take_damage") and body.get("is_dead") == false:
			var distance = global_position.distance_to(body.global_position)
			if distance < min_distance:
				min_distance = distance
				nearest_enemy = body
	if gun_audio:
		gun_audio.play()
	if is_auto:
		show_bullet_trail_auto(nearest_enemy)
	else:
		show_bullet_trail(nearest_enemy)
	if nearest_enemy != null:
		var effective_damage = Global.get_effective_damage(gun_damage)
		nearest_enemy.take_damage(effective_damage)
		var heal = Global.calc_lifesteal(effective_damage)
		if heal > 0 and not is_dead:
			current_health = mini(current_health + heal, Global.get_effective_max_hp(max_health))
			update_hud()

func show_bullet_trail(target: Node2D) -> void:
	if not bullet_trail:
		return
	var start_pos = Vector2(14, 7)
	var end_pos: Vector2
	if target:
		end_pos = attack_range.to_local(target.global_position)
		end_pos.y = 7
	else:
		end_pos = Vector2(184, 7)
	bullet_trail.points = PackedVector2Array([start_pos, end_pos])
	bullet_trail.visible = true
	bullet_trail.modulate.a = 1.0
	var tween = create_tween()
	tween.tween_property(bullet_trail, "modulate:a", 0.0, 0.15)
	tween.tween_callback(func(): bullet_trail.visible = false)

func show_bullet_trail_auto(target: Node2D) -> void:
	if not bullet_trail_auto:
		return
	if trail_auto_tween and trail_auto_tween.is_running():
		trail_auto_tween.kill()
	var start_pos = Vector2(14, 7)
	var end_pos: Vector2
	if target:
		var shoot_local = attack_range.to_local(target.global_position)
		end_pos.x = shoot_local.x - bullet_trail_auto.position.x
		end_pos.y = 7
	else:
		end_pos = Vector2(184, 7)
	bullet_trail_auto.points = PackedVector2Array([start_pos, end_pos])
	bullet_trail_auto.visible = true
	bullet_trail_auto.modulate.a = 1.0
	trail_auto_tween = create_tween()
	trail_auto_tween.tween_property(bullet_trail_auto, "modulate:a", 0.0, 0.1)
	trail_auto_tween.tween_callback(func(): bullet_trail_auto.visible = false)

func update_hud() -> void:
	var effective_max_hp = Global.get_effective_max_hp(max_health)
	if health_bar:
		health_bar.max_value = effective_max_hp
		health_bar.value = current_health
	if ammo_label:
		ammo_label.text = str(current_mag_ammo) + "/" + str(total_ammo)
	if stats_label:
		var s1 = Global.build_tier_suffix("max_hp")
		var s2 = Global.build_tier_suffix("damage")
		var s3 = Global.build_tier_suffix("fire_speed")
		var s4 = Global.build_tier_suffix("lifesteal")
		var s5 = Global.build_tier_suffix("ammo")
		var a1 = "HP上限:" + str(Global.get_effective_max_hp(max_health)) + (" " + s1 if s1 else "")
		var a2 = "伤害:" + str(Global.get_effective_damage(gun_damage)) + (" " + s2 if s2 else "")
		var a3 = "射速:" + str(Global.get_effective_fire_speed(auto_fire_speed)) + (" " + s3 if s3 else "")
		var a4 = "吸血:" + str(Global.bonus_lifesteal) + "%" + (" " + s4 if s4 else "")
		var a5 = "弹容:" + str(Global.get_effective_max_ammo(max_total_ammo)) + (" " + s5 if s5 else "")
		stats_label.text = a1 + "\t" + a2 + "\n" + a3 + "\t" + a4 + "\n" + a5
		stats_label.visible = true

func take_damage(amount: int) -> void:
	if is_dead or is_invincible:
		return
	current_health -= amount
	update_hud()
	if current_health <= 0:
		die()
	else:
		velocity.x = 0
		is_doing_special_action = true
		is_continuous_fire = false
		is_reloading = false
		anim_sprite.speed_scale = 1.0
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
	is_continuous_fire = false
	is_reloading = false
	if anim_sprite.sprite_frames.has_animation("dead"):
		anim_sprite.play("dead")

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

func _spawn_grenade_explosion() -> void:
	var throw_dir: float = 1.0
	if anim_sprite.flip_h:
		throw_dir = -1.0
	var explosion_pos = global_position + Vector2(throw_dir * grenade_throw_distance, 0)
	var explosion = grenade_explosion_scene.instantiate()
	explosion.explosion_damage = grenade_damage
	explosion.explosion_radius = grenade_explosion_radius
	get_parent().add_child(explosion)
	explosion.global_position = explosion_pos

func change_skin(new_skin: SpriteFrames) -> void:
	if new_skin == null:
		return
	anim_sprite.sprite_frames = new_skin
	is_doing_special_action = false
	is_reloading = false
	anim_sprite.play("idle")

func _on_animation_finished() -> void:
	var current_anim = anim_sprite.animation
	if current_anim == "dead":
		return
	if current_anim == "reload":
		_finish_reload()
		return
	if current_anim in ["shot1", "shot2"]:
		if is_continuous_fire:
			if current_mag_ammo <= 0:
				is_continuous_fire = false
				anim_sprite.speed_scale = 1.0
				if total_ammo > 0:
					start_reload()
				else:
					is_doing_special_action = false
				return
			var shot2_default_speed: float = 8.0
			if anim_sprite.sprite_frames.has_animation("shot2"):
				shot2_default_speed = anim_sprite.sprite_frames.get_animation_speed("shot2")
			if shot2_default_speed > 0:
				anim_sprite.speed_scale = Global.get_effective_fire_speed(auto_fire_speed) / shot2_default_speed
			else:
				anim_sprite.speed_scale = 1.0
			anim_sprite.play("shot2")
			fire_at_nearest_enemy(true)
		else:
			anim_sprite.speed_scale = 1.0
			is_doing_special_action = false
			is_continuous_fire = false
			last_shot_anim = ""
			if current_mag_ammo <= 0 and total_ammo > 0:
				start_reload()
		return
	if current_anim == "grenade":
		_spawn_grenade_explosion()
		is_doing_special_action = false
	elif current_anim in ["attack", "hurt"]:
		is_doing_special_action = false
