extends RefCounted

var config = JSON.parse_string(FileAccess.get_file_as_string("res://estate.json"))
var owner_ref:WeakRef
var f:
	get: return owner_ref.get_ref()
var s:Dictionary:
	get: return f.d.estate
var revision := 0
var network := {}
const Water = preload("res://scripts/utilities.gd")
const Crew = preload("res://scripts/crew.gd")

func inventory() -> int:
	var n = 0
	for store in objects("store"): n += stock(store)
	return n

func _init(owner):
	owner_ref = weakref(owner)

func initialize():
	f.d.estate = {"objects":{},"shifts":[],"staff":{},"claims":{},"loads":{},"receipts":[],
		"cycles":{},"liters":0.0,"turn":0,"gaps":{},"waterings":{},"reports":[],
		"quest":{"accepted":false,"reward":false,"name":"Mây Ngàn","flags":{}}}
	rebuild()

func rebuild():
	revision += 1
	network.clear()
	index_objects()
	network = Water.graph(self)
	Water.reconcile(self)

func toggle(id):
	var o = s.objects[id]
	o.on = not o.on
	if o.kind=="valve":
		if not o.on: s.quest.flags.closed = true
		elif s.quest.flags.get("closed"): s.quest.flags.reopened = true
	rebuild()

func affected(id) -> Array:
	var after = Water.graph(self,id)
	var list = []
	for j in network.jets:
		for p in network.jets[j]:
			var before = network.pumps[p]
			var data = after.pumps.get(p,{})
			if p not in after.jets.get(j,[]) or (before.tanks and not data.tanks) or (before.panels and not data.panels):
				list.append(s.objects[j].row+1)
				break
	return list

func held() -> int:
	var total = 0
	for shift in s.shifts:
		if shift.status in ["booked","active"]:
			total += shift.wage
	return total

func valid() -> bool:
	if not f.d.get("estate") is Dictionary or not s.has_all(["objects","shifts","staff","loads","claims","receipts","cycles","quest","gaps","turn","liters","waterings","reports"]):
		return false
	if not s.objects is Dictionary or not s.shifts is Array:
		return false
	for shift in s.shifts:
		if not shift is Dictionary or not shift.has_all(["id","status","wage","name"]):
			return false
	return held()<=f.d.cash and check_rights()

const DIR = [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT]
const LINES = ["road","pipe","wire"]
const SOLID = ["store","tank","pump","panel","sign"]
const WELL = Vector2i(-8,0)
const GATE = Vector2i(0,-10)
var layers := {}
var nav:AStarGrid2D

func row_center(i:int) -> Vector2i:
	return Vector2i(roundi(-3.6+floori(i/3.0)*7.2),roundi(-3.3*(i%3)))

func rectangle() -> Rect2i:
	return Rect2i(-12,-10,26 if f.d.owned.has("land") else 20,19)

func bed_cell(p:Vector2i) -> bool:
	for i in f.d.rows.size():
		if absf(p.y+3.3*(i%3))<0.9 and absf(p.x-(-3.6+floori(i/3.0)*7.2))<=2.8:
			return true
	return false

func terrain(p:Vector2i) -> bool:
	return p.x>=-13 and p.x<=14 and p.y>=-11 and p.y<=8 and not bed_cell(p) and not (
		p.x in [-9,-8] and p.y in [0,1] or p.x in [6,7,8,9] and p.y in [1,2,3] or p.x==-10 and p.y in [5,6])

func cells(o) -> Array:
	var result = [o.p]
	if o.kind=="store":
		var face = DIR[o.rot]
		var side = DIR[(o.rot+1)%4]
		for k in [-1,0,1]:
			if k: result.append(o.p+k*side)
			result.append(o.p+k*side-face)
	return result

func door(o) -> Vector2i:
	return o.p+DIR[o.rot]

func objects(kind:String) -> Array:
	return s.objects.values().filter(func(o):return o.kind==kind)

func at(kind:String,p:Vector2i) -> Dictionary:
	return layers.get(kind,{}).get(p,{})

func create_grid(solids:Dictionary) -> AStarGrid2D:
	var grid = AStarGrid2D.new()
	grid.region = Rect2i(-13,-11,28,20)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for x in range(-13,15):
		for y in range(-11,9):
			var p = Vector2i(x,y)
			if not terrain(p) or solids.has(p):
				grid.set_point_solid(p)
			elif at("road",p):
				grid.set_point_weight_scale(p,1/config.road_bonus)
	return grid

func index_objects():
	layers.clear()
	for k in config.items:
		layers[k] = {}
	layers.solid = {}
	for o in s.objects.values():
		for p in cells(o):
			layers[o.kind][p] = o
			if o.kind in SOLID:
				layers.solid[p] = o
	nav = create_grid(layers.solid)

func near_row(i:int) -> Vector2i:
	return row_center(i)+(Vector2i.UP if i%3==2 else Vector2i.DOWN)

func reachable(grid,p:Vector2i) -> bool:
	return grid.is_in_boundsv(p) and not grid.is_point_solid(p) and not grid.get_id_path(GATE,p).is_empty()

func occupied(p:Vector2i) -> bool:
	var player = Vector2(f.d.player.x,f.d.player.z)
	if absf(player.x-p.x)<0.84 and absf(player.y-p.y)<0.84: return true
	for a in s.staff.values():
		if a.pos.distance_to(Vector2(p))<0.95: return true
	return false

func preview(kind:String,path:Array,rot:=0,row:=-1,moving:="") -> Dictionary:
	var result = {"error":"","cost":0,"parts":[]}
	if not f.d.fair.active or not config.items.has(kind) or path.is_empty():
		result.error = "Chọn hạng mục và vị trí trong vườn"
		return result
	var old = s.objects.get(moving,{})
	if moving!="" and (not old or old.kind!=kind or not idle(old)):
		result.error = "Cần dừng thiết bị và dọn trống trước khi di chuyển"
		return result
	var seen = {}
	for point in path:
		var p = Vector2i(point)
		if seen.has(p): continue
		seen[p] = true
		if kind in LINES and at(kind,p) and moving=="": continue
		var item = {"kind":kind,"p":p,"rot":posmod(rot,4),"row":row,"paid":int(config.items[kind][1]),"priority":1,"on":true}
		result.parts.append(item)
		if moving=="": result.cost += item.paid
		var problem = placement(item,moving)
		if problem!="" and result.error=="": result.error = problem
		if kind not in LINES: break
	if result.parts.is_empty(): result.error = "Tuyến đã có"
	if result.error=="" and f.available()<result.cost:
		result.error = "Thiếu %d đ · Hái và bán chè để bổ sung vốn" % (result.cost-f.available())
	return result

func placement(item,moving:String) -> String:
	var k = item.kind
	if k=="jet":
		if item.row<0 or item.row>=f.d.rows.size() or item.p.distance_to(row_center(item.row))>4.6:
			return "Chọn luống cách béc tối đa 4,6 ô"
	if k=="sign" and (not s.quest.reward or (objects("sign") and moving=="") or item.p.y> -8 or absi(item.p.x)>3):
		return "Biển thưởng chỉ đặt một lần ở cổng"
	var solids = layers.solid.duplicate()
	var previous = s.objects.get(moving,{})
	if previous:
		for p in cells(previous): solids.erase(p)
	for p in cells(item):
		if p.y < -10: return "Sườn dốc ngoài vườn"
		if not rectangle().has_point(p): return "Ngoài đất sở hữu"
		if not terrain(p) and not (p==Vector2i(-9,0) and k=="pipe"):
			return "Vướng luống, giếng, cây hoặc nền máy cũ"
		for layer in config.items:
			var other = at(layer,p)
			if not other or other.id==moving: continue
			if layer==k or k in SOLID or layer in SOLID or (k not in LINES and layer not in LINES):
				return "Chồng lên "+config.items[layer][0]
		if k in SOLID:
			if occupied(p): return "Vướng người đang đứng"
			if p==GATE or p==Vector2i(-8,2): return "Chắn lối giếng hoặc chợ"
			solids[p] = item
	if k not in SOLID: return ""
	var grid = create_grid(solids)
	var access = [Vector2i(-8,2),Vector2i(0,4)]
	if k=="store": access.append(door(item))
	for o in objects("store"):
		if o.id!=moving: access.append(door(o))
	for i in f.d.rows.size(): access.append(near_row(i))
	for load in s.loads.values():
		if not load.carrier: access.append(load.p)
	for a in s.staff.values(): access.append(Vector2i(a.pos.round()))
	var player = Vector2i(roundi(f.d.player.x),roundi(f.d.player.z))
	if nav.is_in_boundsv(player) and not nav.is_point_solid(player): access.append(player)
	for point in access:
		if not reachable(grid,point): return "Chắn cửa hoặc lối đi tới "+str(point)
	return ""

func build(kind:String,path:Array,rot:=0,row:=-1,moving:="") -> String:
	var plan = preview(kind,path,rot,row,moving)
	if plan.error: return plan.error
	var ids = []
	for o in plan.parts:
		if moving!="":
			var prev = s.objects[moving]
			prev.p = o.p
			prev.rot = o.rot
			prev.row = o.row
			ids.append(moving)
			break
		o.id = f.uid("CT")
		if kind=="store": o.merge({"stock":[],"level":0})
		if kind=="tank": o.liters = 0.0
		if kind=="jet": o.turn = 0
		s.objects[o.id] = o
		s.gaps.erase(o.p)
		ids.append(o.id)
	if plan.cost:
		f.record("Xây "+config.items[kind][0],-plan.cost,{"build":ids})
	rebuild()
	flags()
	return "ok"

func idle(o) -> bool:
	if o.kind=="store": return not o.stock and not reserved(o.id)
	if o.kind=="tank" and o.liters>0: return false
	for run in s.cycles.values():
		if o.id in [run.tank,run.jet,run.pump]: return false
	return true

func refund(o) -> int:
	return int(o.paid*0.6)

func dismantle(id:String) -> String:
	if not s.objects.has(id): return "Không có công trình"
	var o = s.objects[id]
	if o.kind=="store" and not idle(o): return "Kho còn hàng hoặc có chuyến tới"
	if o.kind=="sign": return "Biển là quà tặng"
	if o.kind in ["pipe","wire","valve"]: s.gaps[o.p] = o.kind
	s.objects.erase(id)
	f.record("Hoàn "+config.items[o.kind][0],refund(o),{"refund":id})
	rebuild()
	return "ok"

func upgrade(id:String) -> bool:
	var store = s.objects.get(id,{})
	if not store or store.kind!="store" or store.level or f.available()<config.upgrade: return false
	store.level = 1
	store.paid += int(config.upgrade)
	f.record("Nâng kho tre",-int(config.upgrade),{"build":[id]})
	revision += 1
	return true

func grams(lot) -> int:
	return lot.qty*(1 if lot.kind=="fresh" else int(f.c.pack_g))

func stock(o) -> int:
	var n = 0
	for lot in o.stock: n += grams(lot)
	return n

func reserved(id:String) -> int:
	var n = 0
	for claim in s.claims.values():
		if claim.store==id: n += claim.qty
	for load in s.loads.values():
		if load.store==id: n += grams(load.lot)
	return n

func space(o) -> int:
	return int(config.capacity[o.level])-stock(o)-reserved(o.id)

func receive(store,lot,carrier):
	store.stock.append(lot)
	s.receipts.append({"id":f.uid("PN"),"lot":lot.duplicate(true),"store":store.id,"at":f.d.time,"carrier":carrier})

func transfer(id:String,lot_id:String,qty:int,deposit:bool) -> String:
	var store = s.objects.get(id,{})
	if not store or store.kind!="store" or qty<=0: return "Lượng không hợp lệ"
	var source = f.d.bag if deposit else store.stock
	for lot in source:
		if lot.id!=lot_id or lot.qty<qty: continue
		var part = lot.duplicate(true)
		part.qty = qty
		if grams(part)>(space(store) if deposit else f.c.basket_g-f.weight()):
			return "Thiếu chỗ trống"
		if qty==lot.qty:
			source.erase(lot)
		else:
			part.source_id = lot.get("source_id",lot.id)
			part.id = f.uid("Tách")
			lot.qty -= qty
		if deposit: receive(store,part,"Bạn")
		else: f.d.bag.append(part)
		return "ok"
	return "Không đủ hàng"

func withdraw_batch(id:String) -> bool:
	var o = s.objects.get(id,{})
	if not o or o.kind!="store" or f.c.basket_g-f.weight()<f.c.dryer.input_g: return false
	var need = int(f.c.dryer.input_g)
	var plan = {}
	for lot in o.stock:
		if lot.kind=="fresh" and not lot.get("marked",false):
			plan[lot.id] = mini(need,lot.qty)
			need -= plan[lot.id]
			if not need: break
	if need: return false
	for key in plan: transfer(id,key,plan[key],false)
	return true

func flags():
	var flags = s.quest.flags
	if objects("store"):
		flags.store = true
		for store in objects("store"):
			var first = door(store)
			if at("road",first):
				var linked = Water.flood(layers.road,[first],{})
				for cell in linked:
					for i in f.d.rows.size():
						if cell.distance_to(near_row(i))<=1.5:
							flags.route = true
	return [flags.get("store",false) and flags.get("route",false),flags.get("hired",false),
		flags.get("market",false) and flags.get("receipt",false),flags.get("water",false) and flags.get("reopened",false),
		flags.get("paid",false) and flags.get("review",false)]

func reward(title:String) -> bool:
	if not s.quest.accepted or s.quest.reward or false in flags(): return false
	s.quest.name = title.strip_edges().left(21) if title.strip_edges() else "Mây Ngàn"
	s.quest.reward = true
	revision += 1
	return true

func reroute(id:String,other:String) -> bool:
	var old = s.objects.get(id)
	var target = s.objects.get(other)
	if not old or not target or target.kind!="store" or id==other or space(target)<reserved(id): return false
	for item in s.loads.values():
		if item.store==id:
			item.store = other
			if item.carrier:
				var j = s.staff[item.carrier].job
				j.p = door(target)
				j.rev = -1
	for claim in s.claims.values():
		if claim.store==id: claim.store = other
	return true

func check_rights() -> bool:
	if not s.staff is Dictionary or not s.loads is Dictionary or not s.claims is Dictionary or not s.cycles is Dictionary: return false
	var seen = {}
	for lot in f.d.bag: seen[lot.id] = true
	for key in s.objects:
		var o = s.objects[key]
		if not o is Dictionary or not o.has_all(["kind","p","rot","id","paid","priority","on","row"]) or o.id!=key or not config.items.has(o.kind): return false
		if o.kind=="jet" and (o.row<0 or o.row>=f.d.rows.size()): return false
		if o.kind=="store":
			if not o.has_all(["stock","level"]) or o.level not in [0,1]: return false
			for lot in o.stock:
				if seen.has(lot.id) or lot.qty<=0: return false
				seen[lot.id] = true
	for i in s.claims:
		var c = s.claims[i]
		var a = s.staff.get(c.name)
		if not a or a.job.get("kind")!="pick" or a.job.row!=i or f.d.rows[i].due!=0 or s.objects.get(c.store,{}).get("kind")!="store": return false
	for key in s.loads:
		var item = s.loads[key]
		if seen.has(key) or item.lot.id!=key or s.objects.get(item.store,{}).get("kind")!="store": return false
		if item.carrier and item.assigned!=item.carrier: return false
		if item.assigned and s.staff.get(item.assigned,{}).get("job",{}).get("load")!=key: return false
		seen[key] = true
	for a in s.staff.values():
		if not config.workers.has(a.name) or (a.shift and not Crew.current(self,a.name)): return false
		if a.job.get("kind")=="pick" and s.claims.get(a.job.row,{}).get("name")!=a.name: return false
		if a.job.get("kind") in ["deliver","fetch"] and s.loads.get(a.job.load,{}).get("assigned")!=a.name: return false
	for o in objects("store"):
		if space(o)<0: return false
	for i in s.cycles:
		var run = s.cycles[i]
		if not s.objects.has_all([run.jet,run.pump,run.tank]) or run.left<=0 or run.left>config.spray: return false
	for t in objects("tank"):
		var volume = t.liters
		for r in s.cycles.values():
			if r.tank==t.id: volume += r.left*config.liters/config.spray
		if t.liters<0 or volume>config.tank_l+0.0001: return false
	var wages = {}
	for tx in f.d.ledger:
		if tx.details.has("wage"):
			if wages.has(tx.details.wage): return false
			wages[tx.details.wage] = tx.id
	for sh in s.shifts:
		if (sh.status=="paid")!=wages.has(sh.id) or sh.paid!=wages.get(sh.id,""): return false
	return true
