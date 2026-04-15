extends Node

# 这个变量用来记录玩家选择了哪个皮肤包的路径，默认是比尔
var selected_player_skin_path: String = "res://player_hpy.tres"

# 丧尸叫声通道管理（同时只能有一个丧尸发出叫声）
var morn_sound_owner: Node2D = null
