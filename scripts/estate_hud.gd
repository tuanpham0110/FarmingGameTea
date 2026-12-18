extends "res://scripts/fair_hud.gd"

const Builder = preload("res://scripts/builder.gd")
const STEPS = ["Đặt kho tre và nối đường từ cửa tới luống","Đặt ca đầu, chọn nhóm luống và cách hái","Đến quầy bà Hạnh và xem phiếu tại kho","Tưới bằng bơm, đóng van, xem cảnh báo rồi mở lại","Chốt ca và đối chiếu sổ công"]
var op:
	get: return f.ops
var selected_rows := [0,1,2]
var editing := ""
var message := ""
var candidate := "Lan"
var period := "Cả ngày"
var task := "pick"
var technique := 1
var variety := ""
var destination := ""
var budget:LineEdit
var fallback := true
var alt := true
var repeating := false
var preference := 1
var transfer_in := false
var urgent := false
var selected_shift := ""
var page_error:Label
var notice_tick := -1
var cached_alerts := []

func show_panel(name:String):
	if name=="site":
		super.show_panel("")
		panel = Builder.new()
		add_child(panel)
		panel.setup(self,g.focus_cell)
		g.focus_cell = null
		return
	super.show_panel(name)

func _draw():
	super._draw()
	if not g or g.screen!="" or not f.d.fair.active: return
	var q = op.s.quest
	var title = g.key("Quản lý")+"   Quản lý trang trại"
	if f.d.fair.quest.paid and not q.accepted: title = g.key("Quản lý")+"   Ngày đầu làm chủ trại"
	if op.held(): title += "   ·   Giữ "+money(op.held())
	var width = bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+34
	card(24,208,width,36,DEEP,12)
	txt(Vector2(41,231),title,15,MINT,true)
	var tick = int(f.d.time)*1000+op.revision
	if tick!=notice_tick:
		cached_alerts = op.Water.alerts(op)
		notice_tick = tick
	if cached_alerts:
		var alert = cached_alerts.front().text
		card(24,252,normal.get_string_size(alert,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+35,34,DEEP,11)
		txt(Vector2(41,274),alert,14,GOLD)

func prompt() -> Array:
	if g.near=="store": return ["Kho tre   ·   "+g.store_id,"Mở cửa kho",true]
	if g.near=="cargo": return ["Sọt chè · "+g.load_id,"Nhận tại chỗ",true]
	if g.near in ["recruit","farm_board"]: return ["Bảng tuyển dụng" if g.near=="recruit" else "Bảng điều hành","Quản lý ca",true]
	if op.s.claims.has(g.target): return ["Luống %d  ·  %s đang hái" % [g.target+1,op.s.claims[g.target].name],"Nhận bàn giao",true]
	return super.prompt()

func extra_panel(name:String) -> bool:
	if name not in ["manage","contract","team","stop","warehouse","receipts","network","handover","cargo","report","farmquest","store_list"]:
		return super.extra_panel(name)
	column.custom_minimum_size.x = 762
	match name:
		"manage": dashboard()
		"contract": contract()
		"team": team()
		"stop": stop()
		"warehouse": warehouse()
		"receipts": receipts()
		"store_list": stores()
		"network": network_status()
		"report": report()
		"farmquest": quest()
		"handover":
			var a = op.s.staff[op.s.claims[g.target].name]
			line("Bàn giao từ "+a.name,25,INK,true)
			line("Giữ %d%% tiến độ và cách hái hiện tại. Bắt đầu hái trong 8 giây để giữ lượt." % int(a.job.progress/a.job.duration*100))
			button("Tiếp quản luống",takeover,true)
		"cargo":
			line("Nhận sọt chè tại chỗ",24,INK,true)
			line("Chuyển cả lô từ người mang hoặc điểm tập kết vào gùi.")
			button("Nhận vào gùi",intercept,true)
	if message:
		line(message,16,RUST,true)
		message = ""
	return true

func takeover():
	if op.Crew.takeover(op,g.target):
		g.menu("")
		g.announce("Giữ "+g.key("Tương tác")+" để hái tiếp")

func intercept():
	g.announce("Đã nhận sọt" if op.Crew.intercept(op,g.load_id) else "Kiểm tra khoảng cách và chỗ trống")
	g.menu("")

func dashboard():
	line("Quản lý trang trại",26,INK,true)
	line("Khả dụng %s    ·    Giữ công %s    ·    Trong kho %s" % [money(f.available()),money(op.held()),mass(op.inventory())],18,INK,true)
	if f.d.fair.quest.paid or op.s.quest.accepted:
		button("Ngày đầu làm chủ trại"+("   ·   Đã nhận biển" if op.s.quest.reward else ""),g.menu.bind("farmquest"),true)
	for pair in [[["Xây tự do · "+g.key("Xây dựng"),"site"],["Công trình cũ","build"]],[["Tuyển và phân công","contract"],["Ca làm và đào tạo","team"]],[["Kho và phiếu nhập","store_list"],["Nước và điện","network"]],[["Sổ công và tồn kho","report"],["Sổ thu chi","book"]]]:
		var h = bar()
		for item in pair: button(item[0],g.menu.bind(item[1]),false,h)
	line("Đặt kho trước, làm đường từ cửa đến luống. Muốn bắt đầu ít vốn, đặt ca nửa ngày và bật tưới tay dự phòng.",16,MUTED)
	var problems = op.Water.alerts(op)
	if problems: button(problems[0].text+"   ·   Xem vị trí",locate.bind(problems[0].p))

func locate(p):
	g.focus_cell = Vector2i(p)
	g.menu("site")

func quest():
	var q = op.s.quest
	line("Ngày đầu làm chủ trại",25,INK,true)
	var flags = op.flags()
	for i in 5:
		line(("Xong  " if flags[i] else "%d   " % (i+1))+STEPS[i],17,MUTED if flags[i] else INK,true)
	if not q.accepted:
		line("Tùy chọn · Có thể hoàn thành qua nhiều ngày. Mọi việc trước đó đều được ghi nhận.",16,MUTED)
		button("Nhận nhiệm vụ",accept_farm,true)
	elif q.reward:
		line("Đặt biển “"+q.name+"” bằng B ở cổng, trong ba hàng sát dốc.",17)
	elif false not in flags:
		var title = LineEdit.new()
		title.placeholder_text = "Tên trang trại"
		title.max_length = 21
		title.text = q.name
		column.add_child(title)
		button("Nhận biển gỗ",reward.bind(title),true)
	else:
		var i = flags.find(false)
		var next = ["site","contract","store_list","network","report"][i]
		button("Mở mục liên quan",g.menu.bind(next),true)

func accept_farm():
	op.s.quest.accepted = true
	g.menu("farmquest")

func reward(edit):
	op.reward(edit.text)
	g.menu("farmquest")

func network_status():
	line("Điện và nước",25,INK,true)
	var power = op.Water.draws(op).size()*op.config.watts
	var capacity = op.objects("panel").filter(func(o):return o.on).size()*op.config.power
	line("Tải %d / %d  ·  %d béc chạy  ·  Đã dùng %s lít" % [power,capacity,op.s.cycles.size(),String.num(op.s.liters,1)],17)
	var list = scroll(285)
	for t in op.objects("tank"):
		line("%s  ·  %s / 120 lít  ·  %s" % [t.id,String.num(t.liters,1),"Nối giếng" if op.network.feed[t.id] else "Không nạp"],17,INK,true,list)
	for a in op.Water.alerts(op):
		button(a.text+"  ·  "+str(a.p),locate.bind(a.p),false,list)
	for o in op.objects("valve"):
		button("Van %s tại %s  ·  %s" % [o.id,str(o.p),"Đóng van" if o.on else "Mở lại"],switch_valve.bind(o.id),true,list)
	if not op.objects("tank"):
		line("Nối giếng vào đầu xanh của bể, đầu vàng sang bơm. Đưa dây từ tủ đến cạnh bơm. Béc và van đặt trên đường ống.",17,MUTED,false,list)
	line("Đóng bảng để chạy. Mỗi lượt 10 lít trong 5 giây. Bơm cần 2 đơn vị điện.",16,MUTED)
	button("Xem mạng tại vườn",locate.bind(Vector2i(-6,-3)),true)

func switch_valve(id):
	op.toggle(id)
	g.menu("network")

func option(parent,values:Array,index:int,fn:Callable,width:=150):
	var b = OptionButton.new()
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",15)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var bg = style(INK if state=="normal" else Color("276753"),9).duplicate()
		bg.content_margin_left = 10
		bg.content_margin_right = 8
		b.add_theme_stylebox_override(state,bg)
	b.add_theme_color_override("font_color",PAPER)
	for v in values: b.add_item(str(v))
	b.selected = index
	b.custom_minimum_size = Vector2(width,40)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.item_selected.connect(fn)
	parent.add_child(b)
	return b

func choose_name(i):
	candidate = op.config.workers.keys()[i]
	task = op.config.workers[candidate].job
	g.menu("contract")

func choose_period(i):
	period = op.config.shifts.keys()[i]
	g.menu("contract")

func flag(b,text,field):
	b.text = text+(" · Có" if get(field) else " · Không")
	b.add_theme_font_size_override("font_size",14)
	b.pressed.connect(toggle_option.bind(b,text,field))

func toggle_option(b,text,field):
	set(field,not get(field))
	b.text = text+(" · Có" if get(field) else " · Không")

func quick():
	selected_rows = [0,1,2]
	technique = 1
	variety = ""
	fallback = true
	task = op.config.workers[candidate].job
	g.menu("contract")

func toggle_row(i,b):
	if i in selected_rows: selected_rows.erase(i)
	else: selected_rows.append(i)
	b.text = ("✓ " if i in selected_rows else "")+str(i+1)

func contract():
	var spec = op.config.workers[candidate]
	var terms = op.Crew.terms(op,candidate,period)
	var h = bar()
	option(h,op.config.workers.keys(),op.config.workers.keys().find(candidate),choose_name)
	option(h,op.config.shifts.keys(),op.config.shifts.keys().find(period),choose_period)
	button("Tự chăm 3 luống",quick,false,h)
	var day = floori(terms.start/f.c.day_seconds)+1
	line("%s · %s m/s · Mang %s · %s cả ngày" % [spec.role,String.num(spec.speed,1),mass(op.Crew.capacity(op,op.s.staff[candidate]) if op.s.staff.has(candidate) else spec.carry),money(spec.wage)],16,MUTED)
	line("Ngày %d   %s – %s   ·   %s   ·   Giữ %s" % [day,clock_text(terms.start,day),clock_text(terms.end,day),"Nghỉ 12:00 – 13:00" if period=="Cả ngày" else "Nửa ngày",money(terms.wage)],17,INK,true)
	line("Chọn luống   ·   Khu A 1–3     Khu B 4–6     Khu C 7–9",15,MUTED)
	h = bar()
	for i in f.d.rows.size():
		var b = button(("✓ " if i in selected_rows else "")+str(i+1),Callable(),false,h)
		b.pressed.connect(toggle_row.bind(i,b))
	h = bar()
	var roles = ["pick","care","haul"]
	option(h,["Hái chính","Chăm chính","Vận chuyển"],roles.find(task),func(i):task=roles[i])
	var varieties = [""]+f.rules.varieties.keys()
	option(h,["Mọi giống"]+f.rules.varieties.keys(),varieties.find(variety),func(i):variety=varieties[i])
	option(h,f.rules.methods.map(func(m):return m.name),technique,func(i):technique=i)
	h = bar()
	var stores = [""]
	for o in op.objects("store"): stores.append(o.id)
	if not destination in stores: destination = ""
	option(h,["Kho gần vườn"]+stores.slice(1),stores.find(destination),func(i):destination=stores[i])
	option(h,["Ưu tiên 1","Ưu tiên 2","Ưu tiên 3"],preference-1,func(i):preference=i+1)
	flag(button("",Callable(),false,h),"Kho thay thế","alt")
	flag(button("",Callable(),false,h),"Tưới tay","fallback")
	h = bar()
	flag(button("",Callable(),false,h),"Lặp mỗi ngày","repeating")
	line("Trần tổng tiền công (đ)",15,MUTED,false,h)
	budget = number(120000,175)
	budget.max_length = 9
	h.add_child(budget)
	line("Khả dụng %s. Ca đã bắt đầu sẽ được xếp vào ngày mai. Ca lặp dừng khi hết ngân sách." % money(f.available()),15,MUTED)
	page_error = line("",15,RUST)
	button("Ký ca · "+money(terms.wage),sign_contract,true)

func sign_contract():
	if g.screen!="contract": return
	var result = op.Crew.contract(op,candidate,period,selected_rows,technique,destination,
		{"manual":fallback,"role":task,"alternate":alt,"variety":variety,"priority":preference,"repeat":repeating,"budget":parsed(budget)})
	if result=="ok": g.menu("team")
	else: page_error.text = result

func team():
	line("Ca làm   /   Giữ "+money(op.held()),24,INK,true)
	var list = scroll(352)
	for a in op.s.staff.values():
		line("%s   ·   %s   ·   %d kinh nghiệm   ·   %s" % [a.name,a.activity,a.xp,mass(op.Crew.capacity(op,a))],17,INK,true,list)
		if a.wait: button(a.wait+"  ·  Xem",locate.bind(a.pos.round()),false,list)
		var h = bar(list)
		for k in ["quick","strong"]:
			var b = button(("Hái 100% → 90% thời gian" if k=="quick" else "Mang %d → %d kg" % [op.config.workers[a.name].carry/1000,op.config.workers[a.name].carry/1000+1])+(" · Đã học" if a[k] else " · 2 điểm"),train.bind(a.name,k),false,h)
			b.disabled = a[k] or a.xp<2 or a.shift!=""
	for sh in op.s.shifts:
		if sh.reason: line(sh.reason,16,RUST,false,list)
		if sh.status in ["active","booked"]:
			button("%s · %s · %s · %s   /   %s" % [sh.name,sh.period,str(sh.rows.map(func(i):return i+1)),money(sh.wage),"Hủy trước ca" if sh.status=="booked" else "Kết thúc sớm"],confirm_stop.bind(sh.id),false,list)
	button("Đặt thêm ca",g.menu.bind("contract"),true)

func train(name,skill):
	op.Crew.train(op,name,skill)
	g.menu("team")

func confirm_stop(id):
	selected_shift = id
	g.menu("stop")

func stop():
	for sh in op.s.shifts:
		if sh.id==selected_shift:
			line("Xác nhận ca của "+sh.name,24,INK,true)
			line(("Hủy trước ca, giải phóng " if sh.status=="booked" else "Đang trong ca, phải trả đủ ")+money(sh.wage),18,RUST)
			button("Xác nhận",end_shift.bind(sh),true)

func end_shift(sh):
	op.Crew.settle(op,sh,true)
	g.menu("team")

func stores():
	line("Kho tre   /   "+mass(op.inventory()),24,INK,true)
	var list = scroll(312)
	for o in op.objects("store"):
		button("%s   ·   %s tồn   ·   %s đang giữ   ·   Tìm cửa kho" % [o.id,mass(op.stock(o)),mass(op.reserved(o.id))],locate.bind(op.door(o)),false,list)
	if not op.objects("store"):
		line("Dựng kho tre 60.000 đ ở sân vườn bằng B. Sau đó tới cửa kho và nhấn E.",17,MUTED,false,list)
	button("Xem phiếu nhập",g.menu.bind("receipts"),true)

func receipts():
	line("Phiếu nhập   /   Hạng hiện tại",24,INK,true)
	var list = scroll(345)
	for i in range(op.s.receipts.size()-1,-1,-1):
		var e = op.s.receipts[i]
		var day = floori(e.at/f.c.day_seconds)+1
		var l = e.lot
		if l.by in op.s.staff: op.s.quest.flags.receipt = true
		var q = f.Q.assess(l,f.d.time)
		line("%s   ·   %s   ·   Ngày %d, %s   ·   %s   ·   %s" % [e.id,e.store,day,clock_text(e.at,day),mass(op.grams(l)),f.Q.display(q.score) if q else "Giá cũ"],17,INK,true,list)
		line("Lô %s   ·   %s   ·   Hái %s   ·   Nhập %s" % [l.id,l.get("variety","Mây Sớm"),"Bạn" if l.by=="farmer" else l.by,e.carrier],15,MUTED,false,list)
	if not op.s.receipts: line("Chưa có chuyến nhập.",17,MUTED,false,list)

func warehouse():
	var o = op.s.objects[g.store_id]
	line("%s    ·    Tồn %s    ·    Trống %s    ·    Đặt chỗ %s" % [o.id,mass(op.stock(o)),mass(op.space(o)),mass(op.reserved(o.id))],19,INK,true)
	var h = bar()
	button("Rút vào gùi",warehouse_mode.bind(false),not transfer_in,h)
	button("Nhập từ gùi",warehouse_mode.bind(true),transfer_in,h)
	button("Sắp xuống hạng",toggle_urgent,urgent,h)
	button("Phiếu nhập",g.menu.bind("receipts"),false,h)
	var list = scroll(248)
	for l in (f.d.bag if transfer_in else o.stock):
		var drop = f.Q.drop_at(l,f.d.time)
		if urgent and (drop<0 or drop-f.d.time>120): continue
		describe(l,list,f.d.time)
		h = bar(list)
		var field = number(l.qty)
		h.add_child(field)
		line("g" if l.kind=="fresh" else "gói",16,INK,true,h)
		button("Nhập" if transfer_in else "Rút",move_lot.bind(l.id,field),true,h)
		if not transfer_in: button("Bỏ giữ" if l.get("marked") else "Giữ cho đơn",mark.bind(l),false,h)
		list.add_child(HSeparator.new())
	h = bar()
	button("Rút 4 kg chưa giữ",withdraw,false,h)
	button("Nâng kho · 90.000 đ",upgrade_store,false,h).disabled = o.level>0
	var others = op.objects("store").filter(func(item):return item.id!=o.id)
	if others:
		var target = others[0]
		button("Đổi các chuyến đang tới sang "+target.id,reroute.bind(target.id))
	page_error = line("Chè trong kho vẫn giảm độ tươi. Bộ lọc hiển thị lô xuống hạng trong 120 giây.",15,MUTED)

func reroute(target):
	if op.reroute(g.store_id,target): g.menu("warehouse")
	else: page_error.text = "Kho đích không đủ chỗ."

func mark(l):
	l.marked = not l.get("marked",false)
	g.menu("warehouse")

func upgrade_store():
	if op.upgrade(g.store_id): g.menu("warehouse")
	else: page_error.text = "Cần 90.000 đ khả dụng."

func withdraw():
	if op.withdraw_batch(g.store_id): g.menu("warehouse")
	else: page_error.text = "Cần 4 kg chè tươi chưa giữ và 4 kg chỗ trống trong gùi."

func warehouse_mode(on):
	transfer_in = on
	g.menu("warehouse")

func toggle_urgent():
	urgent = not urgent
	g.menu("warehouse")

func move_lot(id,field):
	var result = op.transfer(g.store_id,id,parsed(field),transfer_in)
	if result=="ok": g.menu("warehouse")
	else: page_error.text = result

func report():
	line("Sổ công   /   Tồn kho "+mass(op.inventory()),24,INK,true)
	var list = scroll(355)
	for i in range(op.s.shifts.size()-1,-1,-1):
		var sh = op.s.shifts[i]
		if sh.status=="cancel": continue
		var a = op.s.staff[sh.name]
		if sh.status=="paid": op.s.quest.flags.review = true
		var status = "Trả "+money(sh.wage) if sh.paid else "Giữ "+money(sh.wage)
		line("Ngày %d   ·   %s   ·   %s   ·   %s   ·   %d việc" % [floori(sh.start/f.c.day_seconds)+1,sh.name,sh.period,status,sh.tasks],17,INK,true,list)
		line("Hái %s  ·  Chuyển %s  ·  Tồn %s  ·  Tưới tay %d L  ·  Mạng chung %d L" % [mass(sh.picked),mass(sh.moved),mass(sh.get("inventory",op.inventory())),sh.water,sh.get("auto_water",op.s.liters-sh.get("water_start",op.s.liters))],15,MUTED,false,list)
		for reason in sh.wait:
			button("%s   ·   %d s   ·   Xem vị trí" % [reason,roundi(sh.wait[reason])],locate.bind(sh.get("places",{}).get(reason,a.pos.round())),false,list)
		if sh.reason: line(sh.reason,16,RUST,false,list)
	if not op.s.shifts: line("Chưa có ca làm.",17,MUTED,false,list)
	line("Khối lượng chuyển là hàng đã hái. Mức dùng nước mạng chung có thể trùng giữa các ca.",15,MUTED)

func summary():
	if not op.s.shifts and not op.s.objects:
		super.summary()
		return
	column.custom_minimum_size.x = 762
	var sales = 0
	var assets = 0
	var wages = 0
	var costs = 0
	var refund = 0
	var estimate = 0
	for tx in f.d.ledger:
		if tx.day!=f.d.day or tx.details.has("fixture"): continue
		if tx.details.has("refund"): refund += tx.value
		elif tx.value>0: sales += tx.value
		elif tx.details.has("wage"): wages -= tx.value
		elif tx.details.has("supply") or tx.details.has("batch"): costs -= tx.value
		else: assets -= tx.value
	for o in op.objects("store"):
		for lot in o.stock: estimate += f.value(lot,lot.qty)
	var waiting = 0
	for item in op.s.loads.values(): waiting += op.grams(item.lot)
	var dry = []
	var ready = []
	for i in f.d.rows.size():
		if op.Water.needed(op,i): dry.append(i+1)
		elif f.d.rows[i].due==0: ready.append(i+1)
	line("Chốt sổ ngày %d" % f.d.day,25,INK,true)
	line("Bán hàng %s   ·   Mua công trình %s   ·   Hoàn %s" % [money(sales),money(assets),money(refund)])
	line("Lương đã trả %s   ·   Giữ %s   ·   Vật tư và chế biến %s" % [money(wages),money(op.held()),money(costs)])
	line("Tồn kho %s   ·   Dự thu %s   ·   Khả dụng %s" % [mass(op.inventory()),money(estimate),money(f.available())],17,INK,true)
	line("Chờ nhập %s   ·   Mai cần tưới %s   ·   Có búp %s" % [mass(waiting),str(dry) if dry else "—",str(ready) if ready else "—"],16,MUTED)
	button("Xem sổ công theo ca",g.menu.bind("report"))
	button("Cảnh báo điện và nước",g.menu.bind("network"))
	if g.end_day or f.cycles()>=2:
		if not g.end_day:
			line("Chốt sớm chạy hết phần ngày còn lại, kể cả công việc và trả lương. Chè trong kho và gùi có thể xuống hạng. Đơn trước trưa có thể hết hạn.",16,RUST)
		else:
			line("Ngày mai · "+f.d.fair.forecast[1]+"   ·   Xem phiếu từng lô ở cửa kho hoặc trong Quản lý trang trại.",16,MUTED)
		button("Chốt sổ và sang ngày",g.finish_day,true)
	else:
		line("Có thể chốt sớm sau hai vụ.",16,MUTED)
