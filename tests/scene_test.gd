extends SceneTree

var game
var errors := 0
var checks := 0

func check(ok:bool, desc:String):
	checks += 1
	if not ok:
		errors += 1
		push_error(desc)

func _init():
	run.call_deferred()

func shot(id:String):
	game.hud.queue_redraw()
	for i in 3:
		await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.tools/"+id+".png")
	if game.hud.panel:
		check(game.hud.column.size.y<672,"vertical overflow "+id)

func walk(to:Vector2):
	var dt = 1.0/60
	var total = 0.0
	for i in 2200:
		var diff = to-game.position2()
		if diff.length()<=0.061:
			break
		game.move_player(diff.normalized()*game.farm.c.walk,dt)
		game.farm.advance(dt,"Đi lại")
		total += dt
	game.find_near()
	game.inputs_locked = false
	game.village.sync(game.farm,0,Vector2.ZERO,game.target,1,false,0)
	check(game.position2().distance_to(to)<0.08,"walk "+str(to))
	return total

func harvest(i:int):
	check(game.target==i,"target %d, actual %d" % [i,game.target])
	press(KEY_E,true)
	for j in 20:
		game._process(0.1)
	press(KEY_E,false)
	check(game.farm.d.rows[i].due!=0,"harvest "+str(i))

func press(code,down):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = down
	game._input(event)

func tap(code):
	press(code,true)
	press(code,false)

func wait_sim(seconds:int):
	for j in seconds*10:
		game._process(0.1)

func click_button(fragment:String):
	if not game.hud.panel:
		check(false,"no panel for "+fragment)
		return
	var matches = game.hud.panel.find_children("*","Button",true,false)
	for b in matches:
		if b.text.begins_with(fragment) and not b.disabled:
			b.pressed.emit()
			return
	check(false,"missing button "+fragment)

func water(i):
	check(game.target==i,"watering target "+str(i))
	tap(KEY_E)
	wait_sim(1)
	check(game.farm.d.rows[i].due>0,"irrigate "+str(i))

func run():
	game = preload("res://main.tscn").instantiate()
	game.testing = true
	game.saves.path = "user://test_scene_%s.sav" % DisplayServer.get_name()
	root.add_child(game)
	game.set_process(false)
	await shot("village")
	walk(Vector2(-2.6,1.58))
	await shot("field")
	game.use(false)
	game.progress_pick(1.8)
	game.stop_use()
	check(game.farm.weight()==0,"release")
	harvest(0)
	walk(Vector2(0,1.58))
	walk(Vector2(-0.34,-3.3))
	harvest(1)
	walk(Vector2(-0.34,-6.6))
	harvest(2)
	walk(Vector2(0.34,-6.6))
	game.use(false)
	check(game.target==5 and not game.holding and game.farm.weight()==6000,"reject full")
	walk(Vector2(0,-6.6))
	var travel = walk(Vector2(0,-59.9))
	print("Walk to market: ",travel," s")
	check(travel>15 and travel<25 and game.near=="market","market distance")
	game.note_time = 0
	await shot("market")
	game.use(false)
	check(game.screen=="market","open market")
	await shot("trade")
	click_button("Xác nhận bán")
	await shot("receipt")
	check(game.farm.d.cash==100000,"receipt")
	game.menu("")
	walk(Vector2(0.34,-6.6))
	harvest(5)
	walk(Vector2(0.34,-3.3))
	harvest(4)
	walk(Vector2(0.34,0))
	harvest(3)
	walk(Vector2(0,-59.9))
	game.use(false)
	game.sell(6000,0)
	check(game.farm.d.cash==160000,"second trip")
	for name in ["build","map","settings","book","summary","pause","bag"]:
		game.menu(name)
		await shot(name)
	game.menu("build")
	click_button("Bộ sao sấy")
	click_button("Xác nhận mua")
	check(game.farm.d.cash==60000,"purchase dryer")
	walk(Vector2(0,3.78))
	walk(Vector2(7.8,3.55))
	game.use(false)
	check(game.screen=="machine","open machine")
	await shot("machine")
	game.menu("")
	walk(Vector2(0,3.78))
	walk(Vector2(-8.1,2.41))
	check(game.near=="well","well access")
	walk(Vector2(-2.65,1.61))
	water(0)
	walk(Vector2(0,1.61))
	walk(Vector2(-0.35,-3.3))
	water(1)
	walk(Vector2(-0.35,-6.6))
	water(2)
	walk(Vector2(0,1.61))
	walk(Vector2(-8.1,2.41))
	tap(KEY_E)
	check(game.farm.d.water==3,"free refill")
	wait_sim(1)
	walk(Vector2(0,1.61))
	for i in 3:
		walk(Vector2(0.35,-3.3*i))
		water(i+3)
	wait_sim(120)
	harvest(5)
	walk(Vector2(0.35,-3.3))
	harvest(4)
	walk(Vector2(0,3.8))
	walk(Vector2(7.8,3.76))
	tap(KEY_E)
	click_button("Nạp chè")
	check(game.farm.d.cash==48000,"fee")
	wait_sim(20)
	tap(KEY_ESCAPE)
	var frozen = game.farm.d.time
	game._process(30)
	check(is_equal_approx(frozen,game.farm.d.time),"pause menu")
	click_button("Lưu trò chơi")
	check(game.saves.read(game.saves.path).get("time",-1)==frozen,"manual save persisted")
	wait_sim(1)
	tap(KEY_ESCAPE)
	click_button("Tải lại")
	click_button("Tải trò chơi")
	check(is_equal_approx(game.farm.remaining(),25),"remaining on load")
	wait_sim(26)
	tap(KEY_E)
	await shot("tray")
	click_button("Nhận trà")
	walk(Vector2(0,3.78))
	walk(Vector2(0,-59.9))
	tap(KEY_E)
	click_button("Xác nhận bán")
	check(game.farm.d.cash==128000,"pack revenue")
	game.menu("")
	walk(Vector2(-0.35,-6.6))
	harvest(2)
	walk(Vector2(-0.35,-3.3))
	harvest(1)
	walk(Vector2(-0.35,0))
	harvest(0)
	walk(Vector2(0,-59.9))
	tap(KEY_E)
	click_button("Xác nhận bán")
	game.menu("")
	walk(Vector2(0.35,0))
	harvest(3)
	check(game.farm.cycles()==2,"two complete cycles")
	tap(KEY_B)
	click_button("Đất liền kề")
	click_button("Xác nhận mua")
	check(game.farm.d.rows.size()==9 and game.farm.d.cash==8000,"land from sale")
	tap(KEY_J)
	click_button("Xem sổ")
	click_button("Chốt sổ")
	check(game.farm.d.day==2 and game.saves.restore(game.farm) and game.farm.d.day==2,"day autosave")
	print("Scene: ",checks," checks, ",errors," failures")
	game.queue_free()
	await create_timer(0.16).timeout
	quit(1 if errors else 0)
