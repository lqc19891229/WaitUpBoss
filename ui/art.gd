extends Control

const Village = preload("res://game/village.gd")
const GOLD = "efc67e"
const INK = "152f33"
const PAPER = "fff1ce"
const MUTE = "a6c1b7"
const GREEN = "9fd3a0"
const TONES = ["92c6a3", "f2b57b", "bdb2e6", "7cdbda"]
const SEASON_TONES = ["b6df91", "67dbbb", "ffbe70", "a1d9ff"]
const SEASON_BG = ["112d2c", "0e2c33", "2a2828", "172938"]
const LEAVES = ["98c866", "4eaf73", "d98a49", "95b7c8"]
var season_index = 0
var font = SystemFont.new()
var title_font = SystemFont.new()
var styles = {}


func setup_fonts():
	font.font_names = PackedStringArray(
		["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "WenQuanYi Micro Hei"]
	)
	title_font.font_names = PackedStringArray(
		["STKaiti", "KaiTi", "Noto Serif CJK SC", "Songti SC"]
	)
	title_font.font_weight = 700


func box(r, fill, radius = 12, border = "", width = 1):
	var key = [fill, radius, border, width]
	if not styles.has(key):
		var style = StyleBoxFlat.new()
		style.bg_color = Color(fill)
		style.set_corner_radius_all(radius)
		if border != "":
			style.border_color = Color(border)
			style.set_border_width_all(width)
		styles[key] = style
	draw_style_box(styles[key], r)


func txt(
	x, y, w, value, size_px = 20, color = PAPER, align = HORIZONTAL_ALIGNMENT_LEFT, heading = false
):
	var f = title_font if heading else font
	var s = str(value)
	var px = size_px
	while px > 11 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		px -= 1
	var baseline = y + (f.get_ascent(px) - f.get_descent(px)) * 0.5
	draw_string(f, Vector2(x, baseline), s, align, w, px, Color(color))


func mid(x, y, w, value, px = 20, color = PAPER, heading = false):
	txt(x, y, w, value, px, color, HORIZONTAL_ALIGNMENT_CENTER, heading)


func dot(x, y, r, c):
	draw_circle(Vector2(x, y), r, Color(c), true, -1, true)


func line(x, y, u, v, c, w = 2):
	draw_line(Vector2(x, y), Vector2(u, v), Color(c), w, true)


func poly(x, y, coords, c, scale_factor = 1.0):
	var points = PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(x + coords[i] * scale_factor, y + coords[i + 1] * scale_factor))
	draw_colored_polygon(points, Color(c))


func portrait(x, y, id, r):
	var c = Village.FUR[id]
	var s = r / 30.0
	dot(x, y, r + 2, "112d2f")
	dot(x, y, r, "e0b879")
	dot(x, y, r - 2, "f7e3b6")
	for d in [-1, 1]:
		if id == 1:
			line(x + d * 8 * s, y - 10 * s, x + d * 12 * s, y - 30 * s, c, 10 * s)
			line(x + d * 8 * s, y - 11 * s, x + d * 12 * s, y - 29 * s, "e59d86", 4 * s)
		elif id in [2, 3, 5]:
			poly(x, y, [d * 22, -4, d * 24, -28, d * 4, -16], c, s)
			poly(x, y, [d * 18, -10, d * 21, -22, d * 11, -15], "904e39", s)
		elif id != 7:
			dot(x + d * 16 * s, y - 14 * s, 10 * s, c)
			dot(x + d * 16 * s, y - 14 * s, 6 * s, "9b6151")
	dot(x, y + 2 * s, 22 * s, c)
	if id == 7:
		poly(x, y, [0, -19, 6, -12, 0, -6, -6, -12], "dc654a", s)
	for d in [-1, 1]:
		dot(x + d * 8 * s, y + 8 * s, 12 * s, "fff1d4" if id != 2 else "774931")
		dot(x + d * 10 * s, y + 2 * s, 3 * s, "2b2823")
		dot(x + d * 11 * s, y + 1 * s, 1 * s, "ffffff")
		dot(x + d * 15 * s, y + 8 * s, 2.2 * s, "ef9984")
	if id == 0:
		dot(x, y + 10 * s, 8 * s, "e9a98c")
		for d in [-1, 1]:
			dot(x + d * 3 * s, y + 10 * s, 1.5 * s, "894c43")
	else:
		poly(x, y, [-4, 7, 4, 7, 0, 12], "3a2b27", s)


func symbol(x, y, resource):
	match resource:
		"蘑菇":
			box(Rect2(x-4,y-1,8,14), "f4ded0", 3)
			dot(x,y-3,12,"c16e52")
			box(Rect2(x-13,y-3,26,5), "d99069", 3)
			for d in [-6, 5]:
				dot(x+d,y-7,3,"f6e4b2")
		"兽肉":
			dot(x-4,y-1,12,"ba5845")
			dot(x-5,y-3,7,"ed9b7b")
			line(x+3,y+3,x+13,y+11,"f7e2c6",6)
			dot(x+12,y+12,4,"f7e2c6")
		"鱼":
			poly(x,y,[-15,0,-7,-9,5,-7,11,0,5,7,-7,9],"7fc4cf")
			poly(x,y,[9,0,16,-8,16,8],"5399aa")
			dot(x-8,y-1,2,"13343b")
		"盐":
			poly(x,y,[-13,9,0,-12,13,9],"e4eef0")
			for d in [-7, 0, 7]:
				dot(x+d,y+4,3,"abc6cf")
		"面粉":
			box(Rect2(x-11,y-9,22,23),"e1caa0",6,"996f48",2)
			line(x-8,y-8,x+8,y-8,"af8251",3)
			dot(x,y+2,6,"fff1ce")
		"糕点":
			box(Rect2(x-14,y-7,28,20),"ce9852",5,"9e693c",2)
			box(Rect2(x-13,y-9,26,9),"ffe1a1",4)
			dot(x,y-5,4,"bd4e40")
		"腌货":
			box(Rect2(x-10,y-12,20,25),"cd8a57",6,"7b503a",2)
			line(x-12,y-10,x+12,y-10,"ecbd81",4)
			box(Rect2(x-6,y-3,12,9),"f3dcaa",2)
			line(x-4,y+1,x+4,y+1,"b26c4d",2)
		"铜钱":
			dot(x, y, 13, "a46431")
			dot(x, y - 1, 12, "ffcf67")
			dot(x, y - 1, 9, "dc9237")
			box(Rect2(x - 4, y - 5, 8, 8), INK, 1, "ffe299", 2)
		"黏土":
			poly(x, y, [-15, 5, -10, -5, 2, -12, 12, -6, 16, 5, 5, 12, -9, 10], "a75139")
			poly(x, y, [-15, 5, -10, -5, 2, -12, 12, -6, 3, 3, -6, 5], "ee9c69")
			poly(x, y, [-10, -5, 2, -12, 4, -6, -3, -2], "ffca92")
		"陶器":
			poly(x, y, [-7, -12, 7, -12, 6, -7, 13, 0, 9, 12, -8, 12, -13, 0, -6, -7], "c67148")
			box(Rect2(x - 9, y - 14, 18, 5), "f2b375", 2)
			line(x - 11, y, x + 11, y, "ffdb94", 3)
			line(x - 9, y + 5, x + 9, y + 5, "7a4337", 2)
		"木炭":
			for j in [-1, 1, 0]:
				var u = x + j * 7
				var v = y + (4 if j else -6)
				poly(u, v, [-8, 4, -6, -5, 1, -9, 8, -3, 6, 6, -4, 8], "495569")
				poly(u, v, [-8, 4, -6, -5, 1, -9, 3, -3], "9aafbb")
				poly(u, v, [3, -3, 8, -3, 6, 6, -4, 8], "262437")
				line(u - 4, v + 7, u + 3, v + 5, "ff9657", 2)
		"药品":
			box(Rect2(x - 10, y - 8, 20, 22), "68bd9a", 6)
			box(Rect2(x - 6, y - 14, 12, 7), "ea9872", 2)
			line(x - 6, y + 3, x + 6, y + 3, "fff1ce", 4)
			line(x, y - 3, x, y + 9, "fff1ce", 4)
		"木材":
			for i in range(2):
				line(x - 9, y + i * 10 - 2, x + 8, y + i * 10 - 9, "b9774b", 10)
				dot(x - 9, y + i * 10 - 2, 5, "f1c688")
				dot(x - 9, y + i * 10 - 2, 2, "ad6a42")
		"木板":
			for j in [1, 0]:
				var v = y + j * 9
				poly(x, v, [-14, -3, 5, -11, 14, -8, 14, -3, -5, 5, -14, 2], "9c5733")
				poly(x, v, [-14, -3, 5, -11, 14, -8, -5, 0], "f1c582")
				line(x - 8, v - 3, x + 7, v - 9, "c18752", 1)
				poly(x, v, [-5, 0, 14, -8, 14, -3, -5, 5], "cb8652")
		"石砖":
			for j in [-1, 1, 0]:
				var u = x + j * 7
				var v = y + (6 if j else -5)
				box(Rect2(u - 7, v - 5, 14, 11), "8295a8", 2, "34495b")
				line(u - 6, v - 3, u + 5, v - 3, "cedbd9", 3)
				line(u + 4, v - 1, u + 4, v + 4, "596d87", 3)
		"木桶":
			poly(x, y, [-10, -12, 10, -12, 12, 0, 10, 12, 0, 14, -10, 12, -12, 0], "cf8546")
			for j in [-6, 0, 6]:
				line(x + j, y - 9, x + j, y + 11, "90522d", 2)
			for j in [-5, 7]:
				line(x - 11, y + j, x + 11, y + j, "b6d1cc", 3)
			box(Rect2(x - 10, y - 14, 20, 6), "784533", 3, "f8cf8d", 2)
		"野果":
			dot(x - 4, y + 2, 10, "f19051")
			dot(x + 5, y + 5, 8, "d85838")
			line(x, y - 6, x + 3, y - 14, "a9c875", 3)
			poly(x, y, [0, -9, -11, -14, -8, -6, 0, -5], "9aba66")
			dot(x - 7, y - 1, 2, "fff0b3")
		"粮食":
			wheat(x, y)
		"石材":
			poly(x, y, [-15, 6, -9, -8, 4, -13, 14, -3, 12, 10, -5, 13], "899ba6")
			poly(x, y, [-15, 6, -9, -8, 4, -13, 0, 3], "d4dcd6")
			poly(x, y, [0, 3, 14, -3, 12, 10, -5, 13], "63768a")
		"灵草":
			line(x - 3, y + 14, x + 4, y - 10, "ace387", 3)
			poly(x, y, [0, 6, -11, 1, -14, -10, -4, -6], "65be86")
			poly(x, y, [0, 7, 5, -3, 15, -5, 10, 4], "a6d767")
			poly(x, y, [2, -4, 0, -11, 8, -16, 7, -8], "cff7a1")
		"熟食":
			for d in [-1, 0, 1]:
				dot(x + d * 6, y - 3 + abs(d) * 2, 7, "fff0cb")
			dot(x + 4, y - 6, 3, "de7842")
			poly(x, y, [-14, 0, 14, 0, 8, 11, -8, 11], "c5684a")
			line(x - 13, y, x + 13, y, "fbc879", 3)
			line(x - 7, y + 12, x + 7, y + 12, "e8b67e", 3)
		"酒水":
			dot(x, y + 3, 12, "b07653")
			box(Rect2(x - 6, y - 12, 12, 9), "cb9062", 2)
			line(x - 8, y - 12, x + 8, y - 12, "e85746", 5)
			poly(x, y, [-7, 3, 0, -4, 7, 3, 0, 10], "ffcc73")
			dot(x, y + 3, 3, "b54a37")


func wheat(x, y):
	line(x - 7, y + 14, x + 6, y - 12, "f7cd6f", 2)
	for j in 3:
		var a = x - 5 + j * 4
		var b = y + 8 - j * 8
		line(a, b, a - 4, b - 7, "d69e48", 5)
		line(a, b, a + 8, b - 2, "f7cf76", 5)


func hut(x, y, row, building):
	if building == "招妖幡":
		line(x - 19, y + 23, x - 19, y - 27, GOLD, 4)
		line(x - 23, y - 20, x + 23, y - 20, GOLD, 3)
		poly(x, y, [-14, -18, 18, -18, 18, 23, 2, 14, -14, 23], "cc6240")
		mid(x - 14, y - 2, 32, "妖", 20, PAPER, true)
		dot(x - 19, y - 28, 4, GOLD)
		return
	if building == "稻田":
		poly(x, y, [-32, 12, 0, -4, 32, 12, 0, 26], "a66b40")
		for j in [-1, 0, 1]:
			wheat(x + j * 15, y - 5 + abs(j) * 6)
		return
	if building == "果园":
		line(x, y + 21, x, y - 9, "ad704a", 8)
		for j in [-1, 1]:
			dot(x + 11 * j, y - 6, 15, "71994d")
		dot(x, y - 16, 15, "92b862")
		symbol(x, y - 6, "野果")
		return
	var accent = "e1f3ff" if season_index == 3 else TONES[row]
	box(Rect2(x - 22, y - 6, 44, 29), "c58050", 3)
	box(Rect2(x - 8, y + 1, 16, 22), "553b34", 2)
	for d in [-1, 1]:
		box(Rect2(x + d * 15 - 4, y, 8, 11), "ffd488", 1)
	poly(x, y, [-34, -5, -22, -11, 0, -26, 22, -11, 34, -5, 26, -2, -26, -2], "20383b")
	line(x - 32, y - 5, x, y - 26, accent, 3)
	line(x, y - 26, x + 32, y - 5, accent, 3)
	if season_index == 3:
		line(x - 22, y - 11, x, y - 26, accent, 5)
		line(x, y - 26, x + 22, y - 11, accent, 5)
	line(x - 25, y + 23, x + 25, y + 23, "88634c", 4)
	var icons = {"医馆": "药品", "食堂": "熟食"}
	if building in icons:
		symbol(x, y - 7, icons[building])
	elif building == "简易工坊":
		line(x - 10, y + 4, x + 7, y - 16, "faca7e", 5)
		line(x - 1, y - 21, x + 13, y - 10, "c0d4e3", 9)
	elif building != "简陋住房":
		var recipe = Village.Recipes.BUILDINGS[building][0]
		symbol(x, y - 7, Village.Recipes.BOOK[recipe].product)


func tower(x, y, level, stage):
	var sky = ["386260", "265a6b", "664944", "374e6e"][season_index]
	var ridge = ["578475", "408080", "a36546", "789ab3"][season_index]
	var valley = ["2c534b", "1c4949", "603f35", "355672"][season_index]
	if stage >= 3:
		sky = ["574660", "753d45", "8b3334"][stage - 3]
		ridge = "855055"
		valley = "4a363d"
	box(Rect2(x, y, 354, 128), sky, 12)
	dot(x + 234, y + 44, 36, "d87d58" if stage >= 4 else "e1bf83")
	dot(x + 234, y + 44, 31, "edf6ff" if season_index == 3 and stage < 4 else "ffe3a7")
	for i in 18:
		dot(x + 12 + (i * 73) % 322, y + 7 + (i * 37) % 54, 1, "ffe5ae")
	# 警戒升高时天边逐渐积云，满警戒时天雷落在塔侧。
	for i in stage:
		var u = x + [47, 301, 98, 252, 147][i]
		var v = y + [33, 24, 16, 47, 34][i]
		var cloud = "403048" if stage >= 3 else "799999"
		for j in 3:
			dot(u - 15 + j * 15, v, 12 if j == 1 else 7, cloud)
		line(u - 32, v + 5, u + 31, v + 5, cloud, 5)
	poly(x, y, [0, 68, 52, 35, 106, 63, 130, 50, 214, 86, 303, 48, 354, 76, 354, 100, 0, 100], ridge)
	poly(x, y, [0, 64, 51, 78, 86, 60, 160, 90, 238, 80, 304, 65, 354, 54, 354, 100, 0, 100], valley)
	for i in 6:
		var sx = x + [25, 52, 78, 278, 310, 330][i]
		var sy = y + 72 + i % 3 * 5
		for t in 3:
			var w = 7 + 3 * t
			poly(sx, sy + 7 * t, [0, -14, w, 6, -w, 6], INK)
			if season_index == 3:
				poly(sx, sy + 7 * t, [0, -14, w * 0.65, -1, 0, -5, -w * 0.65, -1], "c1deef")
			elif season_index == 2:
				poly(sx, sy + 7 * t, [0, -14, w, 6, -w, 6], "bd693d")
	if stage == 5:
		for d in [-1, 1]:
			var u = x + 173 + d * 102
			poly(u, y, [0, 22, 18, 22, 2, 45, 13, 45, -19, 84, -4, 53, -17, 53], "ffbe7a")
			poly(u, y, [4, 22, 14, 22, -2, 48, 7, 48, -15, 78, -1, 51, -12, 51], "fffadd")
	var cx = x + 173
	line(cx, y + 9, cx, y + 32, GOLD, 2)
	dot(cx, y + 9, 3, GOLD)
	for i in 5:
		var cy = y + 84 - i * 14
		var w = 32 - i * 3
		box(Rect2(cx - w, cy, w * 2, 15), "8f4736", 1)
		for j in [-1, 0, 1]:
			box(Rect2(cx + j * (w - 7) - 3, cy + 3, 6, 10), "ffda77" if i < level else "432e2b", 1)
		poly(cx, cy, [-w - 15, -3, -w, 0, 0, -12, w, 0, w + 15, -3, w + 6, 4, -w - 6, 4], "112b32")
		line(cx - w - 9, cy + 3, cx + w + 9, cy + 3, GOLD, 1)
		if season_index == 3:
			line(cx - w - 6, cy - 2, cx, cy - 12, "d9effd", 2)
			line(cx, cy - 12, cx + w + 6, cy - 2, "d9effd", 2)
		for d in [-1, 1]:
			dot(cx + d * (w + 8), cy + 7, 2, "ff9464")
	box(Rect2(x, y + 98, 354, 30), INK, 5)
	mid(x + 8, y + 113, 338, Village.VOICE[level], 17, PAPER, true)


# 资源区和手牌共用的地图图标。
func landscape_icon(x, y, terrain):
	dot(x, y, 28, "132f33")
	match terrain:
		"菌林", "野兽栖息地", "溪流", "盐泉":
			var product = {"菌林":"蘑菇", "野兽栖息地":"兽肉", "溪流":"鱼", "盐泉":"盐"}[terrain]
			symbol(x-10,y+6,product)
			symbol(x+10,y-6,product)
		"松树林", "原始森林":
			for k in [-1, 1, 0]:
				var u = x + k * 13
				var v = y + (5 if k else -4)
				line(u, v, u, v + 16, "bc8050", 4)
				for j in 2:
					poly(u, v + j * 8, [-11, 5, 0, -17, 11, 5], LEAVES[season_index] if k else SEASON_TONES[season_index])
			if terrain == "原始森林":
				dot(x + 14, y + 9, 5, "f28356")
				dot(x + 20, y + 12, 4, "ed6948")
		"百年古树", "灵桃林", "野果丛":
			var peach = terrain == "灵桃林"
			poly(x, y, [-11, 19, -3, 11, -5, -8, 4, -9, 4, 11, 12, 19], "b27c51")
			for k in [-1, 1, 0]:
				dot(x + k * 11, y - (3 if k else 12), 12, "ef9a98" if peach else (LEAVES[season_index] if k else SEASON_TONES[season_index]))
			if terrain != "百年古树":
				for k in [-1, 1, 0]:
					dot(x + k * 12, y - (0 if k else 11), 5, "ffda99" if peach else "f07943")
			else:
				symbol(x + 12, y + 9, "灵草")
		"竹林":
			for k in [-1, 0, 1]:
				var u = x + 10 * k
				line(u, y + 18, u + 3, y - 20, "8cc76c", 5)
				for j in [-8, 6]:
					line(u - 2, y + j, u + 4, y + j, "d0da86", 2)
					poly(u, y + j, [0, 0, 7, -8, 13, -8, 7, -2], "77b287")
		"黏土滩":
			poly(x, y, [-25, 6, 0, -7, 25, 6, 0, 20], "9c6249")
			symbol(x - 6, y - 4, "黏土")
			symbol(x + 9, y + 3, "黏土")
		"岩石群", "矿山":
			symbol(x, y - 9, "石材")
			symbol(x - 10, y + 6, "石材")
			symbol(x + 10, y + 9, "石材")
			if terrain == "矿山":
				poly(x, y, [-8, 6, -1, -16, 6, -9, 4, 5], GOLD)
				poly(x, y, [1, 7, 12, -8, 17, -4, 10, 7], "e29a59")
		"肥沃土地", "沃野":
			poly(x, y, [-25, 9, 0, 0, 25, 9, 0, 22], "a36e4d")
			wheat(x, y - 6)
			if terrain == "沃野":
				wheat(x - 13, y)
				wheat(x + 13, y)
		"河谷":
			poly(x, y, [-24, 6, -11, -17, 0, -4, 12, -20, 24, 6], "88b886")
			poly(x, y, [-1, -5, 8, 0, -3, 6, 18, 14, -7, 22, -19, 12, -9, 5, 0, 1], "66c6ca")
			line(x - 9, y + 11, x + 3, y + 14, "c7f4dd", 2)
		"花谷", "灵草丛":
			symbol(x - 7, y + 4, "灵草")
			symbol(x + 8, y + 8, "灵草")
			if terrain == "花谷":
				for k in [-1, 0, 1]:
					dot(x + k * 12, y - (8 if k else 17), 6, "ee90a7")
					dot(x + k * 12, y - (8 if k else 17), 2, GOLD)
