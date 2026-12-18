extends RefCounted

static func terms(op,name,period,next_day:=false):
	var slots = op.config.shifts[period]
	var start = op.f.dawn()+slots[0]
	if next_day or start<op.f.d.time: start += op.f.c.day_seconds
	return {"start":start,"end":start+slots[1]-slots[0],"wage":int(op.config.workers[name].wage*(1 if period=="Cả ngày" else 0.5))}

static func employee(name):
	return {"name":name,"pos":Vector2(0,-10),"facing":0.0,"job":{},"xp":0,"quick":false,"strong":false,
		"wait":"","shift":"","activity":"Nghỉ","event":0,"sound":"","rest":false}

static func contract(op,name,period,rows:Array,method:int,store:String,options:={},repeat_from:="") -> String:
	if not op.f.d.fair.active or not op.config.workers.has(name) or not op.config.shifts.has(period):
		return "Cần tham gia Chợ phiên"
	if rows.is_empty() or rows.any(func(i):return i<0 or i>=op.f.d.rows.size()) or method not in [0,1,2]:
		return "Chọn luống và cách hái"
	var pay = terms(op,name,period,repeat_from!="")
	if op.f.available()<pay.wage: return "Thiếu %d đ tiền công · Có thể bán chè tươi" % (pay.wage-op.f.available())
	var cap = options.get("budget",0)
	if options.get("repeat",false) and cap<pay.wage: return "Đã chạm trần ngân sách"
	for sh in op.s.shifts:
		if sh.name==name and sh.status in ["active","booked"] and sh.start<pay.end and sh.end>pay.start:
			return "Đã có ca trùng giờ"
	var id = op.f.uid("Ca")
	var a = op.s.staff.get(name,employee(name))
	op.s.staff[name] = a
	var spec = op.config.workers[name]
	pay.merge({"id":id,"name":name,"period":period,"rows":rows.duplicate(),"method":method,"store":store,
		"options":options.duplicate(true),"role":options.get("role",spec.job),"status":"booked",
		"picked":0,"moved":0,"tasks":0,"water":0,"wait":{},"paid":"","reason":"","handoffs":0})
	op.s.shifts.append(pay)
	op.s.quest.flags.hired = true
	if pay.start<=op.f.d.time: begin(op,a,pay)
	return "ok"

static func begin(op,a,sh):
	sh.status = "active"
	a.shift = sh.id
	a.wait = ""
	sh.water_start = op.s.liters

static func train(op,name,skill):
	var a = op.s.staff[name]
	if a.shift or a.job or a.xp<2 or skill not in ["quick","strong"] or a[skill]: return false
	a.xp -= 2
	a[skill] = true
	return true

static func current(op,name):
	var a = op.s.staff[name]
	for sh in op.s.shifts:
		if sh.id==a.shift: return sh
	return {}

static func release(op,a):
	var job = a.job
	if job.get("kind")=="pick":
		op.s.claims.erase(job.row)
	if job.get("kind")=="fetch" and op.s.loads.has(job.load):
		op.s.loads[job.load].assigned = ""
	a.job = {}

static func settle(op,sh,early:=false):
	if sh.status=="booked" and sh.start>op.f.d.time:
		sh.status = "cancel"
		return true
	if sh.status!="active": return false
	var a = op.s.staff[sh.name]
	if a.job.get("kind") not in ["deliver","fetch"]:
		release(op,a)
	sh.status = "paid"
	sh.ended = op.f.d.time
	sh.inventory = op.inventory()
	sh.auto_water = op.s.liters-sh.water_start
	op.f.record("Công "+a.name,-sh.wage,{"wage":sh.id})
	sh.paid = op.f.d.ledger.back().id
	op.s.quest.flags.paid = true
	if not a.job:
		a.shift = ""
		a.activity = "Hết ca"
		a.wait = ""
	if not early and sh.options.get("repeat",false):
		var options = sh.options.duplicate(true)
		options.budget -= sh.wage
		var result = contract(op,a.name,sh.period,sh.rows,sh.method,sh.store,options,sh.id)
		if result!="ok": sh.reason = "Dừng lặp · "+result
	return true

static func tick(op,dt):
	var now = op.f.d.time
	for sh in op.s.shifts.duplicate():
		if sh.status=="booked" and sh.start<=now and sh.start<op.f.d.day*op.f.c.day_seconds:
			var a = op.s.staff[sh.name]
			if not a.shift: begin(op,a,sh)
		if sh.status=="active" and sh.end<=now:
			settle(op,sh)
	var workers = op.s.staff.values().filter(func(a):return a.shift!="")
	workers.sort_custom(func(a,b):return current(op,a.name).options.get("priority",1)>current(op,b.name).options.get("priority",1))
	for a in workers:
		var sh = current(op,a.name)
		var offset = now-sh.start
		a.rest = sh.period=="Cả ngày" and offset>=390 and offset<450
		if a.rest and a.job.get("kind")!="deliver":
			a.activity = "Nghỉ trưa"
			continue
		if sh.status=="paid" and not a.job:
			a.shift = ""
			a.activity = "Hết ca"
			continue
		a.wait = ""
		if not a.job and sh.status=="active":
			assign(op,a,sh)
		if a.job: work(op,a,sh,dt)
		if a.wait and sh.status=="active":
			sh.wait[a.wait] = sh.wait.get(a.wait,0.0)+dt
			if not sh.has("places"): sh.places = {}
			var point = Vector2i(a.pos.round())
			if a.wait=="Kho thiếu chỗ" and op.objects("store"):
				point = op.door(op.s.objects.get(sh.store,op.objects("store")[0]))
			elif a.wait.begins_with("Luống "):
				point = op.row_center(a.wait.split(" ")[1].to_int()-1)
			sh.places[a.wait] = point

static func capacity(op,a):
	return int(op.config.workers[a.name].carry)+(1000 if a.strong else 0)

static func target_store(op,sh,qty):
	var preferred = op.s.objects.get(sh.store,{})
	if preferred and op.space(preferred)>=qty: return preferred
	if sh.options.get("alternate",true) or not sh.store:
		for o in op.objects("store"):
			if op.space(o)>=qty: return o
	return {}

static func matches(op,sh,i):
	return i in sh.rows and sh.options.get("variety","") in ["",op.f.d.rows[i].variety]

static func job(op,a,kind,p,row=-1,load_id="",duration=0.0):
	a.job = {"kind":kind,"p":p,"row":row,"load":load_id,"start":op.f.d.time,"progress":0.0,"duration":duration,
		"path":[],"rev":-1}

static func collect_job(op,a,sh) -> bool:
	var best = {}
	var earliest = INF
	for item in op.s.loads.values():
		if item.carrier or item.assigned or item.row not in sh.rows: continue
		if sh.options.get("variety","") not in ["",item.lot.variety]: continue
		if op.grams(item.lot)>capacity(op,a): continue
		var drop = op.f.Q.drop_at(item.lot,op.f.d.time)
		if drop<0: drop = item.lot.at+10000
		if drop<earliest:
			earliest = drop
			best = item
	if not best: return false
	best.assigned = a.name
	job(op,a,"fetch",best.p,best.row,best.lot.id)
	return true

static func assign(op,a,sh):
	a.activity = "Chờ việc"
	if sh.role=="haul" and collect_job(op,a,sh): return
	var dry = -1
	var ready = -1
	var reason = "Chờ lứa mới"
	var store = {}
	for i in sh.rows:
		if not matches(op,sh,i): continue
		var row = op.f.d.rows[i]
		if op.Water.needed(op,i) and not op.s.cycles.has(i):
			if not sh.options.get("manual",true):
				reason = "Luống %d thiếu nước" % (i+1)
			elif dry<0 and not op.s.staff.values().any(func(w):return w.job.get("row")==i and w.job.get("kind") in ["well","water"]):
				dry = i
		if row.due!=0 or op.s.claims.has(i) or op.f.picking==i or sh.role=="haul" or ready>=0: continue
		if row.get("hold_until",0)>op.f.d.time: continue
		var qty = op.f.harvest_info(i,sh.method).qty
		store = target_store(op,sh,qty)
		if not store:
			reason = "Kho thiếu chỗ" if op.objects("store") else "Chưa có kho"
		elif capacity(op,a)>=qty: ready = i
	if dry>=0 and (ready<0 or sh.role=="care"):
		job(op,a,"well",Vector2i(-8,2),dry,"",1.0)
	elif ready>=0:
		var info = op.f.harvest_info(ready,sh.method)
		var duration = info.seconds*(0.9 if a.quick else 1.0)*(0.85 if a.name=="Lan" and sh.method==0 else 1.0)
		op.s.claims[ready] = {"name":a.name,"qty":info.qty,"store":store.id}
		job(op,a,"pick",op.near_row(ready),ready,"",duration)
		a.job.progress = op.f.d.rows[ready].get("partial",0.0)*duration
	elif not collect_job(op,a,sh):
		a.wait = reason

static func walk(op,a,dt) -> bool:
	var j = a.job
	if j.rev!=op.revision:
		var start = Vector2i(a.pos.round())
		j.path = op.nav.get_id_path(start,j.p)
		j.rev = op.revision
		if not j.path:
			var obstacle = op.at("solid",j.p)
			a.wait = ("Vướng "+obstacle.id+" ở " if obstacle else "Tắc đường tới ")+str(j.p)
			j.rev = -1
			return false
	var distance = dt*op.config.workers[a.name].speed
	while j.path:
		var dest = Vector2(j.path[0])
		var diff = dest-a.pos
		if diff.length_squared()<0.00001:
			j.path.pop_front()
			continue
		a.facing = atan2(-diff.x,-diff.y)
		var bonus = op.config.road_bonus if op.at("road",j.path[0]) else 1.0
		var n = minf(distance*bonus,diff.length())
		a.pos = a.pos.move_toward(dest,n)
		distance -= n/bonus
		if distance<0.00001: return false
	return true

static func work(op,a,sh,dt):
	var j = a.job
	var i = j.row
	if j.kind in ["water","well"] and (not op.Water.needed(op,i) or op.s.cycles.has(i)):
		release(op,a)
		return
	var action = {"pick":"Hái","well":"Lấy nước","water":"Tưới","fetch":"Nhận sọt","deliver":"Nhập kho"}[j.kind]
	a.activity = action+" · Luống %d" % (i+1)
	if not walk(op,a,dt): return
	if j.kind in ["pick","water"]:
		a.facing = 0.0 if j.p.y>op.row_center(i).y else PI
	elif j.kind=="deliver":
		var store = op.s.objects[op.s.loads[j.load].store]
		a.facing = store.rot*PI/2
	elif j.kind=="well":
		a.facing = 0.0
	j.progress += dt
	if j.progress<j.duration: return
	match j.kind:
		"well":
			job(op,a,"water",op.near_row(i),i,"",1.2 if a.name=="Sơn" else 2.0)
		"water":
			if op.f.water(i,true,true)=="ok":
				sh.water += 10
				done(a,sh,"water")
			a.job = {}
		"pick":
			if not op.s.claims.has(i) or op.s.claims[i].name!=a.name or op.f.d.rows[i].due!=0:
				release(op,a)
				return
			var claim = op.s.claims[i]
			var lot = op.f.cut(i,op.f.harvest_info(i,sh.method),a.name)
			var item = {"lot":lot,"store":claim.store,"p":j.p,"carrier":"","assigned":"","row":i}
			op.s.loads[lot.id] = item
			op.s.claims.erase(i)
			sh.picked += lot.qty
			done(a,sh,["pluck","leaves","snip"][sh.method])
			a.job = {}
			for other in op.s.shifts:
				if other.role=="haul" and other.status=="active" and other.name!=a.name and i in other.rows and other.options.get("variety","") in ["",lot.variety] and other.end-op.f.d.time>6:
					return
			carry(op,a,item)
		"fetch":
			if not op.s.loads.has(j.load):
				a.job = {}
				return
			var item = op.s.loads[j.load]
			if item.lot.by!=a.name: sh.handoffs += 1
			carry(op,a,item)
		"deliver":
			var item = op.s.loads[j.load]
			op.receive(op.s.objects[item.store],item.lot,a.name)
			op.s.loads.erase(j.load)
			sh.moved += item.lot.qty
			done(a,sh,"basket")
			a.job = {}
			if sh.status=="paid": sh.inventory = op.inventory()

static func done(a,sh,sound):
	a.xp += 1
	sh.tasks += 1
	a.event += 1
	a.sound = sound

static func carry(op,a,item):
	item.carrier = a.name
	item.assigned = a.name
	job(op,a,"deliver",op.door(op.s.objects[item.store]),item.row,item.lot.id,0.75)

static func takeover(op,i) -> bool:
	if not op.s.claims.has(i): return false
	var a = op.s.staff[op.s.claims[i].name]
	var ratio = clampf(a.job.progress/a.job.duration,0,1)
	var row = op.f.d.rows[i]
	row.partial = ratio
	row.hold_until = op.f.d.time+8
	op.f.method(current(op,a.name).method)
	release(op,a)
	return true

static func intercept(op,id) -> bool:
	var item = op.s.loads.get(id)
	if not item or op.f.weight()+op.grams(item.lot)>op.f.c.basket_g: return false
	var pos = Vector2(item.p) if not item.carrier else op.s.staff[item.carrier].pos
	if pos.distance_to(Vector2(op.f.d.player.x,op.f.d.player.z))>2.2: return false
	if item.assigned: op.s.staff[item.assigned].job = {}
	op.f.d.bag.append(item.lot)
	op.s.loads.erase(id)
	return true
