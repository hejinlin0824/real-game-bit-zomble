extends Node

# 这个变量用来记录玩家选择了哪个皮肤包的路径，默认是比尔
var selected_player_skin_path: String = ""

# 丧尸叫声通道管理（同时只能有一个丧尸发出叫声）
var morn_sound_owner: Node2D = null

# ==========================================
# 玩家跨关卡持久数据（新游戏时重置）
# ==========================================
var player_mag_ammo: int = -1
var player_total_ammo: int = -1
var player_health: int = -1
var is_transitioning_from_level: bool = false

# ==========================================
# 玩家等级系统（跨关卡持久，新游戏重置）
# ==========================================
var player_level: int = 1
var player_exp: int = 0
signal level_up(new_level: int)

func exp_needed(level: int) -> int:
	return level * 100

func current_tier_index() -> int:
	return (player_level - 1) / 10

func add_exp(amount: int) -> bool:
	player_exp += amount
	var leveled: bool = false
	while player_exp >= exp_needed(player_level):
		player_exp -= exp_needed(player_level)
		player_level += 1
		leveled = true
		level_up.emit(player_level)
	return leveled

# ==========================================
# 玩家属性加成系统（累计，跨关卡持久，新游戏重置）
# ==========================================
var bonus_hp: int = 0
var bonus_fire_speed: float = 0.0
var bonus_ammo: int = 0
var bonus_damage: int = 0
var bonus_lifesteal: float = 0.0  # 百分比，如 3.0 表示 3%
var bonus_max_hp: int = 0

var drop_counts: Dictionary = {
	"hp": {"green": 0, "blue": 0, "purple": 0, "gold": 0, "red": 0},
	"fire_speed": {"green": 0, "blue": 0, "purple": 0, "gold": 0, "red": 0},
	"damage": {"green": 0, "blue": 0, "purple": 0, "gold": 0, "red": 0},
	"max_hp": {"green": 0, "blue": 0, "purple": 0, "gold": 0, "red": 0},
	"lifesteal": {"green": 0, "blue": 0, "purple": 0, "gold": 0, "red": 0},
	"ammo": {"green": 0, "blue": 0, "purple": 0, "gold": 0, "red": 0},
}

const TIER_COLORS: Dictionary = {
	"green": "#33cc33",
	"blue": "#4d80ff",
	"purple": "#b34dff",
	"gold": "#ffd900",
	"red": "#ff3333",
}

# ==========================================
# 掉落表定义
# ==========================================
const DROP_TABLE: Array[Dictionary] = [
	# 绿色 (70%)
	{"text": "HP+10", "color": Color(0.2, 0.8, 0.2), "type": "hp", "value": 10, "weight": 20},
	{"text": "无加成", "color": Color(0.2, 0.8, 0.2), "type": "none", "value": 0, "weight": 15},
	{"text": "射速+1", "color": Color(0.2, 0.8, 0.2), "type": "fire_speed", "value": 1, "weight": 12},
	{"text": "子弹+10", "color": Color(0.2, 0.8, 0.2), "type": "ammo", "value": 10, "weight": 12},
	{"text": "伤害+1", "color": Color(0.2, 0.8, 0.2), "type": "damage", "value": 1, "weight": 11},
	# 蓝色 (18%)
	{"text": "HP+15", "color": Color(0.3, 0.5, 1.0), "type": "hp", "value": 15, "weight": 6},
	{"text": "无加成", "color": Color(0.3, 0.5, 1.0), "type": "none", "value": 0, "weight": 4},
	{"text": "射速+3", "color": Color(0.3, 0.5, 1.0), "type": "fire_speed", "value": 3, "weight": 3},
	{"text": "子弹+20", "color": Color(0.3, 0.5, 1.0), "type": "ammo", "value": 20, "weight": 3},
	{"text": "伤害+3", "color": Color(0.3, 0.5, 1.0), "type": "damage", "value": 3, "weight": 2},
	# 紫色 (9%)
	{"text": "HP+20", "color": Color(0.7, 0.3, 1.0), "type": "hp", "value": 20, "weight": 2},
	{"text": "射速+5", "color": Color(0.7, 0.3, 1.0), "type": "fire_speed", "value": 5, "weight": 2},
	{"text": "子弹+30", "color": Color(0.7, 0.3, 1.0), "type": "ammo", "value": 30, "weight": 2},
	{"text": "伤害+8", "color": Color(0.7, 0.3, 1.0), "type": "damage", "value": 8, "weight": 1.5},
	{"text": "吸血+3%", "color": Color(0.7, 0.3, 1.0), "type": "lifesteal", "value": 3.0, "weight": 1.5},
	# 金色 (2.5%)
	{"text": "HP+30", "color": Color(1.0, 0.85, 0.0), "type": "hp", "value": 30, "weight": 0.5},
	{"text": "射速+10", "color": Color(1.0, 0.85, 0.0), "type": "fire_speed", "value": 10, "weight": 0.5},
	{"text": "子弹+40", "color": Color(1.0, 0.85, 0.0), "type": "ammo", "value": 40, "weight": 0.5},
	{"text": "伤害+10", "color": Color(1.0, 0.85, 0.0), "type": "damage", "value": 10, "weight": 0.4},
	{"text": "吸血+10%", "color": Color(1.0, 0.85, 0.0), "type": "lifesteal", "value": 10.0, "weight": 0.3},
	{"text": "HP上限+10", "color": Color(1.0, 0.85, 0.0), "type": "max_hp", "value": 10, "weight": 0.3},
	# 红色 (0.5%)
	{"text": "HP+50", "color": Color(1.0, 0.2, 0.2), "type": "hp", "value": 50, "weight": 0.1},
	{"text": "射速+15", "color": Color(1.0, 0.2, 0.2), "type": "fire_speed", "value": 15, "weight": 0.1},
	{"text": "子弹+80", "color": Color(1.0, 0.2, 0.2), "type": "ammo", "value": 80, "weight": 0.1},
	{"text": "伤害+30", "color": Color(1.0, 0.2, 0.2), "type": "damage", "value": 30, "weight": 0.1},
	{"text": "吸血+25%", "color": Color(1.0, 0.2, 0.2), "type": "lifesteal", "value": 25.0, "weight": 0.05},
	{"text": "HP上限+50", "color": Color(1.0, 0.2, 0.2), "type": "max_hp", "value": 50, "weight": 0.05},
]

## 根据权重随机抽取一个掉落（高阶档位提升高品质爆率）
func roll_drop() -> Dictionary:
	var tier_idx: int = current_tier_index()
	var boost: float = 1.0 + tier_idx * 0.15
	var total_weight: float = 0.0
	for entry in DROP_TABLE:
		var w: float = entry["weight"]
		var c: Color = entry["color"]
		if c.b > 0.3 and c.r > 0.5:
			w *= boost
		elif c.r > 0.8 and c.g > 0.7:
			w *= boost * 1.2
		elif c.r > 0.8 and c.g < 0.3:
			w *= boost * 1.5
		total_weight += w
	var roll: float = randf() * total_weight
	var cumulative: float = 0.0
	for entry in DROP_TABLE:
		var w: float = entry["weight"]
		var c: Color = entry["color"]
		if c.b > 0.3 and c.r > 0.5:
			w *= boost
		elif c.r > 0.8 and c.g > 0.7:
			w *= boost * 1.2
		elif c.r > 0.8 and c.g < 0.3:
			w *= boost * 1.5
		cumulative += w
		if roll <= cumulative:
			return entry
	return DROP_TABLE[0]

## 根据颜色判断品质名称
func color_to_tier(c: Color) -> String:
	if c.g > 0.6 and c.r < 0.5 and c.b < 0.5:
		return "green"
	if c.b > 0.4 and c.r < 0.5 and c.g < 0.6:
		return "blue"
	if c.b > 0.3 and c.r > 0.5:
		return "purple"
	if c.r > 0.8 and c.g > 0.7:
		return "gold"
	if c.r > 0.8 and c.g < 0.3:
		return "red"
	return "green"

## 记录掉落品质次数
func record_drop_count(drop: Dictionary) -> void:
	var drop_type: String = drop["type"]
	if drop_type == "none":
		return
	var tier: String = color_to_tier(drop["color"])
	if drop_type not in drop_counts:
		return
	if tier in drop_counts[drop_type]:
		drop_counts[drop_type][tier] += 1

## 构建某属性的BBCode品质计数后缀
func build_tier_suffix(attr_type: String) -> String:
	if attr_type not in drop_counts:
		return ""
	var counts: Dictionary = drop_counts[attr_type]
	var parts: PackedStringArray = []
	for tier in ["green", "blue", "purple", "gold", "red"]:
		var cnt: int = counts.get(tier, 0)
		if cnt > 0:
			var hex: String = TIER_COLORS[tier]
			parts.append("[color=%s]×%d[/color]" % [hex, cnt])
	return " ".join(parts)

## 应用掉落到玩家属性（hp类型由enemy即时回血处理，不累计）
func apply_drop(drop: Dictionary) -> void:
	match drop["type"]:
		"hp", "ammo", "none":
			return  # HP和弹药由敌人死亡时即时处理，不累计
		"fire_speed":
			bonus_fire_speed += drop["value"]
		"damage":
			bonus_damage += drop["value"]
		"lifesteal":
			bonus_lifesteal += drop["value"]
		"max_hp":
			bonus_max_hp += drop["value"]

## 获取当前实际射速（上限100）
func get_effective_fire_speed(base: float) -> float:
	return minf(base + bonus_fire_speed, 100.0)

## 获取当前实际最大血量
func get_effective_max_hp(base: int) -> int:
	return base + bonus_max_hp

## 获取当前实际伤害
func get_effective_damage(base: int) -> int:
	return base + bonus_damage

## 获取当前实际总弹药上限
func get_effective_max_ammo(base: int) -> int:
	return base + bonus_ammo

## 计算吸血回血量
func calc_lifesteal(damage_dealt: int) -> int:
	if bonus_lifesteal <= 0:
		return 0
	return maxi(1, roundi(float(damage_dealt) * bonus_lifesteal / 100.0))

func reset_new_game() -> void:
	player_mag_ammo = -1
	player_total_ammo = -1
	player_health = -1
	is_transitioning_from_level = false
	player_level = 1
	player_exp = 0
	bonus_hp = 0
	bonus_fire_speed = 0.0
	bonus_ammo = 0
	bonus_damage = 0
	bonus_lifesteal = 0.0
	bonus_max_hp = 0
	for attr_type in drop_counts:
		for tier in drop_counts[attr_type]:
			drop_counts[attr_type][tier] = 0

func save_player_runtime_data(mag: int, total: int, hp: int) -> void:
	player_mag_ammo = mag
	player_total_ammo = total
	player_health = hp
	is_transitioning_from_level = true

func consume_runtime_data() -> Dictionary:
	var data := {"mag": player_mag_ammo, "total": player_total_ammo, "hp": player_health}
	is_transitioning_from_level = false
	return data

# ==========================================
# 存档系统
# ==========================================
const SAVE_FILE_PATH: String = "user://save_data.json"

## 检查是否存在存档
func has_save_data() -> bool:
	return FileAccess.file_exists(SAVE_FILE_PATH)

## 保存游戏数据（data 为 Dictionary）
func save_game(data: Dictionary) -> void:
	data["save_time"] = Time.get_datetime_string_from_system()
	var json_string = JSON.stringify(data, "\t")
	var file = FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(json_string)
		file.close()
		print("存档成功：", SAVE_FILE_PATH)
	else:
		push_error("存档失败！无法打开文件：", SAVE_FILE_PATH)

## 读取游戏数据，返回 Dictionary（失败返回空 Dictionary）
func load_game() -> Dictionary:
	if not has_save_data():
		return {}
	var file = FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
	if not file:
		push_error("读档失败！无法打开文件：", SAVE_FILE_PATH)
		return {}
	var json_string = file.get_as_text()
	file.close()
	var json = JSON.new()
	var error = json.parse(json_string)
	if error != OK:
		push_error("读档失败！JSON解析错误：", json.get_error_message())
		return {}
	if not json.data is Dictionary:
		push_error("读档失败！存档数据格式错误")
		return {}
	print("读档成功")
	return json.data

## 删除存档
func delete_save() -> void:
	if has_save_data():
		DirAccess.remove_absolute(SAVE_FILE_PATH)
		print("存档已删除")
