extends "res://scripts/hud.gd"

var choice := ""
var machine_ids := []
var lot_fields := {}
var label_total:Label
var confirm_sale:Button
var grams:LineEdit
var price:LineEdit
var dialogue:Label
var offer_rev := 0
var machine_quote:Label
var start_button:Button

func objective() -> Array:
	if not f.d.fair.active:
		if f.invited():
			return ["Bà Hạnh mời dự Chợ phiên",g.Village.MARKET,"Bà Hạnh"]
		return super.objective()
	var q = f.d.fair.quest
	if q.paid:
		return super.objective()
	if f.eligible()>=2000 and q.deadline>0:
		return ["Đủ chè đặc sản · Đến quầy cân",g.Village.MARKET,"Bà Hạnh"]
	if f.eligible()>=1200 and f.eligible()<2000 and q.deadline>0 and f.Homes.amount(f.d.fair.homes.lanh)>=2000-f.eligible():
		var missing = 2000-f.eligible()
		return ["Bù %d g · %s hoặc trồng thêm" % [missing,money(missing*16)],g.Village.NEIGHBORS.lanh,"Bà Lành"]
	if f.weight()>4200:
		return ["Bán bớt tại quầy cân",g.Village.MARKET,"Bà Hạnh"]
	var goal = ["",g.key("Luống")+" đổi giống · "+g.key("Lịch")+" xem dự báo",g.key("Luống")+" so cách hái · Xem phiếu cân","Giao 2 kg Ngọc Sương A/S" if q.deadline else g.key("Lịch")+" nhận đơn đặc sản"]
	return [goal[f.quest_step()],Vector2(-3.6,0),"Vườn chè"]

func prompt() -> Array:
	if not f.d.fair.active:
		return super.prompt()
	if g.near in g.Village.NEIGHBORS:
		return [f.rules.homes[g.near].name+"  ·  "+f.rules.homes[g.near].variety,"Hỏi mua",true]
	if g.target<0:
		return super.prompt()
	var r = f.d.rows[g.target]
	var info = f.harvest_info(g.target)
	var title = "%02d  ·  %s  ·  %d g" % [g.target+1,r.variety,info.qty]
	if r.due<0:
		return [title,"Tưới  ·  %s đổi giống" % g.key("Luống"),true]
	if r.due>0:
		if f.speed(r)<1:
			return [title,"Tưới bù  ·  Chậm 15%",true]
		return [title,"Đủ ẩm  ·  Còn %d giây" % ceili(r.due-f.d.time),false]
	var enough = f.c.basket_g-f.weight()>=info.qty
	return [title+"  ·  "+f.Q.assess(info,f.d.time).grade,
		"%s  ·  %s s" % [info.method,str(info.seconds).replace(".0","").replace(".",",")] if enough else "Gùi thiếu chỗ",enough]

func _draw():
	super._draw()
	if not f or not f.d.fair.active: return
	if g.screen=="map":
		for id in g.Village.NEIGHBORS:
			var p = map_pt(g.Village.NEIGHBORS[id])
			draw_circle(p,6,INK)
			txt(p+Vector2(-104 if p.x<640 else 14,5),f.rules.homes[id].name,16,INK,true)
		return
	if g.screen!="": return
	var q = f.d.fair.quest
	var timer = "Đã giao đơn" if q.paid else f.session()
	if q.deadline>0 and not q.paid:
		timer = "Còn %d s" % ceili(q.deadline-f.d.time)
	card(24,160,282,39,DEEP,12)
	txt(Vector2(41,185),"%s  Lịch   ·   %s   ·   %s" % [g.key("Lịch"),f.rules.seasons[f.season(f.d.day)],timer],15,GOLD,true)
	if g.target>=0:
		var l = f.harvest_info(g.target)
		var data = "%s Hái  ·  %s Giống  ·  Trống %s" % [g.key("Cách hái"),g.key("Luống"),mass(f.c.basket_g-f.weight())]
		if f.d.rows[g.target].due==0:
			data += "  ·  "+money(f.value(l,l.qty))
		card(350,647,315,44,DEEP,12)
		var px = 13 if bold.get_string_size(data,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x<305 else 12
		txt(Vector2(350,674),data,px,PAPER,true,315,HORIZONTAL_ALIGNMENT_CENTER)

func extra_panel(name:String) -> bool:
	if name=="invite":
		line("Lời mời của bà Hạnh",27,INK,true)
		line("“Chợ phiên đang tìm 2 kg Ngọc Sương hạng A trở lên. Cháu thử trồng nhé?”",19,RUST)
		line("Nhận một cây Ngọc Sương và một cây Đồi Đỏ. Chè hái từ nay tính giá theo hạng và độ tươi. Hàng cũ giữ giá. Lựa chọn này được lưu cùng vườn.",17)
		button("Tham gia Chợ phiên",join_fair,true)
		button("Để sau",g.back)
		return true
	if not f.d.fair.active: return false
	if name not in ["calendar","market","bag","crop","confirm_seed","seed_shop","neighbor","lots","fair_receipt","machine","order"]:
		return false
	column.custom_minimum_size.x = 760
	match name:
		"calendar","order": calendar(name=="order")
		"market": market()
		"bag": lots(false)
		"lots": lots(true)
		"fair_receipt": fair_receipt()
		"crop": crop()
		"confirm_seed": confirm_seed()
		"seed_shop": seed_shop()
		"neighbor": neighbor()
		"machine": machine()
	return true

func join_fair():
	if f.join():
		g.audio.play("coins")
		g.menu("calendar")

func deadline_text() -> String:
	var q = f.d.fair.quest
	if q.paid: return "Đã giao · Đã nhận 40.000 đ"
	if q.deadline:
		return "Trước 12:00 "+("hôm nay" if q.deadline<=f.d.day*f.c.day_seconds else "ngày mai")+" · Còn %d giây" % ceili(q.deadline-f.d.time)
	if q.retry: return "Đơn quá hạn · Giữ nguyên hàng · Nhận lại vào phiên tiếp theo"
	return "Chưa nhận đơn · Nhận muộn sẽ hẹn trưa hôm sau"

func calendar(at_market:bool):
	f.d.fair.quest.calendar = true
	var q = f.d.fair.quest
	line("Chén trà đầu mùa     /     "+f.session(),25,INK,true)
	line("Ngày %d · %s · %s      /      Mai · %s · %s" % [f.d.day,f.rules.seasons[f.season(f.d.day)],f.weather(),f.rules.seasons[f.season(f.d.day+1)],f.d.fair.forecast[1]],18,INK,true)
	line("Phiên sáng 05:30 – 12:00     ·     Phiên chiều 13:00 – 18:00     ·     Quầy thường cả ngày",16,MUTED)
	line("Mưa tưới luống khô. Nắng gắt làm cây chậm 15% và mất 10 sức khỏe. Tưới bù một lần để phục hồi.",15,MUTED)
	if not q.paid:
		var steps = ["Nhận hai cây giống · %s tại luống để đổi giống · Xem dự báo" % g.key("Luống"),"So sánh cách hái ở luống · Mở phiếu cân trong gùi","Giao bà Hạnh 2.000 g Ngọc Sương A/S · Nhận trọn 40.000 đ"]
		for i in 3:
			var done = [q.changed and q.calendar,q.compared and q.ticket,q.paid][i]
			line(("Xong   " if done else "%d    " % (i+1))+steps[i],16,MUTED if done else INK,not done)
	line(deadline_text(),18,RUST,true)
	if q.paid:
		return
	var need = maxi(0,2000-f.eligible())
	line("Đủ chuẩn %d g   ·   Còn thiếu %d g" % [f.eligible(),need],17,INK,true)
	if need:
		var stock = f.Homes.amount(f.d.fair.homes.lanh)
		if stock==0:
			line("Bà Lành hết hàng. Hãy tưới Ngọc Sương để thu lứa tiếp theo.",16,MUTED)
		else:
			line("Bà Lành bên trái đầu dốc · Còn %d g. Mua %d g với %s hoặc trồng thêm Ngọc Sương." % [stock,mini(stock,need),money(mini(stock,need)*16)],16,MUTED)
	if not q.deadline:
		var next = f.next_noon()>f.d.day*f.c.day_seconds
		button("Nhận đơn  ·  Trước trưa "+("mai" if next else "nay"),accept_order.bind(at_market),true).disabled = f.session()=="Ngoài phiên" or f.d.time<q.retry
	elif at_market:
		if need==0:
			var raw = 0
			var cost = 0
			for part in f.order_parts():
				raw += f.value(part,part.qty)
				cost += part.qty*part.get("paid_per_kg",0)
			line("Bán thường %s   ·   Giao đơn còn %s sau tiền mua lá" % [money(raw),money(40000-ceili(cost/1000.0))],16,MUTED)
		button("Giao đúng 2 kg  ·  Nhận 40.000 đ",deliver,true).disabled = need>0 or f.session()=="Ngoài phiên"

func accept_order(at_market):
	f.accept_order()
	g.menu("order" if at_market else "calendar")

func deliver():
	if g.screen=="order" and f.deliver():
		g.audio.play("coins")
		g.menu("fair_receipt")

func market():
	line("Bà Hạnh   /   Chợ phiên",26,INK,true)
	line(deadline_text(),17,RUST)
	line("Ngọc Sương A/S trong gùi    %d / 2.000 g" % f.eligible(),18)
	if not f.d.fair.quest.paid:
		button("Chén trà đầu mùa   ·   Nhận hoặc giao đơn",g.menu.bind("order"),true)
	button("Cân bán thường theo lô",g.menu.bind("lots")).disabled = f.d.bag.is_empty()
	button("Mua cây giống",g.menu.bind("seed_shop"))
	line("Bán thường không tính vào đơn. Giao đơn chỉ trả một lần 40.000 đ.",16,MUTED)

func seed_shop():
	line("Cây giống   /   Bà Hạnh",25,INK,true)
	line("Mây Sớm luôn miễn phí. Chọn cây để mua thêm một lần trồng.",17,MUTED)
	for v in f.d.fair.seeds:
		var spec = f.rules.varieties[v]
		button("%s    ·    Còn %d    ·    Mua 1 cây với %s" % [v,f.d.fair.seeds[v],money(spec.seed)],buy_seed.bind(v)).disabled = spec.seed>f.available()

func buy_seed(v):
	if f.buy_seed(v):
		g.audio.play("coins")
		g.menu("seed_shop")

func crop():
	var r = f.d.rows[g.target]
	var spec = f.rules.varieties[r.variety]
	f.d.fair.quest.compared = true
	line("Luống %02d   /   %s" % [g.target+1,r.variety],26,INK,true)
	line("%d s sau tưới   ·   Hái đẹp trong %d s   ·   Gùi trống %s" % [spec.seconds,spec.window,mass(f.c.basket_g-f.weight())],17,MUTED)
	line("Chọn cách hái    /    Ước tính %s" % ("lúc vừa chín" if r.due!=0 else "ngay bây giờ"),18,INK,true)
	for i in 3:
		var l = f.harvest_info(g.target,i)
		if r.due!=0: l.tender = 100
		if r.due<0: l.health = int(f.rules.health)
		var s = "%s   ·   %s s   ·   %d g   ·   %s   ·   %s" % [l.method,str(l.seconds).replace(".",","),l.qty,f.Q.display(f.Q.assess(l,f.d.time).score),money(f.value(l,l.qty))]
		button(s,set_method.bind(i),i==f.d.fair.method)
	if r.due==0:
		line("Còn %d s hái đẹp · Để lâu chỉ giảm độ non." % maxi(0,ceili(r.ripe+spec.window-f.d.time)),16,MUTED)
	if r.has("queued"):
		line("Đã đặt "+r.queued+" · Trồng sau khi hái xong.",17,RUST)
	elif r.due==0 and not (f.irrigated(g.target) or f.weather()=="Mưa"):
		line("Hái xong rồi đổi giống trước khi tưới.",16,MUTED)
	elif r.due<=0:
		line("Đổi giống "+("sau khi hái hết búp" if r.due==0 else "trước khi tưới"),18,INK,true)
		var h = bar()
		for v in f.rules.varieties:
			if v==r.variety: continue
			var available = f.seed_cost(v)==0
			button(v+"   ·   "+("Miễn phí" if available else "Mua ở chợ"),seed_prompt.bind(v),false,h).disabled = not available
	else:
		line("Luống đang lớn. Đợi búp chín để đặt giống cho lứa sau.",16,MUTED)

func set_method(i):
	f.method(i)
	g.tool = 1
	g.menu("crop")

func seed_prompt(v):
	choice = v
	g.menu("confirm_seed")

func confirm_seed():
	var v = f.rules.varieties[choice]
	var r = f.d.rows[g.target]
	line("Đổi sang "+choice+"?",26,INK,true)
	line("Thu chuẩn %d g   ·   Cần %d giây sau tưới   ·   Hái đẹp %d giây" % [v.grams,v.seconds,v.window],18)
	line("Chi phí 0 đ   ·   "+("Mây Sớm miễn phí" if v.seed==0 else "Dùng 1 cây trong %d cây đang có" % f.d.fair.seeds[choice]),17)
	line("Giữ nguyên búp hiện tại. Đổi ngay sau khi hái, trước lúc béc hoặc mưa tưới." if r.due==0 else "Hãy tưới sau khi đổi để bắt đầu lứa đầu.",16,MUTED)
	button("Xác nhận đổi giống",plant,true)

func plant():
	if f.plant(g.target,choice):
		g.announce("Đã chọn "+choice)
	g.menu("")

func number(value:int,width:=108) -> LineEdit:
	var field = LineEdit.new()
	field.text = str(value)
	field.max_length = 6
	field.select_all_on_focus = true
	field.custom_minimum_size = Vector2(width,41)
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.add_theme_stylebox_override("normal",style(Color.WHITE,8,MUTED))
	field.add_theme_stylebox_override("focus",style(Color.WHITE,8,INK))
	field.add_theme_color_override("font_color",INK)
	field.add_theme_color_override("caret_color",INK)
	return field

func parsed(field) -> int:
	return field.text.to_int() if field.text.is_valid_int() else -1

func neighbor():
	var id = g.near
	var h = f.d.fair.homes[id]
	var spec = f.rules.homes[id]
	offer_rev = h.revision
	line(spec.name+"    /    "+spec.variety,26,INK,true)
	line("%s   ·   %s còn bán   ·   Từ %s/kg" % [f.rules.methods[spec.method].name,mass(f.Homes.amount(h)),money(f.Homes.floor_price(f,id))],18)
	line("Hái %s và 13:00   ·   Bán sỉ %s   ·   Gùi trống %s" % [clock_text(f.dawn()+spec.start,f.d.day),clock_text(f.dawn()+spec.close,f.d.day),mass(f.c.basket_g-f.weight())],16,MUTED)
	if h.stock.is_empty():
		line("Nhà tôi vừa hết chè. Ghé lại sau lượt hái nhé.",18,RUST)
		return
	var list = scroll(95)
	for lot in h.stock:
		line("%s   ·   %s   ·   %s   ·   %s" % [lot.id,lot.origin,mass(lot.qty),f.Q.display(f.Q.assess(lot,f.d.time).score)],16,INK,false,list)
	var fields = bar()
	line("Số gam",17,INK,true,fields)
	grams = number(2000-f.eligible() if id=="lanh" and f.eligible()<2000 else 2000,135)
	fields.add_child(grams)
	line("Giá đ/kg",17,INK,true,fields)
	price = number(f.Homes.floor_price(f,id),145)
	fields.add_child(price)
	dialogue = line("",17,RUST,true)
	grams.text_changed.connect(preview_offer)
	price.text_changed.connect(preview_offer)
	preview_offer("")
	button("Đề nghị mua",offer,true)
	line("Mua theo thứ tự hái. Quầy thường không trả cao hơn giá mua lá. Có thể sao sấy hoặc giao đơn đặc sản.",15,MUTED)

func preview_offer(_text):
	var n = parsed(grams)
	var p = parsed(price)
	dialogue.text = "Dự chi %s    ·    Số dư mới %s" % [money(ceili(n*p/1000.0)),money(f.d.cash-ceili(n*p/1000.0))] if n>0 and p>0 else "Nhập gam và giá dương."

func offer():
	if g.screen!="neighbor": return
	var result = f.Homes.buy(f,g.near,parsed(grams),parsed(price),offer_rev)
	if result!="ok":
		dialogue.text = result
	else:
		g.audio.play("coins")
		g.announce("Đã nhận %s   ·   Chi %s" % [mass(parsed(grams)),money(-f.d.ledger.back().value)])
		g.menu("")

func describe(lot,container,at):
	var q = f.Q.assess(lot,at)
	var is_pack = lot.kind=="packs"
	var who = "Vườn nhà" if lot.by=="farmer" else lot.by
	var title = "%s  ·  %s  ·  %s  ·  %s  ·  %s" % [lot.id,lot.get("variety","Mây Sớm"),who,lot.origin,
		"%d gói" % lot.qty if is_pack else mass(lot.qty)]
	line(title,17,INK,true,container)
	var when_picked = int(lot.at/f.c.day_seconds)+1
	var time = "Ngày %d %s" % [when_picked,clock_text(lot.at,when_picked)]
	if q.is_empty():
		line(time+"  ·  Hàng trước Chợ phiên, giữ nguyên giá cơ sở.",15,MUTED,false,container)
		return
	var v = q.values
	var drop = f.Q.drop_at(lot,at) if g.screen!="fair_receipt" else -1
	var change = "  ·  Xuống hạng sau %d s" % ceili(drop-at) if drop>=0 else ""
	line("%s  ·  %s  ·  %s%s" % [time,lot.get("method","Sao sấy"),f.Q.display(q.score),change],16,INK,false,container)
	line("Khỏe %d  ·  Non %d  ·  Hái %d  ·  Tươi %d%s" % [v.health,v.tender,v.skill,v.freshness,"  ·  Máy %d" % v.process if is_pack else ""],15,MUTED,false,container)
	line(q.tip,15,RUST,false,container)
	if is_pack:
		for src in lot.sources:
			var grower = "Vườn nhà" if src.get("by","farmer")=="farmer" else src.by
			line("Từ %s  ·  %s  ·  %s  ·  %s  ·  %d g" % [src.id,grower,src.origin,src.get("variety","Mây Sớm"),src.qty],14,MUTED,false,container)
	if lot.has("paid_per_kg"):
		line("Giá mua %s/kg · Giá cân tối đa bằng giá mua." % money(lot.paid_per_kg),15,MUTED,false,container)

func lots(selling):
	line("Phiếu cân   /   "+("Bà Hạnh" if selling else "Gùi tre  ·  "+mass(f.weight())),25,INK,true)
	if not f.d.bag:
		line("Gùi đang trống · Hái một lô rồi mở gùi để xem điểm.",17,MUTED)
		return
	f.d.fair.quest.ticket = true
	var list = scroll(318)
	lot_fields = {}
	var total = 0
	for lot in f.d.bag:
		describe(lot,list,f.d.time)
		var h = bar(list)
		if selling:
			var field = number(lot.qty)
			h.add_child(field)
			button("Hết lô",fill_field.bind(field,lot.qty),false,h)
			button("Giữ",fill_field.bind(field,0),false,h)
			field.text_changed.connect(requote)
			lot_fields[lot.id] = [field,line("",15,INK,true,h)]
			lot_fields[lot.id][1].custom_minimum_size.x = 320
		else:
			line("Cân ngay %s   ·   %s" % [money(f.value(lot,lot.qty)),money(f.unit(lot))+("/kg" if lot.kind=="fresh" else "/gói")],16,INK,true,h)
		total += f.value(lot,lot.qty)
		list.add_child(HSeparator.new())
	label_total = line("Giá cân dự kiến    "+money(total),18,INK,true)
	if selling:
		confirm_sale = button("Xác nhận bán",submit_lots,true)
		requote("")
	else:
		button("Xem lịch và đơn đặc sản",g.menu.bind("calendar"),true)

func requote(_text):
	var total = 0
	var ok = true
	for lot in f.d.bag:
		var pair = lot_fields[lot.id]
		var n = parsed(pair[0])
		if n<0 or n>lot.qty:
			pair[1].text = "Lượng bán không hợp lệ"
			ok = false
		else:
			var price_now = f.value(lot,n)
			total += price_now
			pair[1].text = ("g  ·  %s/kg" if lot.kind=="fresh" else "gói  ·  %s/gói") % money(f.unit(lot))+"  →  "+money(price_now)
	confirm_sale.disabled = not ok or total<=0
	label_total.text = "Nhận %s   ·   Số dư mới %s" % [money(total),money(f.d.cash+total)] if ok else "Kiểm tra lại số lượng."

func submit_lots():
	if g.screen!="lots": return
	var plan = {}
	for id in lot_fields:
		var n = parsed(lot_fields[id][0])
		if n: plan[id]=n
	if f.sell_lots(plan)=="ok":
		g.audio.play("coins")
		g.menu("fair_receipt")

func fair_receipt():
	var e = f.d.ledger.back()
	f.d.fair.quest.ticket = true
	line("Phiếu cân  ·  "+e.label+"  /  "+e.id,24,INK,true)
	var list = scroll(300)
	var cost = 0.0
	var regular = 0
	for lot in e.details.lots:
		describe(lot,list,e.at)
		if lot.has("payout"):
			line("Đơn giá %s   ·   Thành tiền %s" % [money(lot.price)+("/kg" if lot.kind=="fresh" else "/gói"),money(lot.payout)],17,INK,true,list)
		regular += f.value(lot,lot.qty,e.at)
		cost += lot.qty*lot.get("paid_per_kg",0)/1000.0 if lot.kind=="fresh" else lot.qty*lot.get("cost",f.c.dryer.cost)/f.c.dryer.output
		list.add_child(HSeparator.new())
	line("Nhận %s    ·    Số dư %s" % [money(e.value),money(e.balance)],19,INK,true)
	line("Sau phí máy và giá mua lá phân bổ · "+money(e.value-ceili(cost))+" (chưa trừ giống)",16,MUTED)
	if e.details.has("order"):
		line("Chỉ nhận thưởng đơn · Nếu bán thường sẽ thu "+money(regular),17,RUST)
	else:
		line("Hệ số hạng C ×0,75    B ×1    A ×1,2    S ×1,5",16,MUTED)

func machine():
	if not f.d.machine.is_empty() or f.amount("fresh")==0:
		machine_menu()
		if not f.d.machine.is_empty():
			var batch = f.d.machine
			if batch.get("quality",{}):
				line("Điểm đã khóa   "+f.Q.display(batch.quality.score)+"   ·   Dự thu "+money(batch.revenue),17,INK,true)
		return
	line("Sao sấy   /   Chọn lô theo thứ tự nạp",24,INK,true)
	line("Lấy đúng 4.000 g, để lại phần dư. Khóa độ tươi khi nạp. Mẻ chạy 45 giây.",16,MUTED)
	machine_ids = []
	var list = scroll(214)
	for lot in f.d.bag:
		if lot.kind!="fresh": continue
		var q = f.Q.assess(lot,f.d.time)
		var b = button("%s    ·    %s    ·    %d g    ·    %s" % [lot.id,lot.get("variety",f.c.variety),lot.qty,f.Q.display(q.score) if q else "Giá cũ"],Callable(),false,list)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(select_machine.bind(lot.id,b,b.text))
	machine_quote = line("",17,INK,true)
	start_button = button("Nạp chè và trả "+money(f.c.dryer.cost),start_machine,true)
	update_batch()

func select_machine(id,b,s):
	if id in machine_ids:
		machine_ids.erase(id)
		b.text = s
	elif f.batch_preview(machine_ids).is_empty():
		machine_ids.append(id)
		b.text = "Đã chọn   /   "+s
	update_batch()

func update_batch():
	var batch = f.batch_preview(machine_ids)
	var status = f.can_start()
	start_button.disabled = batch.is_empty() or status!="ok"
	if batch.is_empty():
		machine_quote.text = status if status!="ok" else "Chọn một hoặc nhiều lô để đủ 4 kg."
		return
	var parts = []
	for lot in batch.sources:
		parts.append("%s · %d g" % [lot.id,lot.qty])
	machine_quote.text = " + ".join(parts)+"\n%s  ·  8 gói  ·  Dự thu %s  ·  Chênh so bán lá %s" % [f.Q.display(batch.quality.score) if batch.quality else "Giá cũ",money(batch.revenue),money(batch.revenue-batch.raw-f.c.dryer.cost)]
	if status!="ok":
		machine_quote.text += "\n"+status

func start_machine():
	if g.screen=="machine" and f.start(machine_ids)=="ok":
		g.audio.play("build")
		g.announce("Máy đang chạy · 45 giây")
		g.menu("")
