extends "res://tests/scene_test.gd"

func mouse_at(p,press):
	var e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = game.hud.panel.project(p,0)
	e.pressed = press
	game._input(e)

func observe_store():
	var cam = game.village.camera
	cam.position = Vector3(-0.6,3.25,0.4)
	cam.look_at(Vector3(-4.9,1.06,4.7))
	for a in game.village.actors.values(): a.tag.visible = true

func run():
	game = preload("res://main.tscn").instantiate()
	game.testing = true
	game.saves.path = "user://estate_scene.sav"
	root.add_child(game)
	game.set_process(false)
	var f = game.farm
	var op = f.ops
	for i in 6:
		f.pick(i,2)
		if i%3==2: f.sell(6000,0)
	f.join()
	check(f.accept_order() and f.Homes.buy(f,"lanh",2000,16000,f.d.fair.homes.lanh.revision)=="ok" and f.deliver(),"unlock optional quest")
	f.record("Vốn thử",1000000,{"fixture":true})
	var before = game.village.camera.global_transform
	tap(KEY_B)
	check(game.screen=="site","free build")
	check(is_instance_valid(game.hud.panel.ghost),"translucent preview")
	tap(KEY_R)
	check(game.hud.panel.rotation_index==3,"rotate")
	tap(KEY_ESCAPE)
	check(game.village.camera.global_transform.is_equal_approx(before) and op.s.objects.is_empty(),"camera restoration")
	tap(KEY_B)
	mouse_at(Vector2i(-5,5),true)
	mouse_at(Vector2i(-5,5),false)
	check(op.objects("store").size()==1,"mouse place store")
	click_button("Đường đất")
	mouse_at(Vector2i(-5,4),true)
	var event = InputEventMouseMotion.new()
	event.position = game.hud.panel.project(Vector2i(-5,2),0)
	game._input(event)
	mouse_at(Vector2i(-5,2),false)
	check(game.hud.panel.plan.cost==6000,"road preview")
	click_button("Xác nhận tuyến")
	click_button("Mẫu khu A")
	for i in 13:
		click_button("Xác nhận tuyến")
	check(op.objects("jet").size()==3,"guided")
	click_button("Nước")
	await shot("m3-builder")
	check(game.hud.panel.side.size.y<=708,"side height")
	tap(KEY_ESCAPE)
	var store = op.objects("store")[0]
	check(op.upgrade(store.id),"upgrade")
	op.objects("tank")[0].liters = 120.0
	f.record("Vốn đầu ngày",200000-f.d.cash,{"fixture":true})
	f.d.player.x = 0
	f.d.player.z = -60
	game.find_near()
	var initial = f.d.duplicate(true)
	tap(KEY_F)
	click_button("Nước và điện")
	click_button("Van ")
	check(op.Water.alerts(op).size()==3,"closed valve")
	click_button("Van ")
	check(op.Water.alerts(op).is_empty(),"open valve again")
	tap(KEY_ESCAPE)
	tap(KEY_F)
	click_button("Tuyển và phân công")
	await shot("m3-contract")
	click_button("Tự chăm")
	click_button("Ký ca")
	click_button("Đặt thêm ca")
	game.hud.choose_name(2)
	click_button("Tự chăm")
	click_button("Ký ca")
	check(op.held()==42000 and f.available()==158000,"contracts")
	tap(KEY_ESCAPE)
	var observed = false
	while not game.end_day and game.screen=="":
		game._process(0.125)
		if not observed and op.s.receipts.size()>=2 and op.s.staff["Tâm"].job.get("kind")=="deliver" and op.s.staff["Tâm"].pos.distance_to(Vector2(-5,4))<0.9:
			observe_store()
			game.hud.hide()
			await shot("m3-delivery")
			game.hud.show()
			observed = true
	check(observed,"capture delivery")
	check(game.end_day and f.d.time==1080 and game.position2()==Vector2(0,-60),"whole day away")
	var harvested = op.s.shifts[0].picked
	var moved = op.s.shifts[1].moved+op.s.shifts[0].moved
	print("3D day: ",f.d.time," s, picked ",harvested,", delivered ",moved,", stock ",op.inventory(),", handoffs ",op.s.shifts[1].handoffs,", water ",op.s.liters,", cash ",f.d.cash,", held ",op.held())
	check(harvested==moved and moved==op.inventory() and op.s.loads.is_empty(),"mass")
	check(f.d.cash==158000 and op.held()==0 and f.d.rows[0].picked>=3 and op.s.waterings[0]>0 and op.s.shifts[1].handoffs>0,"day")
	await shot("m3-summary")
	click_button("Xem sổ công")
	await shot("m3-report")
	tap(KEY_ESCAPE)
	click_button("Chốt sổ")
	check(f.d.day==2 and not f.paused,"new day")
	walk(Vector2(0,4))
	walk(Vector2(-5,4))
	tap(KEY_E)
	check(game.screen=="warehouse","open")
	await shot("m3-store")
	click_button("Phiếu nhập")
	await shot("m3-receipts")
	tap(KEY_ESCAPE)
	game._process(0.1)
	tap(KEY_E)
	click_button("Rút 4 kg")
	check(f.weight()==4000 and op.inventory()==harvested-4000,"withdraw 4 kg")
	tap(KEY_ESCAPE)
	tap(KEY_F)
	click_button("Ngày đầu làm chủ trại")
	click_button("Nhận nhiệm vụ")
	check(false not in op.flags(),"retrospective objectives "+str(op.s.quest.flags))
	click_button("Nhận biển gỗ")
	check(op.s.quest.reward and not op.reward("Lần hai"),"single gift")
	tap(KEY_ESCAPE)
	check(op.build("sign",[Vector2i(-2,-9)])=="ok" and op.build("sign",[Vector2i(2,-9)])!="ok","only one sign")
	check(game.saves.save(f) and game.saves.restore(f) and op.dismantle(op.objects("sign")[0].id)!="ok" and not op.reward("Lần ba"),"no resale or duplicate on reload")
	# Replay from the same clear dawn, with both manual fallbacks disabled.
	f.d = initial
	op.rebuild()
	var gap = Vector2i(-7,-5)
	op.dismantle(op.at("pipe",gap).id)
	for person in ["Lan","Tâm"]:
		check(op.Crew.contract(op,person,"Cả ngày",[0,1,2],1,store.id,{"manual":false})=="ok","repeat contract")
	game.refresh()
	game.menu("")
	while f.d.time<300 and not game.screen: game._process(0.125)
	check(f.d.rows[0].due<0 and f.d.rows[1].due<0 and f.d.rows[2].picked>1,"isolated two rows")
	tap(KEY_F)
	click_button("Nước và điện")
	click_button("Béc luống 1")
	check(game.screen=="site" and game.hud.panel.focus_pos==gap,"locate fault")
	click_button("Ống nước")
	mouse_at(gap,true)
	mouse_at(gap,false)
	click_button("Xác nhận tuyến")
	tap(KEY_ESCAPE)
	check(not op.Water.alerts(op) and game.screen=="","fixed")
	while not game.end_day and not game.screen: game._process(0.125)
	print("Repaired day: ",f.d.time," s, stock ",op.inventory(),", water ",op.s.liters,", cash ",f.d.cash,", held ",op.held())
	check(game.end_day and f.d.rows[0].picked>1 and f.d.rows[1].picked>1 and op.inventory()==op.s.shifts[0].picked and f.d.cash==157200 and not op.held(),"repaired day")
	print("Estate scene: ",checks," checks, ",errors," failures")
	game.queue_free()
	await create_timer(0.12).timeout
	quit(1 if errors else 0)
