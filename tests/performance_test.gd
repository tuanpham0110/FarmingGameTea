extends SceneTree

func _init():
	run.call_deferred()

func run():
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var game = preload("res://main.tscn").instantiate()
	game.testing = true
	root.add_child(game)
	game.set_process(false)
	var f = game.farm
	var op = f.ops
	print("GPU ",RenderingServer.get_video_adapter_name()," window ",DisplayServer.window_get_size()," viewport ",root.size," VSync mode ",DisplayServer.window_get_vsync_mode())
	for n in [0,3,10]:
		f.reset()
		f.d.fair.manual = true
		f.join()
		f.record("Kịch bản đo",1000000)
		op.build("store",[Vector2i(-5,5)],2)
		var id = op.objects("store")[0].id
		op.upgrade(id)
		f.d.player.x = 0
		f.d.player.z = 5.6
		f.d.player.pitch = 0.47
		f.d.player.zoom = 7
		for i in n:
			var nickname = ["Lan","Sơn","Tâm"][i%3]
			var key = nickname if i<3 else nickname+str(i)
			if i>=3: op.config.workers[key] = op.config.workers[nickname].duplicate()
			var err = op.Crew.contract(op,key,"Cả ngày",[0,1,2,3,4,5],1,id)
			if err!="ok":
				push_error(err)
				quit(1)
				return
			op.s.staff[key].pos = Vector2(i%5-2,-8-floori(i/5.0))
		var times = []
		var cpu = 0
		for i in 210:
			var start = Time.get_ticks_usec()
			game._process(1.0/60)
			var work = Time.get_ticks_usec()-start
			await RenderingServer.frame_post_draw
			if i>=30:
				times.append(Time.get_ticks_usec()-start)
				cpu += work
		times.sort()
		var avg = float(times.reduce(func(a,b):return a+b,0))/times.size()/1000
		print("%d staff, mean %.2f ms, %.1f fps, p95 %.2f ms, gameplay CPU %.3f ms" % [n,avg,1000/avg,times[170]/1000.0,cpu/180000.0])
	game.queue_free()
	await create_timer(0.1).timeout
	quit()
