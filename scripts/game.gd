extends Node3D

const Village = preload("res://scripts/estate_view.gd")
const DEFAULT_KEYS = {"Tiến":KEY_W,"Lùi":KEY_S,"Trái":KEY_A,"Phải":KEY_D,"Chạy":KEY_SHIFT,
	"Tương tác":KEY_E,"Tay hái":KEY_1,"Bình tưới":KEY_2,"Gùi":KEY_TAB,"Xây dựng":KEY_B,
	"Bản đồ":KEY_M,"Sổ":KEY_J,"Cách hái":KEY_Q,"Luống":KEY_G,"Lịch":KEY_C,"Quản lý":KEY_F}
const PANELS = {"Gùi":"bag","Bản đồ":"map","Xây dựng":"build","Sổ":"book"}
var farm = preload("res://scripts/farm.gd").new()
var saves = preload("res://scripts/saves.gd").new()
var village = Village.new()
var hud = preload("res://scripts/estate_hud.gd").new()
var audio = preload("res://scripts/sound.gd").new()
var keys = DEFAULT_KEYS.duplicate()
var one_click := false
var hints := true
var rebind := ""
var screen := ""
var store_id := ""
var load_id := ""
var focus_cell = null
var target := -1
var near := ""
var tool := 1
var holding := false
var by_mouse := false
var continuous := false
var used_row := -1
var watering := 0.0
var note := ""
var note_time := 0.0
var receipt := ""
var quote_text := ""
var testing := false
var end_day := false
var inputs_locked := false
var last_ready := false
var pref = ConfigFile.new()

func _ready():
	add_child(village)
	village.setup()
	add_child(audio)
	village.audio = audio
	if not testing and pref.load("user://settings.cfg")==OK:
		var saved_keys = pref.get_value("input","keys",{})
		for action in saved_keys:
			if not keys.has(action): continue
			var previous = keys.find_key(saved_keys[action])
			if previous!=null:
				keys[previous] = keys[action]
			keys[action] = saved_keys[action]
		one_click = pref.get_value("input","tap",false)
		hints = pref.get_value("input","hints",true)
		audio.muted = pref.get_value("input","muted",false)
	var layer = CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.setup(self)
	if not testing and saves.restore(farm):
		announce("Đã phục hồi bản dự phòng" if saves.recovered else "Đã tải lại lần lưu gần nhất")
	refresh()
	menu("")

func preferences():
	if testing:
		return
	pref.set_value("input","keys",keys)
	pref.set_value("input","tap",one_click)
	pref.set_value("input","hints",hints)
	pref.set_value("input","muted",audio.muted)
	pref.save("user://settings.cfg")

func key(action:String) -> String:
	return OS.get_keycode_string(keys[action])

func announce(msg:String):
	note = msg
	note_time = 2.75

func refresh():
	stop_use()
	watering = 0
	end_day = false
	audio.bird_at = farm.d.time+2
	audio.foot_at = 0
	tool = 1
	last_ready = not farm.d.machine.is_empty() and farm.remaining()==0
	village.hero.root.rotation.y = farm.d.player.yaw
	village.sync(farm,0,Vector2.ZERO,-1,tool,false,0)
	find_near()

func menu(name:String):
	if name=="" and end_day:
		name = "summary"
	stop_use()
	continuous = false
	rebind = ""
	screen = name
	farm.paused = not screen.is_empty()
	if not testing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if farm.paused else Input.MOUSE_MODE_CAPTURED
	inputs_locked = true
	village.sync(farm,0,Vector2.ZERO,target,tool,name=="build",watering)
	hud.show_panel(screen)
	hud.queue_redraw()

func back():
	match screen:
		"":
			menu("pause")
		"settings","reset","load","quit":
			menu("pause")
		"summary":
			if not end_day:
				menu("book")
		_:
			menu("")

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not testing and screen=="":
		menu("pause")

func _input(event):
	if screen=="site" and hud.panel and hud.panel.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		if event.echo:
			return
		var k = event.keycode
		if not rebind.is_empty():
			if event.pressed:
				if k!=KEY_ESCAPE:
					var other = keys.find_key(k)
					if other!=null:
						keys[other] = keys[rebind]
					keys[rebind] = k
					preferences()
				menu("settings")
				get_viewport().set_input_as_handled()
			return
		if k==KEY_ESCAPE and event.pressed:
			back()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and farm.d.fair.active and screen=="" and k in [keys["Quản lý"],keys["Xây dựng"]]:
			menu("site" if k==keys["Xây dựng"] else "manage")
			get_viewport().set_input_as_handled()
			return
		if event.pressed:
			for a in PANELS:
				if k==keys[a] and (screen=="" or screen==PANELS[a]):
					menu(PANELS[a] if screen=="" else "")
					get_viewport().set_input_as_handled()
					return
		if farm.paused:
			return
		if event.pressed and farm.d.fair.active:
			if k==keys["Cách hái"]:
				stop_use()
				farm.method((farm.d.fair.method+1)%3)
				announce(farm.rules.methods[farm.d.fair.method].name)
				return
			if k==keys["Lịch"] or k==keys["Luống"]:
				if k==keys["Luống"] and target<0:
					announce("Đến gần luống nhà trước khi đổi giống")
				else:
					menu("calendar" if k==keys["Lịch"] else "crop")
				get_viewport().set_input_as_handled()
				return
		if event.pressed and (k==keys["Tay hái"] or k==keys["Bình tưới"]):
			stop_use()
			continuous = false
			tool = 1 if k==keys["Tay hái"] else 2
		if k==keys["Tương tác"]:
			if event.pressed:
				use(false)
			elif not one_click and not by_mouse:
				stop_use()
	if farm.paused:
		return
	var p = farm.d.player
	if event is InputEventMouseMotion and not testing:
		p.yaw -= event.relative.x*0.0031
		p.pitch = clampf(p.pitch+event.relative.y*0.0025,-0.08,1.04)
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				continuous = not one_click and not inputs_locked and near in ["","row"]
				used_row = target
				use(true)
			else:
				continuous = false
				if by_mouse and not one_click:
					stop_use()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			p.zoom = clampf(p.zoom+(0.5 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -0.5),2.4,8.4)

func stop_use():
	holding = false
	farm.cancel()

func position2() -> Vector2:
	return Vector2(farm.d.player.x,farm.d.player.z)

func find_near():
	var pos = position2()
	near = ""
	target = -1
	var best = 2.42
	var look = Vector2(-sin(farm.d.player.yaw),-cos(farm.d.player.yaw))
	var spots = {"well":Village.WELL,"market":Village.MARKET,"dryer":Village.DRYER,"sprinkler":Village.WATER,"land":Village.LAND}
	if farm.d.fair.active:
		spots.merge(Village.NEIGHBORS)
		spots.merge(Village.BOARDS)
		if pos.distance_to(Village.MARKET)<2.5: farm.ops.s.quest.flags.market = true
		for obj in farm.ops.objects("store"):
			if pos.distance_to(Vector2(farm.ops.door(obj)))<1.49:
				store_id = obj.id
				near = "store"
				return
		for l in farm.ops.s.loads.values():
			var point = Vector2(l.p) if not l.carrier else farm.ops.s.staff[l.carrier].pos
			if pos.distance_to(point)<1.03:
				load_id = l.lot.id
				near = "cargo"
				return
	for id in spots:
		if id in ["sprinkler","land"] and farm.d.owned.has(id):
			continue
		var delta = spots[id]-pos
		var dist = delta.length()-look.dot(delta.normalized())*0.32
		if dist<best:
			best = dist
			near = id
	for i in farm.d.rows.size():
		var offset = village.row_pos(i)-pos
		offset.x -= clampf(offset.x,-2.45,2.45)
		var dist = offset.length()-look.dot(offset.normalized())*0.46
		if dist<best:
			best = dist
			near = "row"
			target = i

func use(mouse:bool):
	if inputs_locked or screen!="" or watering>0:
		return
	if holding:
		if one_click:
			stop_use()
		return
	match near:
		"farm_board","recruit":
			menu("manage")
		"store":
			menu("warehouse")
		"cargo":
			menu("cargo")
		"lanh","phuc","binh":
			menu("neighbor")
		"row":
			if farm.ops.s.claims.has(target):
				menu("handover")
				return
			if (mouse and tool==2) or (not mouse and (farm.d.rows[target].due<0 or (farm.d.rows[target].due>0 and farm.speed(farm.d.rows[target])<1))):
				var result = farm.water(target)
				if result=="ok":
					watering = 0.72
					audio.play("water")
					announce("Đã tưới luống %d  ·  Còn %d lượt nước" % [target+1,farm.d.water])
				else:
					announce(result)
			elif farm.d.rows[target].due==0:
				tool = 1
				by_mouse = mouse
				holding = true
				progress_pick(0)
			else:
				announce("Chờ ra búp" if farm.d.rows[target].due>0 else "Dùng bình tưới hoặc nhấn "+key("Tương tác"))
		"well":
			farm.refill()
			audio.play("water")
			announce("Đầy bình  ·  %d lượt tưới" % farm.d.water)
		"market":
			menu("market")
		"dryer":
			menu("machine" if farm.d.owned.has("dryer") else "build")
		"land","sprinkler":
			menu("build")
		_:
			announce("Hãy đến gần hơn")

func progress_pick(dt:float):
	if target<0 or (farm.picking>=0 and farm.picking!=target):
		stop_use()
		return
	var result = farm.pick(target,dt)
	if result=="":
		return
	stop_use()
	if result=="ok":
		audio.play(["pluck","leaves","snip"][farm.d.fair.method])
		announce("+ "+hud.mass(farm.d.bag.back().qty)+" chè tươi"+("  ·  Béc đang tưới" if farm.irrigated(target) else ""))
	else:
		announce(result)

func move_player(dir:Vector2,dt:float) -> Vector2:
	var p = farm.d.player
	var v = dir.rotated(-p.yaw)
	var pos = position2()
	if farm.ops.at("road",Vector2i(pos.round())): v *= farm.ops.config.road_bonus
	if village.allowed(pos+Vector2(v.x*dt,0)):
		pos.x += v.x*dt
	if village.allowed(pos+Vector2(0,v.y*dt)):
		pos.y += v.y*dt
	p.x = pos.x
	p.z = pos.y
	return v

func _process(dt):
	if screen!="":
		return
	inputs_locked = false
	dt = minf(dt,0.125)
	note_time = maxf(0,note_time-dt)
	watering = maxf(0,watering-dt)
	var dir = Vector2(int(Input.is_key_pressed(keys["Phải"]))-int(Input.is_key_pressed(keys["Trái"])),
		int(Input.is_key_pressed(keys["Lùi"]))-int(Input.is_key_pressed(keys["Tiến"]))).normalized()
	var running = Input.is_key_pressed(keys["Chạy"])
	if dir.length()>0:
		stop_use()
	var motion = move_player(dir*(farm.c.run if running else farm.c.walk),dt)
	find_near()
	if continuous and not holding and watering<=0:
		if dir.length()>0:
			used_row = -1
		elif target>=0 and target!=used_row:
			used_row = target
			use(true)
	var activity = "Đi lại" if dir.length()>0 else ("Hái chè" if holding else ("Tưới chè" if watering>0 else "Nghỉ ngơi"))
	var deadline = farm.d.fair.quest.deadline
	var closed = farm.advance(dt,activity)
	if deadline>0 and farm.d.fair.quest.deadline==0:
		announce("Đã quá trưa · Giữ nguyên chè, nhận lại từ 13:00")
	audio.outdoors(farm,position2().distance_to(Village.NEIGHBORS.binh))
	if holding:
		progress_pick(dt)
	var finished = not farm.d.machine.is_empty() and farm.remaining()==0
	if finished and not last_ready:
		announce("Mẻ trà đã xong  ·  Về máy để nhận")
		audio.play("coins")
	last_ready = finished
	audio.tick(farm.d.time,dir.length()>0,running)
	village.sync(farm,dt,motion,target,tool,false,watering)
	hud.queue_redraw()
	if closed:
		end_day = true
		menu("summary")

func buy(id:String):
	var result = farm.buy(id)
	if result=="ok":
		audio.play("build")
		if id=="land" or id=="dryer":
			village.sync(farm,0,Vector2.ZERO,-1,tool,false,0)
			if not village.allowed(position2()):
				farm.d.player.z = 4.0
		announce("Đã mua "+farm.NAMES[id]+"  ·  Còn "+hud.money(farm.d.cash))
		find_near()
	else:
		announce(result)
	menu("")

func sell(g:int,n:int):
	if screen!="market":
		return
	var result = farm.sell(g,n)
	if result!="ok":
		announce(result)
		menu("")
		return
	audio.play("coins")
	receipt = ""
	if g:
		receipt += "Chè tươi     %s  ×  %s/kg     =     %s\n" % [hud.mass(g),hud.money(farm.c.fresh_per_kg),hud.money(farm.quote(g,0))]
	if n:
		receipt += "Trà xanh     %d gói  ×  %s     =     %s\n" % [n,hud.money(farm.c.pack_price),hud.money(farm.quote(0,n))]
	quote_text = "Chè cháu tự sao à? Để cô pha một ấm, mời mấy bác ngoài chợ thử xem." if n else ("Sáu cân tròn. Cô gửi cháu sáu mươi nghìn. Chiều cô còn cân chuyến nữa đấy." if g==6000 else "Cô cân xong rồi. Lần tới lại ghé nhé!")
	menu("receipt")

func machine_action():
	var start = farm.d.machine.is_empty()
	var result = farm.start() if start else farm.collect()
	if result=="ok":
		audio.play("build" if start else "leaves")
		result = "Đã nạp chè  ·  Máy đang chạy" if start else "Đã nhận %d gói trà xanh" % farm.c.dryer.output
	announce(result)
	menu("")

func finish_day():
	if farm.next_day():
		end_day = false
		announce("Ngày %d  ·  Đã tự lưu" % farm.d.day if saves.save(farm) else "Lỗi tự lưu · Hãy lưu thủ công")
		menu("")
