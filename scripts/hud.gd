extends Control

const INK = Color("143e35")
const DEEP = Color("10362fee")
const MUTED = Color("526b59")
const MINT = Color("caed99")
const PAPER = Color("fffae9")
const GOLD = Color("ffcf67")
const RUST = Color("a5482e")
var g
var f
var panel:Control
var column:VBoxContainer
var bold:FontVariation
var normal:Font
var style_cache := {}
var build_selection := "sprinkler"


func setup(game):
	g = game
	f = g.farm
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	normal = ThemeDB.fallback_font
	bold = FontVariation.new()
	bold.base_font = normal
	bold.variation_embolden = 0.7

func money(n) -> String:
	var s = str(absi(int(n)))
	var at = s.length()-3
	while at>0:
		s = s.insert(at,".")
		at -= 3
	return ("−" if n<0 else "")+s+" đ"

func mass(n) -> String:
	if n>=1000 and int(n)%1000==0:
		return "%d kg" % (n/1000)
	return ("%s kg" % String.num(n/1000.0,3).replace(".",",")) if n>=1000 else "%d g" % n

func clock_text(at:float,day:int) -> String:
	var minute = int(f.c.start_minutes+at-(day-1)*f.c.day_seconds)
	return "%02d:%02d" % [minute/60,minute%60]

func style(bg:Color,radius:int,border:=Color.TRANSPARENT) -> StyleBoxFlat:
	var key = bg.to_html()+str(radius)+border.to_html()
	if style_cache.has(key):
		return style_cache[key]
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if border.a>0:
		s.border_color = border
		s.set_border_width_all(1)
	style_cache[key] = s
	return s

func card(x,y,w,h,c:=DEEP,r:=16,border:=Color.TRANSPARENT):
	draw_style_box(style(c,r,border),Rect2(x,y,w,h))

func txt(pos:Vector2,s:String,size_px:int,col:=PAPER,strong:=false,w:float=-1.0,align:=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(bold if strong else normal,pos,s,align,w,size_px,col)

func sun_icon(p:Vector2):
	draw_circle(p,9,GOLD)
	for i in 8:
		var v = Vector2.RIGHT.rotated(i*PI/4)
		draw_line(p+v*13,p+v*17,GOLD,2.7,true)

func leaf(p:Vector2,color:Color):
	for s in [-1,1]:
		var shape = PackedVector2Array()
		for i in 19:
			var a = i*TAU/18
			shape.append(p+Vector2(6*s,-4)+Vector2(cos(a)*5,sin(a)*10).rotated(0.72*s))
		draw_colored_polygon(shape,color)
	draw_line(p+Vector2(0,1),p+Vector2(0,8),color,2.2,true)

func basket(p:Vector2):
	var pts = PackedVector2Array([p+Vector2(-12,-8),p+Vector2(12,-8),p+Vector2(9,11),p+Vector2(-9,11)])
	draw_colored_polygon(pts,GOLD)
	draw_arc(p+Vector2(0,-6),7,PI,2*PI,20,GOLD,2.5,true)
	for y in [-4,1,6]:
		draw_line(p+Vector2(-10,y),p+Vector2(10,y),Color("af713a"),1.7,true)

func objective() -> Array:
	var dest = Vector2(-3.6,0)
	var desc = "Hái búp non sáng màu"
	var name = "Vườn chè"
	var fresh = f.amount("fresh")
	if g.position2().y < -13 and not f.weight():
		desc = "Theo đường đất về vườn"
	elif f.weight()+f.c.yield_g>f.c.basket_g or f.amount("packs")>0:
		desc = "Mang chè đến cân ở chợ"
		dest = g.Village.MARKET
		name = "Bà Hạnh"
	elif not f.d.machine.is_empty() and f.remaining()<=0:
		desc = "Nhận trà xanh ở khay máy"
		dest = g.Village.DRYER
		name = "Bộ sao sấy"
	elif f.d.owned.has("dryer") and fresh>=f.c.dryer.input_g and f.d.machine.is_empty() and f.available()>=f.c.dryer.cost:
		desc = "Đưa chè tươi vào máy sao"
		dest = g.Village.DRYER
		name = "Bộ sao sấy"
	elif f.d.rows.all(func(r):return r.due!=0):
		if fresh:
			desc = "Mang chè đến cân ở chợ"
			dest = g.Village.MARKET
			name = "Bà Hạnh"
		elif f.d.rows.any(func(r):return r.due<0):
			if f.d.water>0:
				desc = "Tưới luống khô để ra búp"
			else:
				desc = "Đến giếng lấy thêm nước"
				dest = g.Village.WELL
				name = "Giếng làng"
		else:
			desc = "Đợi lứa mới  ·  %s xem đầu tư" % g.key("Xây dựng")
	elif f.cycles()==0:
		desc = "Hái búp non  ·  %s / %s" % [mass(fresh),mass(f.c.basket_g)]
	if f.d.owned.is_empty() and f.available()>=160000 and not f.weight():
		desc = "%s  ·  Chọn công trình đầu tiên" % g.key("Xây dựng")
	return [desc,dest,name]

func prompt() -> Array:
	if g.near=="row":
		var row = f.d.rows[g.target]
		var due = row.due
		var title = "Luống %02d   ·   %s   ·   %s" % [g.target+1,row.variety,mass(f.c.yield_g)]
		if due>0:
			return [title,"Đủ ẩm  ·  Còn %d giây" % ceili(due-f.d.time),false]
		if due<0:
			return [title,"Đất khô  ·  Tưới nước" if f.d.water else "Đất khô  ·  Bình hết nước",f.d.water>0]
		if f.weight()+f.c.yield_g>f.c.basket_g:
			return [title,"Gùi không đủ chỗ",false]
		return [title,"Đủ ẩm  ·  Hái búp" if g.one_click else "Đủ ẩm  ·  Giữ để hái",true]
	match g.near:
		"market": return ["Chợ sớm   ·   Bà Hạnh","Cân bán chè",true]
		"well": return ["Giếng làng   ·   Miễn phí","Lấy nước",true]
		"dryer": return ["Bộ sao sấy nhỏ","Xem máy" if f.d.owned.has("dryer") else "Đầu tư",true]
		"sprinkler": return ["Đường ống   ·   Luống 1 – 3","Lắp bộ tưới",true]
		"land": return ["Đất liền kề   ·   3 luống","Mở rộng vườn",true]
	return []

func _draw():
	if not g:
		return
	if g.screen=="map":
		draw_map()
		return
	if g.screen!="":
		if g.screen=="build":
			draw_build()
		return
	card(24,22,250,74)
	if f.weather()=="Mưa":
		for i in 3:
			draw_circle(Vector2(48+i*9,53-5*(i%2)),9,MINT)
			draw_line(Vector2(48+i*9,65),Vector2(45+i*9,72),PAPER,2.2)
	else:
		sun_icon(Vector2(58,58))
	txt(Vector2(87,55),clock_text(f.d.time,f.d.day),25,PAPER,true)
	txt(Vector2(168,54),"Ngày %d" % f.d.day,16,GOLD,true)
	txt(Vector2(87,78),"Mây Ngàn  ·  "+(f.weather() if f.d.fair.active else "Trời nắng"),14,MINT)
	card(911,22,345,65)
	draw_circle(Vector2(944,54),13,GOLD)
	draw_circle(Vector2(944,54),10,Color("d89337"))
	txt(Vector2(938,60),"đ",16,PAPER,true)
	txt(Vector2(968,61),money(f.d.cash),18,PAPER,true)
	draw_line(Vector2(1081,36),Vector2(1081,73),Color("ffffff48"),1.5)
	basket(Vector2(1108,54))
	txt(Vector2(1130,55),"%s / %s" % [mass(f.weight()).trim_suffix(" kg"),mass(f.c.basket_g)],16,PAPER,true)
	card(1130,64,104,5,Color("ffffff30"),2)
	if f.weight():
		card(1130,64,104*f.weight()/f.c.basket_g,5,MINT,2)
	if g.hints:
		var goal = objective()
		var d = goal[1]-g.position2()
		var a = d.rotated(f.d.player.yaw).normalized()
		var width = normal.get_string_size(goal[0],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+64
		card(24,108,width,42,DEEP,13)
		leaf(Vector2(49,131),MINT)
		txt(Vector2(74,135),goal[0],16)
		if d.length()>8:
			var p = Vector2(640,52)
			card(533,28,214,45,DEEP,22)
			txt(p+Vector2(-67,5),"%s  ·  %d m" % [goal[2],roundi(d.length())],16,PAPER,true)
			var center = p-Vector2(85,2)
			draw_colored_polygon(PackedVector2Array([center+a*11,center+a.rotated(2.32)*10,center-a*3,center+a.rotated(-2.32)*10]),GOLD)
	if not f.d.machine.is_empty():
		card(1002,98,254,39,DEEP,12)
		txt(Vector2(1020,124),"Sao sấy   ·   "+("Còn %d giây" % ceili(f.remaining()) if f.remaining() else "Đã có trà"),16,GOLD,true)
	var info = prompt()
	if info:
		card(453,535,374,89,DEEP,18,Color("ffe3a96b"))
		txt(Vector2(453,562),info[0],16,MINT,true,374,HORIZONTAL_ALIGNMENT_CENTER)
		var offset = 24 if info[2] else 0
		txt(Vector2(453+offset,598),info[1],19,PAPER,true,374,HORIZONTAL_ALIGNMENT_CENTER)
		if info[2]:
			var x = 640-bold.get_string_size(info[1],HORIZONTAL_ALIGNMENT_LEFT,-1,19).x/2-24
			var k = g.key("Tương tác")
			card(x-16,574,33,31,GOLD,8)
			txt(Vector2(x-16,596),k,17 if k.length()==1 else 11,INK,true,33,HORIZONTAL_ALIGNMENT_CENTER)
		if f.picking>=0:
			card(470,612,340*f.held/f.harvest_info(f.picking).seconds,5,GOLD,3)
	if g.note_time>0:
		var width = bold.get_string_size(g.note,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+42
		card(640-width/2,459,width,43,PAPER,16)
		txt(Vector2(640-width/2,487),g.note,17,INK,true,width,HORIZONTAL_ALIGNMENT_CENTER)
	card(24,641,302,56)
	leaf(Vector2(51,671),MINT)
	txt(Vector2(78,675),g.key("Tay hái")+"  Hái",16,GOLD if g.tool==1 else PAPER,true)
	txt(Vector2(149,675),"%s  Bình tưới  %d/%d" % [g.key("Bình tưới"),f.d.water,f.c.can],16,GOLD if g.tool==2 else PAPER,true)
	card(682,641,574,56)
	var x = 702
	for item in [["Gùi","Gùi"],["Xây dựng","Xây"],["Bản đồ","Bản đồ"],["Sổ","Sổ"],["","Menu"]]:
		var k = g.key(item[0]) if item[0] else "Esc"
		var w = maxf(29,bold.get_string_size(k,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+14)
		card(x,655,w,28,Color("ffffff1d"),7)
		txt(Vector2(x,674),k,14,GOLD,true,w,HORIZONTAL_ALIGNMENT_CENTER)
		txt(Vector2(x+w+8,675),item[1],15,PAPER,true)
		x += w+normal.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+35

func draw_build():
	for pair in [[g.Village.DRYER,"Sao sấy"],[g.Village.WELL,"Giếng"],[g.Village.LAND,"Đất mới"],[g.Village.WATER,"Béc tưới"]]:
		var pt = g.village.camera.unproject_position(Vector3(pair[0].x,1.8,pair[0].y))
		card(pt.x-56,pt.y-16,112,31,DEEP,12)
		txt(pt+Vector2(-56,5),pair[1],14,PAPER,true,112,HORIZONTAL_ALIGNMENT_CENTER)

func map_pt(pos:Vector2) -> Vector2:
	return Vector2(640+pos.x*14,536+pos.y*6.7)

func draw_map():
	card(0,0,1280,720,Color("0e271ec9"),0)
	card(285,36,710,646,PAPER,26)
	txt(Vector2(326,88),"Mây Ngàn   /   Bản đồ làng",25,INK,true)
	card(324,110,632,494,Color("e3ebc4"),14)
	card(324,228,632,87,Color("90cfc6"),0)
	card(626,127,28,461,Color("dbb275"),0)
	card(622,221,36,99,Color("ad6d42"),4)
	for i in 9:
		var p = map_pt(g.village.row_pos(i))
		card(p.x-41,p.y-8,82,16,Color("5c9146" if i<f.d.rows.size() else "bd966e"),7)
	for entry in [[g.Village.MARKET,"Bà Hạnh  ·  Chợ sớm"],[g.Village.WELL,"Giếng"],[g.Village.DRYER,"Sao sấy"],[Vector2(0,-39),"Cầu gỗ"],[Vector2(-3,8),"Nhà"]]:
		var p = map_pt(entry[0])
		draw_circle(p,7,RUST)
		txt(p+Vector2(-84 if entry[0].x < -4 else 19,6),entry[1],16,INK,true)
	var me = map_pt(g.position2())
	draw_circle(me,12,PAPER)
	draw_circle(me,8,Color("156285"))
	var a = Vector2.UP.rotated(-f.d.player.yaw)
	draw_line(me,me+a*19,Color("156285"),4,true)
	txt(Vector2(327,649),"Chấm xanh là bạn   ·   %s để trở về nhân vật" % g.key("Bản đồ"),17,INK,true)

func line(s:String,sz:=17,c:=INK,strong:=false,parent:Control=null) -> Label:
	var l = Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_font_override("font",bold if strong else normal)
	l.add_theme_color_override("font_color",c)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(parent if parent else column).add_child(l)
	return l

func bar(parent:Control=null) -> HBoxContainer:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation",10)
	(parent if parent else column).add_child(h)
	return h

func button(s:String,fn:Callable,primary:=false,parent:Control=null) -> Button:
	var b = Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(0,43)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_stylebox_override("normal",style(INK if primary else Color("e4ebd5"),10))
	b.add_theme_stylebox_override("hover",style(Color("276753") if primary else Color("d2e5b9"),10))
	b.add_theme_stylebox_override("pressed",style(Color("225b46") if primary else Color("c7dca8"),10))
	b.add_theme_stylebox_override("disabled",style(Color("eeeadb"),10))
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state,PAPER if primary else INK)
	b.add_theme_color_override("font_disabled_color",Color("827a6e"))
	if fn.is_valid():
		b.pressed.connect(fn)
	(parent if parent else column).add_child(b)
	return b

func extra_panel(_name:String) -> bool:
	return false

func show_panel(name:String):
	if panel:
		remove_child(panel)
		panel.queue_free()
		panel = null
	if name=="" or name=="map":
		return
	var build = name=="build"
	panel = Control.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if not build:
		var shade = ColorRect.new()
		panel.add_child(shade)
		shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		shade.color = Color("0a261fa8")
	var wrap = CenterContainer.new()
	panel.add_child(wrap)
	wrap.size = Vector2(452 if build else 1280,720)
	wrap.position.x = 817 if build else 0
	var paper = PanelContainer.new()
	wrap.add_child(paper)
	var st = style(PAPER,22).duplicate()
	st.content_margin_left = 29
	st.content_margin_right = 29
	st.content_margin_top = 24
	st.content_margin_bottom = 26
	paper.add_theme_stylebox_override("panel",st)
	column = VBoxContainer.new()
	paper.add_child(column)
	column.custom_minimum_size.x = 356 if build else (625 if name in ["book","settings","market","receipt"] else 488)
	column.add_theme_constant_override("separation",11)
	var head = bar()
	line("MÂY NGÀN     /     NGÀY %d" % f.d.day,14,MUTED,true,head)
	line(money(f.d.cash),17,INK,true,head).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if extra_panel(name):
		button("Quay lại     ·     Esc",g.back)
		return
	match name:
		"pause":
			line("Đế chế Trà Việt",32,INK,true)
			line(("Mỗi đồi một vị" if f.d.fair.active else "Gùi chè đầu tiên")+"    ·    Đã tạm dừng",17,MUTED)
			button("Tiếp tục",g.menu.bind(""),true)
			if f.d.fair.active: button("Quản lý trang trại · "+g.key("Quản lý"),g.menu.bind("manage"))
			var save_row = bar()
			button("Lưu trò chơi",save_now,false,save_row)
			button("Tải lại",g.menu.bind("load"),false,save_row)
			button("Điều khiển và âm thanh",g.menu.bind("settings"))
			button("Chơi mới",g.menu.bind("reset"))
			button("Thoát trò chơi",g.menu.bind("quit"))
			return
		"load","reset","quit":
			line({"load":"Tải lần lưu gần nhất?","reset":"Bắt đầu vườn mới?","quit":"Rời Mây Ngàn?"}[name],26,INK,true)
			line("Tiến trình chưa lưu sẽ mất. Bản lưu hiện tại được giữ đến lần lưu tiếp theo.",17,MUTED)
			if name=="quit":
				button("Lưu và thoát",save_now.bind(true),true)
			button({"load":"Tải trò chơi","reset":"Chơi mới","quit":"Thoát không lưu"}[name],confirm.bind(name),name!="quit")
		"settings":
			settings()
		"bag":
			line("Gùi tre     %s / %s" % [mass(f.weight()),mass(f.c.basket_g)],27,INK,true)
			line("Chè tươi     ·     "+mass(f.amount("fresh")),19,INK,true)
			line("Trà xanh     ·     %d gói  ×  %s" % [f.amount("packs"),mass(f.c.pack_g)],19,INK,true)
			line("Bình tưới     ·     %d / %d lượt" % [f.d.water,f.c.can],17,MUTED)
			if f.d.bag:
				var list = scroll(176)
				for lot in f.d.bag:
					line("%s   ·   %s   ·   %s" % [lot.id,lot.origin,mass(lot.qty) if lot.kind=="fresh" else "%d gói" % lot.qty],16,MUTED,false,list)
			else:
				line("Gùi đang trống. Hãy đến gần luống chè có búp non.",16,MUTED)
			line("Giá bán dự kiến     "+money(f.quote(f.amount("fresh"),f.amount("packs"))),18,INK,true)
		"build":
			build_menu()
		"machine":
			machine_menu()
		"market":
			if f.invited():
				button("Bà Hạnh mời tham gia Chợ phiên",g.menu.bind("invite"),true)
			market_menu()
		"receipt":
			line("Phiếu cân   ·   "+f.d.ledger.back().id,27,INK,true)
			line(g.receipt,18)
			line("Đã nhận     +"+money(f.d.ledger.back().value),23,INK,true)
			line("Tiền mặt sau giao dịch     "+money(f.d.cash),17,MUTED)
			line("“"+g.quote_text+"”",18,RUST)
			if f.invited():
				var invitation = bar()
				button("Tham gia Chợ phiên",g.menu.bind("invite"),true,invitation)
				button("Để sau",g.back,false,invitation)
			if f.weight():
				button("Cân tiếp",g.menu.bind("market"),true)
		"book":

			book()
		"summary":
			summary()
			if g.end_day:
				return
	button("Quay lại     ·     Esc",g.back)

func save_now(quit_after:=false):
	var ok = g.saves.save(f)
	if quit_after and ok:
		get_tree().quit()
		return
	g.announce("Đã lưu trò chơi" if ok else "Lưu thất bại · Kiểm tra ổ đĩa")
	g.menu("")

func confirm(name):
	if name=="reset":
		f.reset()
	elif name=="load":
		if not g.saves.restore(f):
			g.announce("Chưa tìm thấy bản lưu hợp lệ")
			g.menu("")
			return
		g.announce("Đã tải bản dự phòng" if g.saves.recovered else "Đã tải trò chơi")
	else:
		get_tree().quit()
		return
	g.refresh()
	g.menu("")

func settings():
	line("Điều khiển và âm thanh",26,INK,true)
	line("Chọn thao tác rồi bấm phím mới. Phím trùng sẽ đổi chỗ.",16,MUTED)
	var h
	var i = 0
	for a in g.keys:
		if i%3==0:
			h = bar()
		var b = button(a+"   ·   "+g.key(a),Callable(),false,h)
		b.pressed.connect(bind_key.bind(a,b))
		i += 1
	h = bar()
	button("Hái   ·   "+("Bấm một lần" if g.one_click else "Giữ phím"),toggle.bind("tap"),true,h)
	button("Âm thanh   ·   "+("Tắt" if g.audio.muted else "Bật"),toggle.bind("audio"),true,h)
	button("Gợi ý   ·   "+("Bật" if g.hints else "Tắt"),toggle.bind("hint"),true,h)
	button("Khôi phục phím mặc định",toggle.bind("reset"))
	line("Chuột xoay nhìn  ·  Cuộn để thu phóng  ·  Chuột trái dùng dụng cụ. Camera không rung, không có hiệu ứng chớp.",15,MUTED)

func bind_key(a,b):
	g.rebind = a
	b.text = "Bấm phím mới…"

func toggle(k):
	match k:
		"tap": g.one_click = not g.one_click
		"audio":
			g.audio.muted = not g.audio.muted
			g.audio.ambience.stream_paused = g.audio.muted
		"hint": g.hints = not g.hints
		"reset": g.keys = g.DEFAULT_KEYS.duplicate()
	g.preferences()
	g.menu("settings")

func build_menu():
	line("Đầu tư tại vườn",26,INK,true)
	if g.near in ["land","sprinkler","dryer"] and not f.d.owned.has(g.near):
		build_selection = g.near
		g.near = ""
	for id in f.NAMES:
		var cost = "Đã mua" if f.d.owned.has(id) else money(f.c[id].price)
		button(f.NAMES[id]+"    ·    "+cost,select_build.bind(id),build_selection==id)
	var recipe = f.c.dryer
	var margin = f.quote(0,recipe.output)-recipe.cost-f.quote(recipe.input_g,0)
	var descriptions = {
		"dryer":"Đặt cạnh lối về nhà. Mỗi mẻ cần %s chè, %s và %d giây. Thu %d gói %s. Lãi thêm %s so với bán tươi." % [mass(recipe.input_g),money(recipe.cost),recipe.seconds,recipe.output,mass(f.c.pack_g),money(margin)],
		"sprinkler":"Nối giếng với luống 1 – 3 trong vòng xanh. Tự tưới luống khô ngay khi lắp và sau mỗi lần hái.",
		"land":"Mở 3 luống phía đông. Tưới từng luống rồi chờ 120 giây để thu lứa đầu."
	}
	if f.d.fair.active:
		descriptions.dryer = "Đặt cạnh sân nhà. Nạp 4 kg chè và 12.000 đ để nhận 8 gói sau 45 giây. Giá bán theo hạng mẻ. Có thể xem trước khi nạp."
	line(descriptions[build_selection],16,MUTED)
	var diff = f.available()-f.c[build_selection].price
	if not f.d.owned.has(build_selection):
		line(("Còn lại   "+money(diff)) if diff>=0 else ("Cần thêm   "+money(-diff)),18,INK if diff>=0 else RUST,true)
		button("Xác nhận mua",g.buy.bind(build_selection),true).disabled = diff<0

func select_build(id):
	build_selection = id
	g.menu("build")

func machine_menu():
	var recipe = f.c.dryer
	line("Bộ sao sấy nhỏ",27,INK,true)
	line("%s chè tươi    →    %d giây    →    %d gói trà" % [mass(recipe.input_g),recipe.seconds,recipe.output],18)
	line("Phí mỗi mẻ   %s     ·     %d mẻ/giờ" % [money(recipe.cost),3600/recipe.seconds],16,MUTED)
	if f.d.machine.is_empty():
		line("Trong gùi     "+mass(f.amount("fresh"))+" chè tươi",18,INK,true)
		var ok = f.can_start()
		if ok!="ok":
			line(ok,17,RUST)
		button("Nạp chè và trả "+money(recipe.cost),g.machine_action,true).disabled = ok!="ok"
	elif f.remaining()>0:
		line("Đang sao   ·   %s   ·   Còn %d giây" % [f.d.machine.id,ceili(f.remaining())],19,INK,true)
		line("Đóng bảng để máy chạy tiếp. Bạn có thể ra chợ trong lúc chờ.",16,MUTED)
	else:
		line("Khay đang giữ %d gói trà xanh" % recipe.output,19,INK,true)
		var full = f.weight()+recipe.output*f.c.pack_g>f.c.basket_g
		if full:
			line("Gùi thiếu chỗ. Trà vẫn an toàn trong khay.",16,RUST)
		button("Nhận trà vào gùi",g.machine_action,true).disabled = full

func market_menu():
	line("Cân chè   ·   Bà Hạnh",27,INK,true)
	if not f.weight():
		line("“Gùi còn nhẹ thế kia, cháu thử hái luống sát bờ giếng xem.”",19,MUTED)
		return
	var fields = []
	var totals = []
	for kind in ["fresh","packs"]:
		var n = f.amount(kind)
		if not n:
			fields.append(null)
			totals.append(null)
			continue
		var fresh = kind=="fresh"
		line("Chè tươi   ·   "+money(f.c.fresh_per_kg)+"/kg" if fresh else "Trà xanh   ·   "+money(f.c.pack_price)+"/gói",17,INK,true)
		var h = bar()
		var edit = LineEdit.new()
		edit.text = str(n)
		edit.max_length = 5
		edit.add_theme_stylebox_override("normal",style(Color.WHITE,8,MUTED))
		edit.add_theme_stylebox_override("focus",style(Color.WHITE,8,INK))
		edit.add_theme_color_override("font_color",INK)
		edit.add_theme_color_override("caret_color",INK)
		edit.select_all_on_focus = true
		edit.custom_minimum_size = Vector2(104,42)
		edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(edit)
		fields.append(edit)
		line(" / %d %s" % [n,"g" if fresh else "gói"],16,MUTED,false,h)
		button("Bán hết",fill_field.bind(edit,n),false,h)
		totals.append(line("",16,INK,true,h))
	var preview = line("",18,INK,true)
	var accept = button("Xác nhận bán",submit_sale.bind(fields),true)
	for field in fields:
		if field:
			field.text_changed.connect(update_quote.bind(fields,totals,preview,accept))
	update_quote("",fields,totals,preview,accept)

func fill_field(edit,n):
	edit.text = str(n)
	edit.text_changed.emit(edit.text)

func quantities(fields):
	var counts = [0,0]
	for i in 2:
		if fields[i]:
			var s = fields[i].text
			counts[i] = s.to_int() if s.is_valid_int() and not s.begins_with("-") else -1
	return counts

func update_quote(_text,fields,totals,preview,accept):
	var q = quantities(fields)
	var valid = q[0]+q[1]>0
	for i in 2:
		if totals[i]:
			var ok = q[i]>=0 and q[i]<=f.amount("packs" if i else "fresh")
			valid = valid and ok
			totals[i].text = money(f.quote(0,q[i]) if i else f.quote(q[i],0)) if ok else "Sai lượng"
	accept.disabled = not valid
	var value = f.quote(q[0],q[1])
	preview.text = "Nhận %s     ·     Số dư mới %s" % [money(value),money(f.d.cash+value)] if valid else "Nhập số nguyên trong giới hạn gùi. Điền 0 để giữ lại."

func submit_sale(fields):
	var q = quantities(fields)
	g.sell(q[0],q[1])

func scroll(h):
	var container = ScrollContainer.new()
	container.custom_minimum_size.y = h
	column.add_child(container)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	container.add_child(list)
	return list

func book():
	line("Sổ thu chi",27,INK,true)
	line("Tiền đầu game    "+money(f.c.capital)+"      ·      Tồn kho được tính riêng",16,MUTED)
	var list = scroll(244)
	if f.d.ledger.is_empty():
		line("Chưa có giao dịch.",17,MUTED,false,list)
	for i in range(f.d.ledger.size()-1,-1,-1):
		var e = f.d.ledger[i]
		line("Ngày %d   %s     %s     %s     →     %s" % [e.day,clock_text(e.at,e.day),e.label,money(e.value),money(e.balance)],16,INK if e.value>0 else RUST,false,list)
	line("Đã hoàn tất %d vụ trên 6 luống ban đầu." % f.cycles(),16,MUTED)
	button("Xem sổ cuối ngày",g.menu.bind("summary"),true)

func summary():
	line("Cuối ngày %d" % f.d.day,28,INK,true)
	var income = 0
	var costs = 0
	var assets = 0
	for e in f.d.ledger:
		if e.day!=f.d.day:
			continue
		if e.value>0:
			income += e.value
		elif e.details.has("batch") or e.details.has("supply"):
			costs -= e.value
		else:
			assets -= e.value
	line("Doanh thu     "+money(income)+"\nChè, giống và sao sấy     "+money(costs)+"\nĐầu tư     "+money(assets),19)
	line("Thay đổi tiền mặt     "+money(income-costs-assets),19,INK,true)
	var most = "Chưa có"
	var secs = 0
	for activity in f.d.work:
		if f.d.work[activity]>secs:
			secs = f.d.work[activity]
			most = activity
	line("Nhiều thời gian nhất     %s  ·  %d giây" % [most,roundi(secs)],16,MUTED)
	if f.d.fair.active:
		var later = f.d.day*f.c.day_seconds
		var loss = 0
		var dropped = 0
		for l in f.d.bag:
			loss += f.value(l,l.qty)-f.value(l,l.qty,later)
			if f.Q.assess(l,f.d.time).get("grade")!=f.Q.assess(l,later).get("grade"):
				dropped += 1
		if dropped:
			line("%d lô sẽ xuống hạng vì giảm độ tươi." % dropped,16,RUST,true)
		line("Qua đêm · Giá gùi giảm %s, Ngọc Sương đủ chuẩn còn %s." % [money(loss),mass(f.eligible(later))],16,RUST)
		if not f.d.fair.quest.paid and f.d.fair.quest.deadline>0:
			line("Đơn sẽ hết hạn khi chốt sổ." if f.d.fair.quest.deadline<=later else "Giao trước trưa mai.",16,RUST)
	if g.end_day or f.cycles()>=2:
		line("Qua ngày sẽ cộng thời gian còn lại cho cây và máy, rồi tự lưu.",16,MUTED)
		button("Chốt sổ và sang ngày",g.finish_day,true)
	else:
		line("Có thể chốt sổ sớm khi đã hái đủ hai vụ trên 6 luống đầu.",16,MUTED)
