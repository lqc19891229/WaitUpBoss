extends SceneTree

const Battle = preload("res://game/battle.gd")
const Main = preload("res://ui/main.gd")
const Fixture = preload("res://tests/fixture.gd")
var failures = 0
var checks = 0


func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize():
	call_deferred("run")


func test_slots():
	var kinds = [0, 1, 2, 3, 4, 5, 6, 7, 0]
	var b = Battle.new(kinds)
	kinds.clear()
	check(b.roster.size() == 9 and b.alive(0).size() == 6, "isolated roster, six slots")
	check(not b.choose(5) and not b.choose(-1), "reject invalid encounters")
	check(not b.place(-1, 2) and not b.place(9, 1) and not b.place(1, 6), "reject invalid placement")
	b.formation.fill(-1)
	b.reset()
	check(not b.start() and b.step().is_empty(), "no empty deployment")
	b.place(0, 0)
	b.place(8, 3)
	check(b.teams[0][0].kind == b.teams[0][3].kind and b.teams[0][0].id != b.teams[0][3].id, "same species")
	b.place(0, 3)
	check(b.formation[0] == 8 and b.formation[3] == 0, "field swap")
	b.place(1, 3)
	check(b.formation[3] == 1 and 0 not in b.formation, "bench replaces resident")
	b.place(8, -1)
	check(b.alive(0) == [3], "recall")
	b.place(1, 4)
	check(b.formation.count(1) == 1 and b.alive(0) == [4], "relocate without clone")
	b.recommend()
	check(b.start() and not b.place(1, 5) and not b.choose(2), "lock fighting team")


func test_attacks():
	var b = Battle.new([0, 1, 2, 3])
	b.choose(1)
	check(b.target(1, 1) == 0 and b.target(1, 2) == 2, "front before same-column rear, left tie")
	b.teams[1][0].hp = 0
	check(b.target(1, 0) == 2, "last front protects rear")
	b.teams[1][2].hp = 0
	check(b.target(1, 1) == 4, "rear exposed")
	b.reset()
	b.start()
	b.teams[1][0].defense = 100
	var preview = b.preview_hit(0, 0)
	var hit = b.step()
	check(hit.dest == preview.dest and hit.damage == preview.damage, "hover matches live attack")
	check(hit.side == 0 and hit.damage == 1 and hit.round == 1, "minimum damage, allies start")
	check(b.step().side == 1, "alternate attackers")
	b.resolve()
	var old = b.history.size()
	check(not b.start() and b.step().is_empty() and old == b.history.size(), "terminal state")
	b.reset()
	check(b.history.is_empty() and b.teams[1][0].hp == 11, "retry restores hp")
	b.start()
	b.teams[1][0].hp = 1
	hit = b.step()
	check(hit.damage == 1 and hit.down and b.teams[0][hit.source].kills == 1, "no overkill")
	var next = b.step()
	check(next.side != 1 or next.source != 0, "fallen unit skips turn")


func test_trials():
	for kinds in [[1], [0, 1, 2, 3], range(8), [4, 4, 4, 7, 7, 7]]:
		for trial in 5:
			var b = Battle.new(kinds)
			b.choose(trial)
			check(b.alive(1).size() == trial + 2, "enemy difficulty")
			b.start()
			var acted = {}
			var last_round = 0
			while b.phase == Battle.Phase.RUNNING:
				var hit = b.step()
				if last_round != hit.round:
					acted.clear()
					last_round = hit.round
					check(hit.side == (last_round - 1) % 2, "initiative rotates")
				var id = 6 * hit.side + hit.source
				check(not acted.has(id), "each unit attacks once per round")
				acted[id] = true
				check(b.teams[hit.side][hit.source].hp > 0, "only living units act")
				if hit.dest >= 3:
					for i in 3:
						var front = b.teams[1 - hit.side][i]
						check(not front or front.hp == 0, "no backline targeting through front")
			var winner = 0 if b.phase == Battle.Phase.VICTORY else 1
			check(b.alive(winner).size() > 0 and b.alive(1 - winner).is_empty(), "only winner survives")
			if kinds.size() == 6:
				check(winner == 0, "all five tiers beatable")
			var original = b.history.duplicate(true)
			b.reset()
			b.start()
			b.resolve()
			check(b.history == original, "skip and playback equivalent")
	var trial = Battle.new(range(4))
	trial.choose(2)
	trial.start()
	trial.resolve()
	check(trial.phase == Battle.Phase.DEFEAT, "four starters vs thunder")
	trial.reset()
	trial.place(3, 3)
	trial.start()
	trial.resolve()
	check(trial.phase == Battle.Phase.VICTORY, "changing back row can reverse outcome")


func mouse(ui, pos, down, button = MOUSE_BUTTON_LEFT):
	var ev = InputEventMouseButton.new()
	ev.position = pos
	ev.button_index = button
	ev.pressed = down
	ui._input(ev)


func drag(ui, start, dest):
	mouse(ui, start, true)
	var ev = InputEventMouseMotion.new()
	ev.position = dest
	ui._input(ev)
	mouse(ui, dest, false)


func snapshot(g):
	return [
		g.turns, g.stock, g.slots, g.hand, g.kinds, g.waiting, g.alert.value, g.alert.deadline,
		g.orders.completed, g.orders.selected, g.orders.progress, g.message, g.production.plans, g.simulate()
	].duplicate(true)


func run():
	test_slots()
	test_attacks()
	test_trials()
	var ui = Main.new()
	root.add_child(ui)
	ui.game = Fixture.village()
	var g = ui.game
	g.move_unit(0, 0)
	g.alert.record("季度", 100, 0)
	var initial = snapshot(g)
	var a = ui.arena
	mouse(ui, ui.DRILL.get_center(), true)
	mouse(ui, ui.DRILL.get_center(), false)
	await process_frame
	await process_frame
	check(ui.dialog == "battle" and a.battle.roster == g.kinds, "board enters drill with all residents")
	ui.click(a.trial_rect(2).get_center())
	ui.click(a.EXTRA.get_center())
	ui.click(a.ACTION.get_center())
	check(a.setup() and a.battle.trial == 2, "clear and block empty launch")
	ui.click(a.reserve_rect(0).get_center())
	ui.click(a.slot_rect(0, 1).get_center())
	check(a.battle.formation[1] == 0, "place employed villager using clicks")
	drag(ui, a.reserve_rect(3).get_center(), a.slot_rect(0, 4).get_center())
	drag(ui, a.slot_rect(0, 4).get_center(), a.slot_rect(0, 1).get_center())
	check(a.battle.formation == [-1, 3, -1, -1, 0, -1], "drag and swap on board")
	mouse(ui, a.slot_rect(0, 4).get_center(), true, MOUSE_BUTTON_RIGHT)
	check(a.battle.alive(0) == [1] and ui.dialog == "battle", "right-click recall")
	ui.click(a.SECONDARY.get_center())
	var hit = a.hover_hit(a.slot_rect(0, 1).get_center())
	check(hit.dest == 1 and hit.damage == 3, "boar targets thunder beast")
	ui.click(a.ACTION.get_center())
	ui._process(0.4)
	ui.click(a.SECONDARY.get_center())
	var count = a.battle.history.size()
	ui._process(2.0)
	check(a.paused and count > 0 and count == a.battle.history.size(), "pause")
	ui.click(a.EXTRA.get_center())
	ui.click(a.SECONDARY.get_center())
	ui._process(0.52)
	check(a.battle.history.size() == count + 3, "triple speed")
	await process_frame
	ui.click(a.ACTION.get_center())
	check(a.battle.phase == Battle.Phase.DEFEAT, "fast resolve defeat")
	ui.click(a.ACTION.get_center())
	ui.click(a.trial_rect(0).get_center())
	ui.click(a.ACTION.get_center())
	ui._process(30.0)
	await process_frame
	check(a.battle.phase == Battle.Phase.VICTORY, "timed playback victory")
	ui.click(a.EXIT.get_center())
	check(not ui.dialog and snapshot(g) == initial, "no changes to siege or village")
	g.add_unit(4)
	for i in 4:
		g.add_unit(5)
	ui.click(ui.DRILL.get_center())
	ui.click(a.NEXT.get_center())
	check(a.page == 1 and a.visible() == [8], "large population paging")
	drag(ui, a.reserve_rect(8).get_center(), a.slot_rect(0, 2).get_center())
	check(a.battle.formation[2] == 8, "deploy from second page")
	ui.click(a.ACTION.get_center())
	var key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	ui._input(key)
	check(not ui.dialog and g.turns == 0, "escape mid-battle")
	ui.restart_game()
	ui.click(ui.DRILL.get_center())
	check(a.battle.roster.size() == 4 and a.battle.trial == 0, "restart clears drill")
	ui.dismiss()
	ui.game.orders.completed.resize(ui.game.orders.goal)
	ui.click(ui.DRILL.get_center())
	check(not ui.dialog, "no new battles after game over")
	ui.queue_free()
	print("Battle checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)
