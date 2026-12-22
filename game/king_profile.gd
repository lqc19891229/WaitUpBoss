extends RefCounted

const SAVE_PATH = "user://king_growth.cfg"
const POWERS = [
	{"name": "开山斧", "resource": "木材", "amount": 3},
	{"name": "丰收袋", "resource": "粮食", "amount": 6},
	{"name": "聚宝盆", "resource": "铜钱", "amount": 4}
]

var path = ""
var wins = 0
var error = ""


# 不指定路径的模拟局只使用内存，不会读写玩家记录。
func _init(save_path = ""):
	path = save_path
	if not path or not FileAccess.file_exists(path):
		return
	var file = ConfigFile.new()
	if file.load(path) == OK:
		var value = file.get_value("king", "wins", null)
		if typeof(value) == TYPE_INT and value >= 0:
			wins = value
			return
	error = "成长记录损坏，暂时只在本次运行中生效。"


func apply(stock):
	for i in mini(wins, POWERS.size()):
		var power = POWERS[i]
		stock[power.resource] += power.amount


func record_win():
	wins += 1
	if not path or error:
		return
	var file = ConfigFile.new()
	file.set_value("king", "wins", wins)
	var tmp = path + ".tmp"
	if file.save(tmp) != OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) != OK:
		error = "成长保存失败，暂时只在本次运行中生效。"
