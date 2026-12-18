extends RefCounted
const DIR = [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT]

static func flood(nodes,seeds,arrows:Dictionary) -> Dictionary:
	var queue = []
	var visited = {}
	for p in seeds:
		if nodes.has(p):
			queue.append(p)
			visited[p] = true
	var index = 0
	while index<queue.size():
		var p = queue[index]
		index += 1
		for dir in DIR:
			var to = p+dir
			if nodes.has(to) and not visited.has(to):
				queue.append(to)
				visited[to] = true
				arrows[to] = dir
	return visited

static func adjacent(p):
	return [p+Vector2i.LEFT,p+Vector2i.RIGHT,p+Vector2i.UP,p+Vector2i.DOWN]

# Locate the break on the connected side of this device. An unrelated gap
# on a different branch must never steal the camera focus.
static func fault(op,nodes,ends,kind,default_pos,reason,valves:=[]):
	var island = flood(nodes,ends,{})
	for p in valves:
		if p in ends or adjacent(p).any(func(q):return island.has(q)):
			return {"text":"Van đang đóng","p":p}
	for p in op.s.gaps:
		if op.s.gaps[p]==kind and (p in ends or adjacent(p).any(func(q):return island.has(q))):
			return {"text":reason,"p":p}
	return {"text":reason,"p":default_pos}

# Ports on opposite sides of the tank and pump keep intake and output distinct.
static func graph(op,skip:="") -> Dictionary:
	var water = {}
	var power = {}
	var valves = []
	var net = {"feed":{},"pumps":{},"jets":{},"water":{},"power":{},"errors":{}}
	var devices = []
	for o in op.s.objects.values():
		if o.id==skip: continue
		devices.append(o)
		match o.kind:
			"pipe","jet","valve": water[o.p] = true
			"panel","wire": power[o.p] = true
		if o.kind=="valve" and not o.on: valves.append(o.p)
	for p in valves: water.erase(p)
	var source = flood(water,adjacent(op.WELL),net.water)
	var out = {}
	for t in devices:
		if t.kind=="tank":
			net.feed[t.id] = source.has(t.p-DIR[t.rot]) and t.on
			out[t.id] = t.p+DIR[t.rot]
	var sources = {}
	for panel in devices:
		if panel.kind=="panel" and panel.on:
			sources[panel.id] = flood(power,[panel.p],net.power)
	flood(water,out.values(),net.water)
	for pump in devices:
		if pump.kind!="pump": continue
		var input = flood(water,[pump.p-DIR[pump.rot]],{})
		var output = flood(water,[pump.p+DIR[pump.rot]],net.water)
		var tanks = []
		for id in out:
			if input.has(out[id]): tanks.append(id)
		var panels = []
		for id in sources:
			if adjacent(pump.p).any(func(p):return sources[id].has(p)): panels.append(id)
		if not panels:
			net.errors[pump.id] = fault(op,power,adjacent(pump.p),"wire",pump.p,"Thiếu điện cho bơm")
		elif not tanks:
			net.errors[pump.id] = fault(op,water,[pump.p-DIR[pump.rot]],"pipe",pump.p,"Mất ống từ bể đến bơm",valves)
		net.pumps[pump.id] = {"tanks":tanks,"panels":panels,"reach":output}
	for j in devices:
		if j.kind!="jet": continue
		var options = []
		for id in net.pumps:
			if net.pumps[id].reach.has(j.p): options.append(id)
		net.jets[j.id] = options
		if options.is_empty():
			var issue = fault(op,water,[j.p],"pipe",j.p,"Đứt ống",valves)
			if issue.p==j.p and not j.p in valves: issue.text = "Chưa nối đầu ra bơm"
			net.errors[j.id] = issue
	return net

static func draws(op) -> Dictionary:
	var used = {}
	for run in op.s.cycles.values():
		if not used.has(run.pump): used[run.pump] = []
		used[run.pump].append(run.jet)
	return used

static func budget(op,panels:Array) -> int:
	var n = panels.size()*int(op.config.power)
	for id in draws(op):
		var p = op.network.pumps.get(id,{})
		if p and p.panels.any(func(k):return k in panels): n -= int(op.config.watts)
	return n

static func needed(op,i:int) -> bool:
	var r = op.f.d.rows[i]
	return r.due<0 or (r.due>0 and op.f.speed(r)<1)

static func possible(op,run,net) -> bool:
	var objects = op.s.objects
	if not objects.has(run.jet) or not objects.has(run.pump) or not objects.has(run.tank): return false
	var pump = net.pumps.get(run.pump,{})
	return pump and objects[run.jet].on and objects[run.pump].on and run.pump in net.jets.get(run.jet,[]) and run.tank in pump.tanks and pump.panels.size()*op.config.power>=op.config.watts

static func cancel(op,i):
	var run = op.s.cycles[i]
	var tank = op.s.objects.get(run.tank)
	if tank:
		tank.liters = minf(op.config.tank_l,tank.liters+run.left*op.config.liters/op.config.spray)
	op.s.cycles.erase(i)

static func reconcile(op):
	for i in op.s.cycles.keys():
		var r = op.s.cycles[i]
		if not needed(op,i) or not possible(op,r,op.network) or budget(op,op.network.pumps[r.pump].panels)<0:
			cancel(op,i)

static func schedule(op):
	var pending = []
	var devices = op.s.objects
	for id in op.network.jets:
		var j = devices[id]
		if j.on and not op.s.cycles.has(j.row) and needed(op,j.row): pending.append(j)
	if not pending: return
	pending.sort_custom(func(a,b):return a.priority>b.priority if a.priority!=b.priority else a.turn<b.turn)
	var pumps = op.objects("pump")
	pumps.sort_custom(func(a,b):return a.priority>b.priority if a.priority!=b.priority else a.get("turn",0)<b.get("turn",0))
	for pump in pumps:
		var p = op.network.pumps[pump.id]
		if not pump.on or not p.panels or not p.tanks: continue
		for jet in pending:
			if op.s.cycles.has(jet.row) or not p.reach.has(jet.p): continue
			var using = draws(op).get(pump.id,[])
			if using.size()>=op.config.jets or (not using and budget(op,p.panels)<op.config.watts): break
			for tank_id in p.tanks:
				var tank = devices[tank_id]
				if tank.liters+0.000001<op.config.liters: continue
				tank.liters = maxf(0,tank.liters-op.config.liters)
				op.s.turn += 1
				jet.turn = op.s.turn
				pump.turn = op.s.turn
				op.s.cycles[jet.row] = {"jet":jet.id,"tank":tank_id,"pump":pump.id,"left":op.config.spray}
				break

static func tick(op,dt:float):
	if not op.network.feed and not op.s.cycles: return
	reconcile(op)
	schedule(op)
	for id in op.network.feed:
		if not op.network.feed[id]: continue
		var tank = op.s.objects[id]
		var reserved = 0.0
		for run in op.s.cycles.values():
			if run.tank==id: reserved += run.left*op.config.liters/op.config.spray
		tank.liters = minf(op.config.tank_l-reserved,tank.liters+dt*op.config.fill)
	for i in op.s.cycles.keys():
		var run = op.s.cycles[i]
		var used = minf(dt,run.left)
		op.s.liters += used*op.config.liters/op.config.spray
		run.left -= used
		if run.left<0.000001:
			if op.f.water(i,true,true)=="ok":
				op.s.waterings[i] = op.s.waterings.get(i,0)+1
				op.s.quest.flags.water = true
			op.s.cycles.erase(i)
	schedule(op)

static func alerts(op) -> Array:
	var result = []
	var loads = draws(op)
	for id in op.network.jets:
		var j = op.s.objects[id]
		if op.s.cycles.has(j.row): continue
		var issue = op.network.errors.get(id,{}).duplicate()
		if not j.on:
			issue = {"text":"Béc đã tắt","p":j.p}
		else:
			for pid in op.network.jets[id]:
				var pump = op.s.objects[pid]
				var p = op.network.pumps[pid]
				issue = {"text":"","p":pump.p}
				if not pump.on: issue.text = "Bơm đã tắt"
				elif not p.panels or not p.tanks: issue = op.network.errors[pid]
				elif not needed(op,j.row): break
				elif not p.tanks.any(func(t):return op.s.objects[t].liters>=op.config.liters):
					issue.text = "Bể chưa đủ 10 lít"
					issue.p = op.s.objects[p.tanks[0]].p
				elif not loads.has(pid) and budget(op,p.panels)<op.config.watts: issue.text = "Chờ điện"
				elif loads.get(pid,[]).size()>=op.config.jets: issue.text = "Chờ lượt bơm"
				else: break
		if issue and issue.text:
			result.append({"text":"Béc luống %d · %s" % [j.row+1,issue.text],"p":issue.p,"row":j.row})
	for id in op.network.feed:
		if not op.network.feed[id]:
			result.append({"text":"Bể ngắt nạp từ giếng","p":op.s.objects[id].p})
	return result
