extends Control

var hud
var g
var op
var camera
var center := Vector2(-2,-1)
var zoom := 24.0
var angle := 0.0
var rotation_index := 2
var row := 0
var tool := "store"
var moving := ""
var hover := Vector2i(-5,5)
var path := []
var drag := false
var overlay := 0
var selected := ""
var removing := false
var pan := false
var info:Label
var plan := {}
var warning := ""
var layers := []
var focus_pos = null
var side
var guide := false
var ghost:Node3D
var ghost_type := ""

func _exit_tree():
	if is_instance_valid(ghost): ghost.queue_free()

func project_model():
	var kind = tool if plan and plan.parts and tool not in op.LINES else ""
	var key = kind+str(plan.get("error","")!="")
	if key!=ghost_type:
		if is_instance_valid(ghost):
			ghost.visible = false
			ghost.queue_free()
			ghost = null
		ghost_type = key
		if kind:
			ghost = g.village.ghost_for(plan.parts[0],op,Color("ff524e80") if plan.error else Color("7dfadb82"))
	if ghost:
		ghost.position = g.village.v3(plan.parts[0].p)
		ghost.rotation.y = rotation_index*PI/2

func setup(ui,focus):
	hud = ui
	g = ui.g
	op = g.farm.ops
	camera = g.village.camera
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	if focus!=null:
		center = Vector2(focus)
		zoom = 13
		tool = ""
		overlay = 1
		focus_pos = Vector2i(focus)
	aim()
	refresh()

func aim():
	var right = Vector3(cos(angle),0,-sin(angle))
	var point = Vector3(center.x,0,center.y)+right*zoom*0.302
	camera.position = point+Vector3(sin(angle)*0.47,1,cos(angle)*0.47)*zoom
	camera.look_at(point)
	queue_redraw()

func point_at(p):
	var hit = Plane(Vector3.UP,0.0).intersects_ray(camera.project_ray_origin(p),camera.project_ray_normal(p))
	if hit==null: return hover
	return Vector2i(roundi(hit.x),roundi(hit.z))

func refresh():
	if side:
		remove_child(side)
		side.queue_free()
	side = PanelContainer.new()
	add_child(side)
	side.position = Vector2(902,12)
	side.custom_minimum_size = Vector2(366,696)
	var st = hud.style(hud.PAPER,20).duplicate()
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 13
	st.content_margin_bottom = 12
	side.add_theme_stylebox_override("panel",st)
	hud.column = VBoxContainer.new()
	side.add_child(hud.column)
	hud.column.custom_minimum_size.x = 334
	hud.column.add_theme_constant_override("separation",7)
	hud.line("Xây trang trại",22,hud.INK,true)
	var guide_bar = hud.bar()
	hud.line("Dư   "+hud.money(g.farm.available()),16,hud.MUTED,false,guide_bar)
	hud.button("Mẫu khu A",suggest,false,guide_bar)
	var top = hud.bar()
	for i in 3:
		hud.button(["Lưới","Nước","Điện"][i],layer.bind(i),overlay==i,top)
	if selected and op.s.objects.has(selected):
		details(op.s.objects[selected])
	else:
		var box = GridContainer.new()
		box.columns = 2
		hud.column.add_child(box)
		for kind in op.config.items:
			var spec = op.config.items[kind]
			var b = hud.button(spec[0]+" · "+("%dk" % (spec[1]/1000) if spec[1] else "Quà"),choose.bind(kind),tool==kind,box)
			b.add_theme_font_size_override("font_size",14)
			b.custom_minimum_size = Vector2(160,37)
			b.disabled = kind=="sign" and not op.s.quest.reward
		if tool=="jet":
			var h = hud.bar()
			hud.button("−",change_row.bind(-1),false,h)
			hud.line("Luống %d" % (row+1),17,hud.INK,true,h)
			hud.button("+",change_row.bind(1),false,h)
		else:
			hud.button("Chọn, chuyển, tháo hoặc mở van",choose.bind(""),tool=="")
		info = hud.line("",15,hud.INK,true)
		info.custom_minimum_size.y = 51
		hud.button("Xác nhận tuyến / vị trí",commit,true).disabled = not tool
		hud.button("Giếng, bộ tưới, máy và đất cũ",g.menu.bind("build"))
		var lower = hud.bar()
		hud.button("Điều hành",g.menu.bind("manage"),false,lower)
		hud.button("Trở về · Esc",g.back,false,lower)
	preview()

func layer(i):
	overlay = i
	refresh()

func choose(kind):
	selected = ""
	removing = false
	guide = false
	tool = kind
	moving = ""
	warning = ""
	path.clear()
	drag = false
	refresh()

func change_row(by):
	row = posmod(row+by,g.farm.d.rows.size())
	refresh()

func details(o):
	info = null
	hud.line(op.config.items[o.kind][0]+"   ·   "+o.id,20,hud.INK,true)
	hud.line("Ô %d, %d  ·  Đã trả %s" % [o.p.x,o.p.y,hud.money(o.paid)],15,hud.MUTED)
	if o.kind in ["tank","valve","panel","pump","jet"]:
		hud.button(("Ngắt nạp" if o.on else "Nạp từ giếng") if o.kind=="tank" else ("Đóng / Tắt" if o.on else "Mở / Bật"),switch.bind(o.id),true)
	if o.kind in ["pump","jet"]:
		hud.button("Ưu tiên · %d / 3" % o.priority,priority.bind(o))
	if o.kind=="store":
		hud.button("Nâng 90 kg · 90.000 đ",upgrade.bind(o.id)).disabled = o.level>0
		hud.line("Tồn %d g  ·  Giữ chỗ %d g" % [op.stock(o),op.reserved(o.id)],15)
	hud.button("Di chuyển",relocate.bind(o)).disabled = not op.idle(o)
	if removing:
		hud.line("Mất kết nối luống %s. Nước trong bể bị tháo sẽ mất." % str(op.affected(o.id)),15,hud.RUST)
		hud.button("Tháo · Hoàn "+hud.money(op.refund(o)),demolish.bind(o.id),true)
	elif o.kind!="sign":
		hud.button("Xem trước tháo dỡ",review)
	if layers.size()>1:
		hud.button("Chọn lớp khác ở ô này",cycle_layer)
	if warning: hud.line(warning,15,hud.RUST)
	hud.button("Về danh mục",choose.bind(""))

func cycle_layer():
	selected = layers[(layers.find(selected)+1)%layers.size()]
	removing = false
	refresh()

func upgrade(id):
	warning = "" if op.upgrade(id) else "Cần 90.000 đ khả dụng"
	changed()

func priority(o):
	o.priority = o.priority%3+1
	refresh()

func switch(id):
	op.toggle(id)
	changed()

func relocate(o):
	moving = o.id
	tool = o.kind
	selected = ""
	rotation_index = o.rot
	row = maxi(0,o.row)
	path.clear()
	refresh()

func review():
	removing = true
	refresh()

func demolish(id):
	var err = op.dismantle(id)
	if err=="ok":
		selected = ""
		removing = false
		warning = ""
	else: warning = err
	changed()

func changed():
	g.village.sync(g.farm,0,Vector2.ZERO,-1,g.tool,false,0)
	aim()
	refresh()

func preview():
	plan = {}
	if is_instance_valid(info):
		if not tool:
			info.text = "Chọn trực tiếp trên bản đồ. Nhấn nút đổi lớp nếu đường, ống và dây cùng ô."
		else:
			plan = op.preview(tool,path if path else [hover],rotation_index,row,moving)
			info.text = "%s  ·  Còn %s\n%s" % [hud.money(plan.cost),hud.money(g.farm.available()-plan.cost),plan.error if plan.error else ("Mẫu · "+op.config.items[tool][0]+" · Xác nhận từng bước" if guide else ("Nhấn xác nhận để mua" if path else "Nhấp trái đặt · R xoay 90°"))]
		if warning: info.text = warning
	project_model()
	queue_redraw()

func commit():
	if not tool: return
	var result = op.build(tool,path if path else [hover],rotation_index,row,moving)
	if result!="ok":
		warning = result
		preview()
		return
	g.audio.play("build")
	path.clear()
	if moving: tool = ""
	moving = ""
	warning = "Đã đặt · Còn "+hud.money(g.farm.available())
	changed()
	if guide: suggest()

func trace(p):
	if path.is_empty(): path.append(p)
	var last = path.back()
	while last!=p and path.size()<800:
		last += Vector2i(signi(p.x-last.x),0) if last.x!=p.x else Vector2i(0,signi(p.y-last.y))
		path.append(last)

func handle(e) -> bool:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			if path or moving or selected: choose("")
			else: g.back()
			return true
		if e.keycode==KEY_R:
			rotation_index = (rotation_index+1)%4
			preview()
			return true
		if e.keycode in [KEY_Q,KEY_E]:
			angle += PI/4*(1 if e.keycode==KEY_E else -1)
			aim()
			return true
	if e is InputEventMouseMotion:
		if pan:
			center -= e.relative.rotated(-angle)*zoom/555.0
			center = center.clamp(Vector2(-13,-11),Vector2(13,9))
			aim()
		if e.position.x<898:
			hover = point_at(e.position)
			warning = ""
			if drag: trace(hover)
			preview()
		return false
	if not e is InputEventMouseButton: return false
	if not e.pressed and e.button_index==MOUSE_BUTTON_MIDDLE: pan = false
	if drag and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		drag = false
		preview()
		return true
	if e.position.x>=898: return false
	if not e.pressed: return true
	hover = point_at(e.position)
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom+(1.5 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1.5),8,39)
			aim()
		MOUSE_BUTTON_MIDDLE: pan = true
		MOUSE_BUTTON_RIGHT: choose("")
		MOUSE_BUTTON_LEFT:
			if guide:
				commit()
				return true
			if not tool:
				layers = []
				for k in ["valve","jet","solid","pipe","wire","road"]:
					var obj = op.at(k,hover)
					if obj: layers.append(obj.id)
				selected = layers.front() if layers else ""
				removing = false
				refresh()
			elif tool in op.LINES and not moving:
				path.clear()
				drag = true
				trace(hover)
			else: commit()
	preview()
	return true

func project(p,height:=0.16) -> Vector2:
	return camera.unproject_position(Vector3(p.x,height,p.y))

func tile(p,color,h:=0.16):
	var points = PackedVector2Array()
	for corner in [Vector2(-0.49,-0.49),Vector2(0.49,-0.49),Vector2(0.49,0.49),Vector2(-0.49,0.49)]:
		points.append(project(Vector2(p)+corner,h))
	draw_colored_polygon(points,color)
	draw_polyline(points+PackedVector2Array([points[0]]),Color("fffee249"),1.2,true)

func arrow(a,b,tint):
	var dir = (b-a).normalized()
	draw_line(a,b,tint,2.4,true)
	draw_colored_polygon(PackedVector2Array([b,b-dir.rotated(0.48)*8,b-dir.rotated(-0.48)*8]),tint)

func text_at(p,s,c):
	draw_string_outline(hud.bold,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,15,5,Color("18342e"))
	draw_string(hud.bold,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,15,c)

func _draw():
	var rect = op.rectangle()
	for x in range(rect.position.x,rect.end.x):
		for y in range(rect.position.y,rect.end.y):
			var p = Vector2i(x,y)
			tile(p,Color("26383332") if not op.terrain(p) else Color("b1e89517"))
			if x==rect.position.x or x==rect.end.x-1 or y==rect.position.y or y==rect.end.y-1:
				tile(p,Color("ffcf673a"))
	for i in g.farm.d.rows.size():
		var p = project(op.row_center(i),1.22)
		text_at(p,str(i+1),hud.PAPER)
	if overlay:
		var map = op.network.water if overlay==1 else op.network.power
		for p in map:
			var c = Color("5df2ff") if overlay==1 else hud.GOLD
			arrow(project(p-map[p],0.39),project(p,0.39),c)
		for alert in op.Water.alerts(op):
			text_at(project(alert.p,1.2),"!",Color("ff694f"))
	for o in op.s.objects.values():
		if o.kind in ["tank","pump","store"]:
			arrow(project(o.p,0.6),project(op.door(o),0.6),hud.GOLD)
			if o.kind!="store": arrow(project(o.p-op.DIR[o.rot],0.6),project(o.p,0.6),Color("63eeff"))
		if o.kind=="tank": text_at(project(o.p,1.8),"%d L" % o.liters,hud.PAPER)
		if o.kind=="valve": text_at(project(o.p,0.85),"Mở" if o.on else "Đóng",hud.PAPER)
		if o.kind=="jet" and overlay==1: arrow(project(o.p,1.2),project(op.row_center(o.row),1.2),Color("93eaff"))
		if o.id==selected: tile(o.p,Color("ffdb70c5"))
	if plan:
		var color = Color("ef554aa5") if plan.error else Color("48ecbeb8")
		for o in plan.parts:
			for p in op.cells(o):
				tile(p,color)
			if tool not in op.LINES:
				arrow(project(o.p),project(op.door(o)),hud.GOLD)
				if tool in ["tank","pump"]: arrow(project(o.p-op.DIR[o.rot]),project(o.p),Color("6feaff"))
				if tool=="jet":
					arrow(project(o.p),project(op.row_center(row)),hud.GOLD)
					for i in 48:
						var pt = Vector2(o.p)+Vector2.RIGHT.rotated(TAU*i/48)*4.6
						draw_circle(project(pt),2.5,hud.GOLD)
	if focus_pos!=null: draw_arc(project(focus_pos),30,0,TAU,32,hud.GOLD,4)
	if hover and not guide: text_at(project(hover)+Vector2(16,0),str(hover),hud.PAPER)
	draw_style_box(hud.style(hud.DEEP,12),Rect2(18,15,856,67))
	text_at(Vector2(37,42),"Kéo chuột giữa để di chuyển   ·   Q / E xoay nhìn   ·   Cuộn thu phóng   ·   Chuột phải hủy",hud.PAPER)
	var hint = "R xoay cửa  ·  Xanh là đầu vào, vàng là đầu ra  ·  Kéo đường, ống hoặc dây rồi xác nhận"
	if overlay:
		var active = op.Water.draws(op).size()
		hint = "Bơm %d đang chạy   ·   Điện %d / %d   ·   %d béc đang tưới   ·   %d cảnh báo" % [active,active*op.config.watts,op.objects("panel").filter(func(b):return b.on).size()*op.config.power,op.s.cycles.size(),op.Water.alerts(op).size()]
	text_at(Vector2(37,66),hint,hud.GOLD)

func suggest():
	var instructions = [
		["store",-5,5,-5,5,2],["road",-5,4,-5,2,0],
		["tank",-10,0,-10,0,3],["pipe",-9,0,-9,0,0],["pipe",-11,0,-11,-1,0],
		["pump",-11,-2,-11,-2,2],["panel",-12,-1,-12,-1,0],["wire",-12,-2,-12,-2,0],
		["pipe",-11,-3,-11,-9,0],["pipe",-10,-9,-7,-9,0],["pipe",-7,-8,-7,0,0],
		["valve",-7,-8,-7,-8,0],["jet",-7,0,-7,0,0],["jet",-7,-3,-7,-3,1],["jet",-7,-7,-7,-7,2]]
	guide = true
	selected = ""
	moving = ""
	warning = ""
	drag = false
	center = Vector2(-2,-1)
	zoom = 24
	angle = 0
	aim()
	for ins in instructions:
		path.clear()
		trace(Vector2i(ins[1],ins[2]))
		trace(Vector2i(ins[3],ins[4]))
		if path.all(func(p):return not op.at(ins[0],p).is_empty()): continue
		tool = ins[0]
		rotation_index = ins[5]
		if tool=="jet": row = ins[5]
		refresh()
		return
	choose("")
	warning = "Khu A đã đủ thiết bị · Đóng bảng để chạy"
	preview()
