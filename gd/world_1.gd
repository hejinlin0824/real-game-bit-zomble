extends Node2D

# 引用玩家节点
@onready var player = $Player

# 记录当前是否为 HPY 角色状态
var is_hpy_active: bool = false

# 对话框引用
var _dialogue_box: Control = null

# 第一关开场对话
const WORLD_1_DIALOGUE: Array[Dictionary] = [
	{"name": "何锦琳", "text": "这里就是浣熊市了，我要小心..."},
	{"name": "电话", "text": "欢迎来到浣熊市，我是红后，很久没有检测到活人了，你来了，就别走了！！"},
	{"name": "何锦琳", "text": "你是干什么的？？？我朋友们呢！说话啊！喂？喂？？！！"},
	{"name": "何锦琳", "text": "可恶，那是什么，我去看看..."},
]

func _ready() -> void:
	# 用 CanvasLayer 确保对话框显示在最上层
	var canvas_layer = CanvasLayer.new()
	canvas_layer.layer = 100
	add_child(canvas_layer)
	# 实例化对话框
	var dialogue_scene = preload("res://scence/dialogue_box.tscn")
	_dialogue_box = dialogue_scene.instantiate()
	canvas_layer.add_child(_dialogue_box)
	_dialogue_box.dialogue_finished.connect(_on_intro_dialogue_finished)
	# 等待0.5s后暂停并弹出对话
	await get_tree().create_timer(0.5).timeout
	get_tree().paused = true
	_dialogue_box.start_dialogue(WORLD_1_DIALOGUE)

func _on_intro_dialogue_finished() -> void:
	get_tree().paused = false

# ==========================================
# 按钮点击信号回调
# ==========================================
func _on_button_pressed() -> void:
	# 1. 切换状态 (true 变 false，false 变 true)
	is_hpy_active = !is_hpy_active
	
	# 2. 决定加载哪个皮肤文件
	var skin_path: String
	if is_hpy_active:
		# 请确保这个路径与你项目中 player_hpy.tres 的实际位置一致！
		skin_path = "res://player_hpy.tres" 
	else:
		# 请确保这个路径与你项目中默认皮肤资源的实际位置一致！
		skin_path = "res://player_default.tres"
		
	# 3. 加载资源
	var new_skin = load(skin_path)
	
	# 4. 调用 Player 内部的方法进行安全换装
	if new_skin:
		player.change_skin(new_skin)
		print("已成功切换皮肤资源：", skin_path)
	else:
		push_error("错误：无法找到皮肤文件，请检查路径是否正确 -> " + skin_path)
