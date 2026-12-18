extends "res://scripts/village.gd"

const BOARDS = {"farm_board":Vector2(2.5,6.7),"recruit":Vector2(3.2,-58.0)}
var built:Node3D
var static_blocks := 0
var generation := -1
var visible_stores := {}
var actors := {}
var drops := {}
var sprinklers := {}
var audio
var water_sound := 0.0

func setup():
	super.setup()
	static_blocks = solids.size()

func v3(p,y:=0.0):
	return Vector3(p.x,y,p.y)

func crate(parent,p):
	pole(parent,p+Vector3.UP*0.148,0.42,0.296,"c68739","pail")
	for h in [0.06,0.159,0.28]:
		pole(parent,p+Vector3.UP*h,0.46+h*0.28,0.026,STRAW)
	ball(parent,p+Vector3.UP*0.31,Vector3(0.49,0.17,0.436),"78ac2c")

func bamboo(node,o):
	box(node,Vector3(0,0.106,-0.5),Vector3(3,0.212,2),WOOD)
	for x in [-1.35,1.35]:
		for z in [-1.3,0.3]:
			pole(node,Vector3(x,1.2,z),0.135,2.45,"b77936")
	for i in 24:
		pole(node,Vector3(i*0.116-1.334,1.2,-1.32),0.114,2.22,"d19642" if i%2 else "e3b264")
	for h in [0.24,0.84,1.44]:
		box(node,Vector3(0,h,-0.85),Vector3(2.77,0.098,0.74),DARK)
	roof(node,Vector3(0,2.34,-0.5),3.37,2.36,o.get("level",0)==1)
	if not o.has("id"): return
	var baskets = []
	for i in 12:
		var b = group(node,Vector3(i%4*0.63-0.945,0.302+floori(i/4.0)*0.6,-0.71))
		crate(b,Vector3.ZERO)
		baskets.append(b)
	var flap = group(node,Vector3(0,2.17,0.33))
	for i in 12:
		box(flap,Vector3(0,-0.077-0.145*i,0),Vector3(2.53,0.132,0.069),"bb7731" if i%2 else "e7b45d")
	var tag = label3(node,Vector3(0,3.55,-0.48),"Kho tre · "+o.id,0.0042)
	visible_stores[o.id] = [baskets,flap,tag]

func construct(op):
	solids.resize(static_blocks)
	if built: built.queue_free()
	built = group(self)
	visible_stores.clear()
	sprinklers.clear()
	for id in BOARDS:
		var p = BOARDS[id]
		var b = group(built,ground(p.x,p.y))
		pole(b,Vector3.UP*0.84,0.126,1.68,WOOD)
		box(b,Vector3.UP*1.42,Vector3(1.65,0.71,0.139),DARK)
		box(b,Vector3(0,1.42,0.079),Vector3(1.55,0.612,0.04),JADE)
		label3(b,Vector3(0,1.44,0.148),"Tuyển người" if id=="recruit" else "Điều hành",0.004)
	for o in op.s.objects.values():
		var p = v3(o.p)
		if o.kind in op.LINES:
			if o.kind=="road":
				box(built,p+Vector3.UP*0.046,Vector3(1,0.073,1),"bb7d46")
				for i in [-1,1]:
					ball(built,p+Vector3(0.28*i,0.09,0.17*i),Vector3(0.17,0.034,0.1),"e0aa66")
			else:
				var tint = "27859a" if o.kind=="pipe" else "e3a62c"
				var origin = p+Vector3.UP*(0.123 if o.kind=="pipe" else 0.19)
				pole(built,origin,0.178,0.094,tint)
				for dir in op.DIR:
					var end = o.p+dir
					if op.at(o.kind,end) or op.at("solid",end) or op.at("jet",end) or op.at("valve",end) or end==op.WELL:
						beam(built,origin,origin+v3(dir)*0.569,0.129 if o.kind=="pipe" else 0.057,tint,"rod")
			continue
		var node = group(built,p)
		node.rotation.y = o.rot*PI/2
		if o.kind in op.SOLID:
			for cell in op.cells(o): block(cell.x,cell.y,1,1,3.2 if o.kind=="store" else 1.64,built)
		model(node,o,op)
	bake()

func model(node,o,op):
	var p = node.position
	match o.kind:
		"store": bamboo(node,o)
		"sign":
			for x in [-0.43,0.43]:
				pole(node,Vector3(x,0.84,0),0.121,1.8,WOOD)
			box(node,Vector3.UP*1.5,Vector3(2.6,0.65,0.113),DARK)
			label3(node,Vector3(0,1.5,0.12),op.s.quest.name)
		"jet","valve":
			var h = 1.38 if o.kind=="jet" else 0.52
			pole(node,Vector3.UP*(h/2),0.112,h,JADE)
			pole(node,Vector3.UP*h,0.328,0.155,STRAW if o.on else RED)
			if o.kind=="valve":
				box(node,Vector3.UP*0.657,Vector3(0.74,0.124,0.128),JADE if o.on else RED)
			else:
				if not o.has("id"): return
				var arc = group(built)
				var target = v3(op.row_center(o.row),1.05)
				for i in range(1,18):
					var t = i/18.0
					ball(arc,(p+Vector3.UP*1.44).lerp(target,t)+Vector3.UP*(sin(PI*t)*0.85),Vector3(0.1,0.091,0.116),"9be7ff")
				sprinklers[o.id] = arc
		"tank":
			pole(node,Vector3.UP*0.756,1,1.51,"398bb2")
			for h in [0.15,0.76,1.46]:
				pole(node,Vector3.UP*h,1.04,0.08,JADE)
			pole(node,Vector3.UP*1.56,0.66,0.13,DARK)
		"pump","panel":
			box(node,Vector3.UP*0.6,Vector3(0.859,1.2,0.75),JADE if o.kind=="pump" else "cf8328")
			box(node,Vector3(0,0.811,0.385),Vector3(0.57,0.38,0.057),CREAM)
			ball(node,Vector3(0,0.843,0.44),Vector3.ONE*0.204,"69bc44" if o.on else RED)

func ghost_for(o,op,tint):
	var node = group(self)
	model(node,o,op)
	bake()
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = tint
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for part in node.find_children("*","GeometryInstance3D",true,false):
		part.material_override = mat
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func add_actor(name,op):
	var actor = person(self,Vector3.ZERO,false,op.config.workers[name].tint)
	actor.tag = label3(actor.root,Vector3.UP*2.33,name,0.004)
	actor.event = 0
	actor.box = group(actor.body,Vector3(0,0.77,-0.53))
	crate(actor.box,Vector3.ZERO)
	actor.root.position = v3(op.s.staff[name].pos)
	actors[name] = actor
	bake()

func sync(f,dt:float,motion:Vector2,target:int,tool:int,overhead:bool,watering:float):
	var op = f.ops
	if generation!=op.revision or (built and built.visible!=f.d.fair.active):
		generation = op.revision
		construct(op)
		built.visible = f.d.fair.active
	super.sync(f,dt,motion,target,tool,overhead,watering)
	for id in visible_stores:
		var data = visible_stores[id]
		var o = op.s.objects[id]
		var distance = v3(o.p).distance_to(hero.root.position)
		var n = op.stock(o)
		for i in 12: data[0][i].visible = i<ceili(n*12.0/op.config.capacity[o.level])
		data[1].scale.y = 0.06 if distance<5 or overhead or op.reserved(id)>0 else 1.0
		data[2].text = "Kho tre · %s / %d kg" % [String.num(n/1000.0,1),op.config.capacity[o.level]/1000]
	for id in sprinklers:
		var row = op.s.objects[id].row
		var arc = sprinklers[id]
		arc.visible = op.s.cycles.get(row,{}).get("jet")==id
		if arc.visible:
			arc.position.y = sin(f.d.time*15)*0.094
			if audio and f.d.time>water_sound and hero.root.position.distance_to(v3(op.row_center(row)))<12:
				audio.play("water",-13)
				audio.play("pump",-18)
				water_sound = f.d.time+0.94
	for id in drops.keys():
		if not op.s.loads.has(id) or op.s.loads[id].carrier:
			drops[id].queue_free()
			drops.erase(id)
	for id in op.s.loads:
		var load = op.s.loads[id]
		if not load.carrier and not drops.has(id):
			drops[id] = group(self,v3(load.p,0.09))
			crate(drops[id],Vector3.ZERO)
			bake()
	for name in actors: actors[name].root.visible = false
	for name in op.s.staff:
		var a = op.s.staff[name]
		if not a.shift: continue
		if not actors.has(name): add_actor(name,op)
		var person_model = actors[name]
		var root = person_model.root
		root.visible = true
		var dest = v3(a.pos,0.082)
		var moving = root.position.distance_to(dest)>0.055
		root.position = dest if dt==0 else root.position.move_toward(dest,dt*op.config.workers[name].speed*1.25)
		root.rotation.y = a.facing
		var action = a.job.get("kind","")
		var work = a.job.get("progress",0)>0 and not a.rest
		var loaded = action=="deliver"
		person_model.can.visible = action=="water"
		person_model.box.visible = loaded
		person_model.load.visible = loaded
		person_model.tag.visible = root.position.distance_to(hero.root.position)<15 or root.position.distance_to(camera.position)<12
		person_model.tag.text = name+" · "+a.activity
		person_model.body.rotation.x = -0.23 if work else 0.0
		for j in 2:
			var stride = sin(f.d.time*9+j*PI)*0.55 if moving else 0.0
			person_model.legs[j].rotation.x = stride
			person_model.arms[j].rotation.x = (1.23+sin(f.d.time*9+j)*0.41 if work else (1.15 if loaded else -stride))
		if person_model.event!=a.event:
			person_model.event = a.event
			if audio and root.position.distance_to(hero.root.position)<10 and a.sound:
				audio.play(a.sound,-12)
