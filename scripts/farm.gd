extends RefCounted

# All deadlines are absolute seconds on the same clock. 0 = ripe, -1 = dry.
const VERSION = 3
var ops = preload("res://scripts/estate.gd").new(self)
const Homes = preload("res://scripts/households.gd")
const Q = preload("res://scripts/quality.gd")
const NAMES = {"sprinkler":"Bộ tưới", "dryer":"Bộ sao sấy nhỏ", "land":"Đất liền kề"}
var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://balance.json"))
var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://fair.json"))
var d: Dictionary
var paused := false
var picking := -1
var held := 0.0

func _init():
	reset()

func reset():
	d = {"version":VERSION, "serial":0, "time":0.0, "day":1, "cash":int(c.capital),
		"rows":[], "bag":[], "water":int(c.can), "owned":{}, "machine":{},
		"ledger":[], "history":[], "work":{}, "player":{"id":"farmer","x":-2.6,"z":3.25,"yaw":0.0,"pitch":0.32,"zoom":5.0}}
	init_fair()
	add_rows(int(c.initial_rows), 0)
	ops.initialize()
	cancel()

func available() -> int:
	return d.cash-ops.held()

func init_fair():
	d.fair = {"active":false,"manual":false,"method":1,"seeds":{},"forecast":[],
		"rng":20261217,"homes":{},"quest":{"id":"MN-01","changed":false,"calendar":false,
		"compared":false,"ticket":false,"deadline":0.0,"paid":false,"retry":0.0}}

func invited() -> bool:
	return not d.fair.active and (d.fair.manual or cycles()>0)

func join() -> bool:
	if not invited():
		return false
	d.fair.active = true
	d.fair.seeds = {"Ngọc Sương":1,"Đồi Đỏ":1}
	for r in d.rows:
		r.ripe = d.time
	d.fair.forecast = ["Quang",roll_weather(d.day+1)]
	Homes.setup(self)
	return true

func seed_cost(name:String) -> int:
	return 0 if d.fair.seeds.get(name,0)>0 else int(rules.varieties[name].seed)

func buy_seed(name:String) -> bool:
	if not d.fair.active or not rules.varieties.has(name):
		return false
	var price = int(rules.varieties[name].seed)
	if price<=0 or price>available():
		return false
	d.fair.seeds[name] = d.fair.seeds.get(name,0)+1
	record("Giống "+name,-price,{"supply":true})
	return true

func plant(i:int,name:String) -> bool:
	if not d.fair.active or not rules.varieties.has(name) or i<0 or i>=d.rows.size():
		return false
	var r = d.rows[i]
	if r.due==0 and not (irrigated(i) or weather()=="Mưa"):
		return false
	if r.variety==name or r.has("queued") or r.due>0 or seed_cost(name)>0:
		return false
	if name!=c.variety:
		d.fair.seeds[name] -= 1
	if r.due==0:
		# Sprinklers and rain would otherwise leave no dry interval to plant.
		r.queued = name
	else:
		r.variety = name
		d.fair.quest.changed = true
	return true

func method(index:int):
	if not d.fair.active or index<0 or index>=rules.methods.size():
		return
	cancel()
	d.fair.method = index

func harvest_info(i:int, index:int=-1) -> Dictionary:
	if not d.fair.active:
		return {"qty":int(c.yield_g),"seconds":c.hold_seconds}
	var row = d.rows[i]
	var variety = rules.varieties[row.variety]
	var m = rules.methods[index if index>=0 else d.fair.method]
	var late = maxf(0,d.time-row.get("ripe",d.time)-variety.window)
	var tender = maxf(40,100-60*late/rules.tender_decay_seconds)
	return {"tender":tender,"at":d.time,"kind":"fresh","qty":int(variety.grams*m.percent/100),"seconds":m.seconds,"method":m.name,
		"skill":int(m.skill),"variety":row.variety,"health":int(row.get("health",rules.health))}

func add_rows(n:int, deadline:int):
	for i in n:
		d.rows.append({"id":"MN-%02d" % (d.rows.size()+1), "due":deadline,
			"variety":c.variety, "picked":0, "last":-1.0})

func uid(prefix:String) -> String:
	d.serial += 1
	return prefix + str(int(d.serial))

func season(day:int) -> int:
	return floori((day-1)/rules.season_days)%4

func roll_weather(day:int) -> String:
	var p = rules.chances[season(day)]
	d.fair.rng = (d.fair.rng*48271)%2147483647
	var roll = d.fair.rng%100
	return rules.weather[0 if roll<p[0] else (1 if roll<p[0]+p[1] else 2)]

func weather() -> String:
	return d.fair.forecast[0] if d.fair.active else "Quang"

func speed(row:Dictionary) -> float:
	return 0.85 if weather()=="Nắng gắt" and not row.get("care",false) else 1.0

func set_weather(name:String):
	var old = weather()
	if old==name:
		return
	d.fair.forecast[0] = name
	for i in d.rows.size():
		var r = d.rows[i]
		if r.due<0 and name=="Mưa":
			water(i,true)
		elif r.due>0:
			var previous = 0.85 if old=="Nắng gắt" and not r.get("care",false) else 1.0
			if name=="Mưa":
				r.care = true
			r.due = d.time+(r.due-d.time)*previous/speed(r)
			r.health = int(rules.health)-(10 if speed(r)<1 else 0)

	if not ops.s.cycles.is_empty(): ops.Water.reconcile(ops)

func advance(seconds:float, activity:String = "Nghỉ ngơi") -> bool:
	if paused or seconds<=0: return false
	if not ops.s.objects and not ops.s.shifts: return advance_part(seconds,activity)
	var end = minf(d.time+seconds,d.day*c.day_seconds)
	while end-d.time>0.0000001:
		var step = minf(end,(floor(d.time*4+0.0000001)+1)/4.0)-d.time
		ops.Water.schedule(ops)
		advance_part(step,activity)
		ops.Water.tick(ops,step)
		if ops.s.shifts and absf(d.time*4-round(d.time*4))<0.00000001:
			ops.Crew.tick(ops,0.25)
	return d.time>=d.day*c.day_seconds-0.0000001

func advance_part(seconds:float, activity:String) -> bool:
	if paused or seconds <= 0:
		return false
	var dt = minf(seconds, d.day*c.day_seconds - d.time)
	d.time += dt
	if d.fair.active:
		Homes.tick(self,d.time)
		var q = d.fair.quest
		if not q.paid and q.deadline>0 and d.time>=q.deadline:
			q.retry = q.deadline-rules.sessions[0][1]+rules.sessions[1][0]
			q.deadline = 0.0
	d.work[activity] = d.work.get(activity,0.0) + dt
	for row in d.rows:
		if row.due > 0 and row.due <= d.time:
			if d.fair.active:
				row.ripe = row.due
			row.due = 0
	return d.time >= d.day*c.day_seconds

func cycles() -> int:
	var n := int(d.rows[0].picked)
	for i in int(c.initial_rows):
		n = mini(n, int(d.rows[i].picked))
	return n

func next_day() -> bool:
	if cycles() < 2 and d.time < d.day*c.day_seconds:
		return false
	# Ending early skips the unused portion of this day, including machine time.
	var was_paused = paused
	paused = false
	advance(d.day*c.day_seconds - d.time, "Nghỉ qua đêm")
	paused = was_paused
	d.history.append(d.work)
	d.work = {}
	d.day += 1
	if d.fair.active:
		set_weather(d.fair.forecast[1])
		d.fair.forecast[1] = roll_weather(d.day+1)
		Homes.tick(self,d.time)
	cancel()
	return true

func amount(kind:String) -> int:
	var count := 0
	for lot in d.bag:
		if lot.kind == kind:
			count += int(lot.qty)
	return count

func weight() -> int:
	return amount("fresh") + amount("packs") * int(c.pack_g)

func cancel():
	picking = -1
	held = 0.0

func pick(i:int, delta:float) -> String:
	if paused or i < 0 or i >= d.rows.size() or d.rows[i].due != 0:
		cancel()
		return "Luống chưa có búp"
	if ops.s.claims.has(i): return "Nhấn E để nhận bàn giao"
	var info = harvest_info(i)
	if weight() + info.qty > c.basket_g:
		cancel()
		return "Gùi không đủ chỗ · Hãy mang chè đi cân"
	if picking != i:
		cancel()
		picking = i
		held = d.rows[i].get("partial",0.0)*info.seconds
	held += delta
	if held + 0.000001 < info.seconds:
		return ""
	cancel()
	d.bag.append(cut(i,info,d.player.id))
	return "ok"

func cut(i:int,info:Dictionary,by:String) -> Dictionary:
	var row = d.rows[i]
	row.erase("partial")
	row.due = -1
	row.last = d.time
	row.picked += 1
	var lot = {"id":uid("L"),"kind":"fresh","qty":info.qty,"origin":row.id,"at":d.time,"by":by}
	if d.fair.active:
		lot.merge(info)
	if row.has("queued"):
		row.variety = row.queued
		row.erase("queued")
		d.fair.quest.changed = true
	if irrigated(i) or weather()=="Mưa":
		water(i,true)
	return lot

func dawn() -> float:
	return (d.day-1)*c.day_seconds

func session() -> String:
	var now = d.time-dawn()
	for i in rules.sessions.size():
		var slot = rules.sessions[i]
		if now>=slot[0] and now<slot[1]:
			return "Phiên sáng" if i==0 else "Phiên chiều"
	return "Ngoài phiên"

func quest_step() -> int:
	var q = d.fair.quest
	if q.paid: return 4
	if not (q.changed and q.calendar): return 1
	if not (q.compared and q.ticket): return 2
	return 3

func next_noon() -> float:
	var noon = dawn()+rules.sessions[0][1]
	var buffer = rules.varieties["Ngọc Sương"].seconds+55
	return noon if noon-d.time>=buffer else noon+c.day_seconds

func accept_order() -> bool:
	var q = d.fair.quest
	if not d.fair.active or q.paid or q.deadline>0 or d.time<q.retry or session()=="Ngoài phiên":
		return false
	q.deadline = next_noon()
	return true

func eligible(at:float=-1) -> int:
	var total = 0
	for lot in d.bag:
		if qualifies(lot,d.time if at<0 else at):
			total += lot.qty
	return total

func qualifies(lot,at) -> bool:
	return lot.kind=="fresh" and lot.get("variety")=="Ngọc Sương" and Q.assess(lot,at).get("grade") in ["A","S"]

func order_parts() -> Array:
	var need = 2000
	var request = {}
	for lot in d.bag:
		if qualifies(lot,d.time) and need>0:
			request[lot.id] = mini(need,lot.qty)
			need -= request[lot.id]
	return [] if need>0 else select_lots(request)

func deliver() -> bool:
	var q = d.fair.quest
	if not d.fair.active or q.paid or q.deadline<=d.time or session()=="Ngoài phiên":
		return false
	var parts = order_parts()
	if parts.is_empty():
		return false
	debit(parts)
	q.paid = true
	record("Chén trà đầu mùa",40000,{"order":q.id,"lots":parts})
	return true

func irrigated(i:int) -> bool:
	return d.owned.has("sprinkler") and float(i) in c.sprinkler.rows

func water(i:int, auto := false, supplied := false) -> String:
	if i<0 or i>=d.rows.size():
		return "Không có luống"
	var r = d.rows[i]
	if r.due>0 and speed(r)<1:
		if not auto and d.water<=0:
			return "Bình hết nước"
		if not auto:
			d.water -= 1
		r.due = d.time+(r.due-d.time)*0.85
		r.care = true
		r.health = int(rules.health)
		return "ok"
	if r.due != -1:
		return "Luống đã đủ nước"
	if auto and not supplied and not irrigated(i) and weather()!="Mưa":
		return "Ngoài vùng tưới"
	if not auto:
		if d.water <= 0:
			return "Bình hết nước · Đến giếng để lấy thêm"
		d.water -= 1
	if d.fair.active:
		r.care = auto
		r.health = int(rules.health)-(10 if speed(r)<1 else 0)
		r.due = d.time+rules.varieties[r.variety].seconds/speed(r)
	else:
		r.due = d.time+c.grow_seconds
	return "ok"

func refill():
	d.water = int(c.can)

func record(label:String, value:int, details := {}):
	d.cash += value
	d.ledger.append({"id":uid("T"),"day":d.day,"at":d.time,"label":label,
		"value":value,"balance":d.cash,"details":details})

func buy(key:String) -> String:
	if not NAMES.has(key) or d.owned.has(key):
		return "Đã sở hữu"
	var price := int(c[key].price)
	if available() < price:
		return "Chưa đủ tiền"
	d.owned[key] = uid("A")
	if key == "land":
		var start_row = d.rows.size()
		add_rows(int(c.land.rows), -1)
		ops.rebuild()
		if weather()=="Mưa":
			for i in range(start_row,d.rows.size()):
				water(i,true)
	elif key == "sprinkler":
		for i in c.sprinkler.rows:
			water(int(i),true)
	if key=="land": ops.rebuild()
	record(NAMES[key],-price)
	return "ok"

# A selection maps stable lot IDs to grams or pack counts. Build a detached
# snapshot before mutating inventory, so preview and commit use identical data.
func select_lots(request:Dictionary) -> Array:
	var parts = []
	for lot in d.bag:
		if not request.has(lot.id):
			continue
		var n = request[lot.id]
		if not n is int or n<=0 or n>lot.qty:
			return []
		var part = lot.duplicate(true)
		part.qty = n
		parts.append(part)
	return parts if parts.size()==request.size() else []

func debit(parts:Array):
	var counts = {}
	for p in parts:
		counts[p.id] = p.qty
	for lot in d.bag:
		lot.qty -= counts.get(lot.id,0)
	d.bag = d.bag.filter(func(l):return l.qty>0)

func first(kind:String,qty:int) -> Dictionary:
	var result = {}
	for lot in d.bag:
		if lot.kind==kind and qty>0:
			result[lot.id] = mini(qty,lot.qty)
			qty -= result[lot.id]
	return result

func unit(lot:Dictionary, at:float=-1.0) -> int:
	var base = c.fresh_per_kg if lot.kind=="fresh" else c.pack_price
	var q = Q.assess(lot,d.time if at<0 else at)
	if q.is_empty():
		return int(base)
	var factor = rules.prices[q.grade]
	if q.has("grams"):
		# Old stock in mixed batches keeps its base price share.
		factor = 100+(factor-100)*q.grams/c.dryer.input_g
	var price = int(base*factor/100)
	return mini(price,lot.get("paid_per_kg",price))

func value(lot:Dictionary,n:int,at:float=-1.0) -> int:
	# Round down per lot, so splitting a sale cannot improve its return.
	return n*unit(lot,at)/(1000 if lot.kind=="fresh" else 1)

func sell_lots(request:Dictionary) -> String:
	var parts = select_lots(request)
	if not parts:
		return "Kiểm tra lại lượng bán"
	var total = 0
	for lot in parts:
		lot.price = unit(lot)
		lot.payout = value(lot,lot.qty)
		total += lot.payout
	debit(parts)
	record("Bà Hạnh · Cân chè",total,{"lots":parts})
	return "ok"

func quote(fresh:int, packs:int) -> int:
	return int(fresh*c.fresh_per_kg/1000) + packs*int(c.pack_price)

func sell(fresh:int, packs:int) -> String:
	if fresh < 0 or packs < 0 or fresh+packs == 0 or fresh > amount("fresh") or packs > amount("packs"):
		return "Không đủ hàng để cân"
	var plan = first("fresh",fresh)
	plan.merge(first("packs",packs))
	return sell_lots(plan)

func can_start() -> String:
	if not d.owned.has("dryer"):
		return "Chưa lắp máy"
	if not d.machine.is_empty():
		return "Máy đang bận" if remaining() > 0 else "Hãy lấy trà trong khay"
	if amount("fresh") < c.dryer.input_g:
		return "Chưa đủ chè tươi"
	if available() < c.dryer.cost:
		return "Thiếu tiền chạy máy"
	return "ok"

func batch_preview(ids:Array) -> Dictionary:
	var left = int(c.dryer.input_g)
	var plan = {}
	for id in ids:
		if plan.has(id):
			return {}
		for l in d.bag:
			if l.id==id and l.kind=="fresh" and left>0:
				plan[id] = mini(left,l.qty)
				left -= plan[id]
		if not plan.has(id):
			return {}
		if left==0:
			break
	if left>0:
		return {}
	var parts = select_lots(plan)
	var quality = Q.batch(parts,d.time,int(rules.process))
	var pack = {"kind":"packs","quality":quality}
	var names = []
	var cost = 0
	var raw = 0
	for lot in parts:
		var v = lot.get("variety",c.variety)
		if v not in names:
			names.append(v)
		cost += lot.qty*lot.get("paid_per_kg",0)
		raw += value(lot,lot.qty)
	return {"sources":parts,"quality":quality,"variety":" + ".join(names),"raw":raw,
		"revenue":value(pack,int(c.dryer.output)),"cost":int(c.dryer.cost)+ceili(cost/1000.0)}

func start(ids:Array=[]) -> String:
	var check = can_start()
	if check != "ok":
		return check
	var batch = batch_preview(ids if ids else first("fresh",int(c.dryer.input_g)).keys())
	if batch.is_empty():
		return "Chọn đủ chè tươi"
	debit(batch.sources)
	d.machine = batch
	d.machine.id = uid("M")
	d.machine.due = d.time+c.dryer.seconds
	record("Chi phí sao sấy",-int(c.dryer.cost),{"batch":d.machine.id,"sources":d.machine.sources})
	return "ok"

func remaining() -> float:
	return maxf(0.0,d.machine.get("due",0.0)-d.time)

func collect() -> String:
	if d.machine.is_empty() or remaining() > 0:
		return "Chưa có trà trong khay"
	if weight() + c.dryer.output*c.pack_g > c.basket_g:
		return "Gùi thiếu chỗ · Trà vẫn ở trong khay"
	d.bag.append({"id":uid("P"),"kind":"packs","qty":int(c.dryer.output),
		"origin":d.machine.id,"at":d.machine.due,"by":d.player.id,
		"quality":d.machine.get("quality",{}),"variety":d.machine.get("variety",c.variety),
		"sources":d.machine.sources,"cost":d.machine.get("cost",int(c.dryer.cost))})
	d.machine = {}
	return "ok"
