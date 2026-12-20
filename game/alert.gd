extends RefCounted

const LIMIT = 100
const STEP = 20
const GRACE = 3
const QUARTER = 2
const UPGRADES = [1, 2]
const SEALS = [3, 4, 5, 8]
const STAGES = ["风平浪静", "妖气初现", "天界察觉", "天降神罚", "天兵压境", "天庭震怒"]
const REDUCTION = 5
const COSTS = [{"贡品": 3, "灵草": 3}, {"灵力": 6}]

var value = 0
var deadline = -1
var hidden_year = 0
var totals = {"季度": 0, "入村": 0, "新建": 0, "升级": 0, "解封": 0, "隐匿": 0}


func stage():
	return int(value / STEP)


func besieged():
	return deadline >= 0


func left(turns):
	return maxi(0, deadline - turns)


# 只在实际发生的操作后记账。触发天劫的那次结算不占用宽限期。
func record(source, points, turns):
	if besieged():
		return
	var change = clampi(points, -value, LIMIT - value)
	totals[source] += change
	value += change
	if value == LIMIT:
		deadline = turns + GRACE


func hide_error(year):
	if besieged():
		return "天劫已经开始，无法隐匿。"
	if hidden_year == year:
		return "本年已隐匿，次年 1 月恢复。"
	if value == 0:
		return "暂无警戒，无需隐匿。"
	return ""
