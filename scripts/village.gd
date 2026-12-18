extends "res://scripts/art.gd"

const NEIGHBORS = {"lanh":Vector2(-4.7,-13.5),"phuc":Vector2(4.7,-19.5),"binh":Vector2(-4.7,-25.5)}
var neighbors := {}
var drizzle:Node3D
var puddles:Node3D
var shears:Node3D
const WELL = Vector2(-8.3,0.7)
const DRYER = Vector2(7.8,2.0)
const MARKET = Vector2(0,-61.5)
const WATER = Vector2(-8.3,-3.3)
const LAND = Vector2(10.8,-3.3)
var beds := []
var solids := []
var hero:Dictionary
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var irrigation:Node3D
var dryer:Node3D
var tray:Node3D
var steam:Node3D
var vacant:Node3D
var grid:Node3D
var zone:Node3D
var focus:Node3D
var drum:Node3D
var spray:Node3D

var jets := []
var light_env := Environment.new()
var walk_phase := 0.0

func height(z:float) -> float:
	return clampf((z+10)*0.11,-2.53,0.0)

func ground(x:float,z:float,up:=0.0) -> Vector3:
	return Vector3(x,height(z)+up,z)

func row_pos(i:int) -> Vector2:
	return Vector2(-3.6+floori(i/3.0)*7.2,-3.3*(i%3))

func block(x:float,z:float,w:float,l:float,h:float=3.4,owner:Node3D=null):
	solids.append([Rect2(x-w/2,z-l/2,w,l),h,owner])

func allowed(p:Vector2) -> bool:
	if p.x < -14 or p.x > 14.5 or p.y > 12 or p.y < -69:
		return false
	if p.y > -46 and p.y < -33 and absf(p.x)>1.89:
		return false
	for b in solids:
		if (b[2]==null or b[2].visible) and b[0].grow(0.31).has_point(p):
			return false
	return true

func lighting():
	var env = WorldEnvironment.new()
	add_child(env)
	env.environment = light_env
	var sky = Sky.new()
	var mat = ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("4c9cca")
	mat.sky_horizon_color = Color("ffe2af")
	mat.sky_curve = 0.39
	mat.sun_angle_max = 16
	sky.sky_material = mat
	light_env.background_mode = Environment.BG_SKY
	light_env.sky = sky
	light_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light_env.ambient_light_color = Color("d6ebff")
	light_env.ambient_light_energy = 0.59
	light_env.fog_enabled = true
	light_env.fog_light_color = Color("c1dfeb")
	light_env.fog_density = 0.0095
	light_env.fog_sky_affect = 0.14
	add_child(sun)
	sun.rotation_degrees = Vector3(-29,-40,0)
	sun.light_color = Color("ffe1b7")
	sun.light_energy = 0.44
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 47.0
	sun.shadow_bias = 0.055
	add_child(camera)
	camera.fov = 59
	camera.far = 235
	camera.near = 0.1
	camera.current = true

func tree(parent,p:Vector3,size:float):
	beam(parent,p,p+Vector3.UP*size*0.73,size*0.095,WOOD,"pot")
	var tint = choice([["427744","6f9c38","9ebb3e"],["32674b","538b42","7ca639"],["9c572c","dc782d","f9ab30"]])
	for i in 7:
		var v = Vector3(cos(i*2.4)*0.21,0.615+i*0.047,sin(i*2.4)*0.21)*size
		if i<4:
			beam(parent,p+Vector3.UP*size*0.36,p+v,0.056*size,WOOD,"pot")
		ball(parent,p+v,Vector3(0.61,0.52,0.55)*size,tint[floori(i/3.0)])
	ball(parent,p+Vector3.UP*size,Vector3(0.56,0.46,0.52)*size,tint[2])

func terrain():
	for part in [[-10,100],[-33,-10],[-46,-33],[-140,-46]]:
		var z = (part[0]+part[1])*0.5
		var angle = -atan(0.11) if z==-21.5 else 0.0
		var length = (part[1]-part[0])/cos(angle)
		var river = z==-39.5
		box(self,ground(0,z,-0.55 if river else -0.247),Vector3(260,0.5,length),"55a9ac" if river else "91b34b",Vector3(angle,0,0))
		if not river:
			box(self,ground(0,z,0.007),Vector3(3.14,0.046,length),"d9aa67",Vector3(angle,0,0))
	box(self,ground(0,-60,0.022),Vector3(27,0.05,16),"c28b51")
	box(self,ground(0,4.1,0.022),Vector3(19,0.05,1.74),"c89457")
	for j in range(-1,3):
		box(self,ground(3.6,-1.66-j*3.3,0.016),Vector3(21.8,0.024,1.1),"bd9454")
	for i in 275:
		var z = randf_between(-60,5)
		if z < -33 and z > -46:
			continue
		var x = randf_between(-1.62,1.62)
		ball(self,ground(x,z,0.043),Vector3(randf_between(0.06,0.39),0.023,randf_between(0.06,0.23)),choice(["eabf7a","c88f54","e6b373"]))
	# Bridge, with handrails and visible ripples below.
	for i in 36:
		var z = -32.63-i*0.39
		box(self,ground(0,z,-0.054),Vector3(4.44,0.20,0.377),choice(["ac693e","bf7e4a","c5834b"]))
		if i%5==0:
			for s in [-1,1]:
				pole(self,ground(s*2.16,z,0.24),0.21,1.89,DARK)
				pole(self,ground(s*2.16,z,1.19),0.24,0.1,STRAW)
	for s in [-1,1]:
		for y in [0.43,1.0]:
			box(self,ground(s*2.16,-39.5,y),Vector3(0.137,0.131,14.1),WOOD)
	for i in 160:
		box(self,ground(randf_between(-40,40),randf_between(-45.8,-33.2),-0.285),Vector3(randf_between(0.38,2.4),0.02,0.108),"96d7c9")
	# Staggered distant limestone hills and tea terraces.
	for i in 66:
		var a = i*2.4
		var p = Vector3(sin(a)*randf_between(66,111),-7,cos(a)*randf_between(86,124)-27)
		ball(self,p,Vector3(randf_between(33,65),randf_between(23,51),52),choice(["52897f","53867a","548176","437387"]))
	for s in [-1,1]:
		for i in 18:
			var z = randf_between(-87,29)
			ball(self,ground(s*randf_between(33,55),z,-2.1),Vector3(34,randf_between(12,32),32),choice(["698f42","4e874b","90ad42"]))
		for j in range(-21,4):
			var z = j*2.65
			if z < -32 and z > -47:
				continue
			var start = 16 if z > -10 else (9 if z>-30 else 6)
			for k in 14:
				var x = start+k*1.59
				var y = pow(k*0.125,2)*1.45
				ball(self,ground(x*s,z+sin(k*0.41)*1.27,y),Vector3(3.4,2.6,2.18),"618f26" if j%2 else "508528")
				if k:
					ball(self,ground(x*s,z+sin(k*0.41)*1.27,y-2),Vector3(4,5,4),"88a63b")
		for i in 18:
			var z = -77+i*5.65+randf_between(-2,2)
			if z < -34 and z > -45:
				continue
			var x = s*randf_between(16.5,23) if z>-12 or z<-51 else s*randf_between(8.8,11.5)
			tree(self,ground(x,z),randf_between(3.7,8))
			if absf(x)<14:
				block(x,z,0.57,0.57)
	for i in 1900:
		var z = randf_between(-53,8)
		var x = choice([-1,1])*randf_between(1.77,16.2)
		if (z < -32.9 and z > -46) or (z>-8.45 and z<5 and x>-7 and x<14):
			continue
		var p = ground(x,z)
		for j in 3:
			put(self,"leaf",p+Vector3(0,0.108,0),Vector3(0.085,randf_between(0.16,0.48),0.063),choice(["70942e","aec73e","648833"]),Vector3(0,i,0.61*(j-1)))
		if i%3==0:
			ball(self,p+Vector3.UP*0.248,Vector3(0.121,0.134,0.124),choice(["ffce2b","fff9cb","ff874a"]))

func bed(i:int):
	var v = row_pos(i)
	var b = group(self,ground(v.x,v.y))
	var buds = group(b)
	var fine = group(b)
	var broad = group(b)
	var stems = group(b)
	var wet = group(b)
	var jets_node = group(b)
	var tag = label3(b,Vector3(0,1.36,0),"",0.005)
	beds.append({"base":b,"wet":wet,"buds":buds,"fine":fine,"broad":broad,"stems":stems,"tag":tag})
	block(v.x,v.y,4.89,1.12,0.91,b)
	ball(b,Vector3.ZERO,Vector3(6.08,0.4,2.23),"ae6239")
	ball(wet,Vector3.ZERO,Vector3(6.105,0.413,2.264),"75452e")
	for k in 13:
		var x = (k-6)*0.403
		var z = sin(k*0.54)*0.106
		var y = randf_between(0.492,0.569)
		ball(b,Vector3(x,y,z),Vector3(0.966,0.896,1.45),choice(["306c31","458328","37782f"]))
		for j in 25:
			var a = j*2.4
			var r = randf_between(0.2,1.0)
			var p = Vector3(x+0.4*r*sin(a),y+0.44-r*r*0.32,z+0.71*r*cos(a))
			put(b,"leaf",p,Vector3(0.265,0.43,0.194),choice(["44832a","569425","659b27","398135","81ac26"]),Vector3(0,-a,randf_between(-1.4,1.4)))
		for j in 3:
			var p = Vector3(x+randf_between(-0.155,0.155),y+0.49,z+(j-1)*0.396)
			var a = randf_between(-1.4,1.4)
			put(fine,"leaf",p+Vector3.UP*0.168,Vector3(0.076,0.517,0.061),"fff5af",Vector3(0,a,0.18))
			pole(broad,p,0.068,0.415,"cc4526")
			ball(stems,p-Vector3.UP*0.26,Vector3(0.51,0.37,0.54),"32683b")
			for side in [-1,1]:
				put(fine,"leaf",p+Vector3(side*0.077,0.099,0),Vector3(0.116,0.446,0.066),"bcf5a3",Vector3(0,a,0.46*side))
				put(broad,"leaf",p+Vector3(side*0.13,0.113,0),Vector3(0.255,0.389,0.112),"da7837" if side==1 else "96b52b",Vector3(0,a,1.01*side))
			for s in [-1,1,0]:
				put(buds,"leaf",p+Vector3(s*0.079*cos(a),0.093 if s==0 else 0.024,-s*0.079*sin(a)),Vector3(0.123,0.332,0.077),"e3f56a" if s==0 else "a8de34",Vector3(0,a,0.87*s))
	if i<3:
		jets.append(jets_node)
		for j in 30:
			ball(jets_node,Vector3(randf_between(-2.35,2.35),randf_between(1.18,1.79),randf_between(-0.6,0.6)),Vector3(0.04,0.157,0.04),"97e8ff")

func fixtures():
	# Pebbles, daisies and grasses at the broken edges of the garden paths.
	for i in 420:
		var x = randf_between(-8.75,12.97)
		if absf(x)<1.38:
			continue
		var z = choice([-8.11,-4.93,-1.62,1.61,4.04])
		var side = choice([-1,1])
		var p = ground(x,z+side*randf_between(0.23,0.75),0.047)
		ball(self,p,Vector3(randf_between(0.078,0.398),0.047,randf_between(0.07,0.182)),choice(["cb9b56","bf894f","e1b36d","a77340"]))
		if i%2:
			continue
		p.z = z+side*randf_between(0.55,0.92)
		for j in 4:
			put(self,"leaf",p+Vector3(0,0.091,0),Vector3(0.073,randf_between(0.16,0.343),0.045),choice(["6c992a","91ad2e","587e1a"]),Vector3(0,i,(j-1.5)*0.57))
		if i%4==0:
			var center = p+Vector3.UP*0.221
			for j in 5:
				ball(self,center+Vector3(cos(j*TAU/5),0,sin(j*TAU/5))*0.056,Vector3(0.078,0.061,0.078),"fff7d8")
			ball(self,center+Vector3.UP*0.03,Vector3.ONE*0.088,"ffab14")
	var w = group(self,ground(WELL.x,WELL.y))
	block(WELL.x,WELL.y,1.86,1.9)
	pole(w,Vector3.UP*0.442,1.98,0.884,"939790")
	for i in 3:
		pole(w,Vector3.UP*(i*0.346+0.144),2.06,0.116,"c7b697")
	pole(w,Vector3.UP*0.89,1.595,0.039,"409aa6")
	for s in [-1,1]:
		box(w,Vector3(s*0.845,1.664,0),Vector3(0.136,1.85,0.16),WOOD)
	beam(w,Vector3(-1,1.918,0),Vector3(1,1.918,0),0.155,DARK,"rod")
	pole(w,Vector3.UP*1.575,0.044,0.74,STRAW)
	pole(w,Vector3.UP*1.205,0.4,0.423,WOOD,"pail")
	roof(w,Vector3.UP*2.48,2.93,2.66)
	label3(w,Vector3(0,2.207,0.96),"Giếng làng")
	irrigation = group(self)
	box(irrigation,Vector3(-7.46,0.137,-2.94),Vector3(0.122,0.148,7.4),JADE)
	for j in 3:
		var z = row_pos(j).y
		box(irrigation,Vector3(-4.282,0.167,z),Vector3(6.5,0.158,0.137),JADE)
		for x in [-6.36,-0.87]:
			pole(irrigation,Vector3(x,0.7,z),0.085,1.3,JADE)
			pole(irrigation,Vector3(x,1.352,z),0.234,0.15,"ffae33","pot")
	var p = ground(DRYER.x,DRYER.y)
	box(self,p,Vector3(3.39,0.165,2.15),"bd986f")
	dryer = group(self,p)
	block(DRYER.x,DRYER.y,3.03,1.94,2.3,dryer)
	box(dryer,Vector3.UP*0.58,Vector3(2.84,1.07,1.84),RED)
	box(dryer,Vector3(0,0.55,0.942),Vector3(1.42,0.59,0.113),DARK)
	box(dryer,Vector3.UP*1.137,Vector3(3.015,0.148,2),WOOD)
	drum = group(dryer,Vector3(-0.538,1.751,0))
	put(drum,"rod",Vector3.ZERO,Vector3(1.22,1.57,1.22),"394d55",Vector3(0,0,PI/2))
	for i in 10:
		box(drum,Vector3(0,cos(i*PI/5)*0.61,sin(i*PI/5)*0.61),Vector3(1.612,0.072,0.074),STRAW)
	tray = group(dryer)
	steam = group(dryer,Vector3(-0.49,2.4,0))
	for i in 8:
		box(tray,Vector3(0.665+(i%2)*0.345,1.473,-0.6+floori(i/2.0)*0.38),Vector3(0.313,0.511,0.265),JADE)
		box(tray,Vector3(0.665+(i%2)*0.345,1.566,-0.6+floori(i/2.0)*0.38),Vector3(0.32,0.164,0.27),STRAW)
		ball(steam,Vector3(randf_between(-0.39,0.36),i*0.134,randf_between(-0.21,0.227)),Vector3.ONE*(0.076+i*0.027),"fff5de")
	vacant = group(self,ground(LAND.x,LAND.y))
	for j in 3:
		ball(vacant,Vector3(0,0,(1-j)*3.3),Vector3(5.66,0.324,2.08),"b77743")
	for x in [-3,3]:
		for z in [-4.5,4.5]:
			pole(vacant,Vector3(x,0.442,z),0.164,0.884,WOOD)
	label3(vacant,Vector3(0,1.28,0),"Đất liền kề")
	grid = group(self)
	zone = group(grid)
	for i in 4:
		box(grid,Vector3(3.6,0.21,1.65-i*3.3),Vector3(21.65,0.026,0.054),CREAM)
		box(grid,Vector3(-7.2+i*7.2,0.21,-3.3),Vector3(0.054,0.026,9.9),CREAM)
	for j in range(3):
		ring(zone,ground(-3.6,-j*3.3,0.23),3.23,1.46,"69efff")
	focus = group(self)
	ring(focus,Vector3.ZERO,3.078,1.27,"fff399")
	spray = group(self)
	for i in 23:
		ball(spray,Vector3(randf_between(-0.3,0.32),randf_between(0,0.65),randf_between(-0.26,0.26)),Vector3(0.045,0.16,0.045),"83dcff")

func ring(node,p,rx,rz,color):
	var prev = p+Vector3(rx,0,0)
	for i in range(1,41):
		var pt = p+Vector3(rx*cos(i*PI/20),0,rz*sin(i*PI/20))
		beam(node,prev,pt,0.058,color)
		prev = pt

func setup():
	rng.seed = 17052026
	lighting()
	terrain()
	house(self,ground(-3,12.6),PI)
	block(-3,12.6,6.6,5.84,4.98)
	tree(self,ground(-10.35,5.5),6.38)
	block(-10.35,5.5,0.68,0.68)
	stall(self,ground(0,-62.8),true)
	for x in [-6.1,0,6.1]:
		if x!=0:
			stall(self,ground(x,-62.8),false)
		block(x,-62.8,4.37,2.82)
		house(self,ground(x*1.38,-71.9),0)
	for s in [-1,1]:
		for i in range(8):
			var z = -11-i*3
			pole(self,ground(s*2.67,z,0.51),0.159,1.1,WOOD)
			if i and not ((s==-1 and i in [1,5]) or (s==1 and i==3)):
				for y in [0.45,0.882]:
					beam(self,ground(s*2.67,z,y),ground(s*2.67,z+3,y),0.102,"ad6838")
		for z in [-32,-47,-55]:
			pole(self,ground(s*2.69,z,1.566),0.157,3.14,WOOD)
			lantern(self,ground(s*2.69,z,2.77))
	for i in 9:
		bed(i)
	fixtures()
	hero = person(self,Vector3.ZERO)
	fair_scenery()
	bake()

func update_camera(player,overhead:bool):
	if overhead:
		camera.position = Vector3(9.5,24,8)
		camera.look_at(Vector3(9.5,0,-2.7))
		return
	var base = hero.root.position+Vector3.UP*1.48
	var dir = Vector3(sin(player.yaw)*cos(player.pitch),sin(player.pitch),cos(player.yaw)*cos(player.pitch))
	# Move around the farmer when looking directly at a nearby seller.
	for n in neighbors.values():
		if not n.base.visible: continue
		var toward = n.base.global_position-hero.root.position
		if toward.length()<2.7 and toward.normalized().dot(-dir)>0.66:
			var angle = smoothstep(2.7,1.2,toward.length())*0.67
			dir = dir.rotated(Vector3.UP,angle)
			break
	var dist = float(player.zoom)
	for step in range(1,ceili(dist/0.134)+1):
		var pt = base+dir*step*0.134
		var stop = pt.y < height(pt.z)+0.25
		for b in solids:
			if (b[2]==null or b[2].visible) and b[0].grow(0.19).has_point(Vector2(pt.x,pt.z)) and pt.y < height(pt.z)+b[1]:
				stop = true
				break
		if stop:
			dist = maxf(0.24,(step-1)*0.134)
			break
	camera.position = base+dir*dist
	var shoulder = Vector3(cos(player.yaw),0,-sin(player.yaw))*minf(0.64,dist*0.125)
	camera.look_at(base+shoulder)
	hero.root.visible = dist>1.04

func sync(f,dt:float,motion:Vector2,target:int,tool:int,overhead:bool,watering:float):
	var t = f.d.time
	var player = f.d.player
	var fraction = t/f.c.day_seconds-(f.d.day-1)
	var midday = maxf(0,sin(fraction*PI))
	var dusk = smoothstep(0.65,0.83,fraction)
	sun.light_energy = 0.44-0.32*dusk
	light_env.ambient_light_color = Color("d6ebff").lerp(Color("8fa6da"),dusk)
	light_env.fog_light_color = Color("c1dfeb").lerp(Color("706f9b"),dusk)
	light_env.sky.sky_material.sky_horizon_color = Color("ffe2af").lerp(Color("aa748b"),dusk)
	sun.rotation_degrees.x = -29-midday*32
	sun.rotation_degrees.y = -40+95*(t/f.c.day_seconds-(f.d.day-1))
	light_env.fog_density = 0.0095-0.005*midday
	grid.visible = overhead
	irrigation.visible = f.d.owned.has("sprinkler")
	dryer.visible = f.d.owned.has("dryer")
	vacant.visible = not f.d.owned.has("land")
	steam.visible = f.remaining()>0
	steam.position.y = 2.4+fmod(t,0.72)
	drum.rotation.x = t*3.7 if steam.visible else 0.0
	tray.visible = not steam.visible and not f.d.machine.is_empty()
	focus.visible = target>=0 and not overhead
	for i in beds.size():
		var b = beds[i]
		b.base.visible = i < f.d.rows.size()
		if not b.base.visible:
			continue
		var due = f.d.rows[i].due
		var variety = f.d.rows[i].variety
		b.buds.visible = due==0 and variety=="Mây Sớm"
		b.fine.visible = due==0 and variety=="Ngọc Sương"
		b.broad.visible = due==0 and variety=="Đồi Đỏ"
		b.stems.visible = variety=="Đồi Đỏ"
		b.wet.visible = due>0
		b.tag.text = ("Khô" if due<0 else "%d s" % ceili(due-t)) if due!=0 else ""
		b.tag.visible = b.base.position.distance_to(hero.root.position)<12 or overhead
		if target==i:
			focus.position = b.base.position+Vector3.UP*0.164
	for i in 3:
		jets[i].visible = f.irrigated(i) and f.d.rows[i].due-t>f.c.grow_seconds-1.65
		jets[i].position.y = -fmod(t*1.53,0.664)
	hero.root.position = ground(player.x,player.z,0.05)
	var active = f.picking>=0 or watering>0
	if active and target>=0:
		var dir = row_pos(target)-Vector2(player.x,player.z)
		hero.root.rotation.y = atan2(-dir.x,-dir.y)
	elif motion.length()>0:
		hero.root.rotation.y = lerp_angle(hero.root.rotation.y,atan2(-motion.x,-motion.y),minf(1,16*dt))
		walk_phase += dt*motion.length()*2.76
	var step = sin(walk_phase) if motion.length()>0 else 0.0
	hero.body.position.y = absf(step)*0.069+sin(t*3.2)*0.015
	hero.body.rotation.x = -0.264 if active else 0.0
	for i in 2:
		hero.legs[i].rotation.x = (i*2-1)*step*0.558
		hero.arms[i].rotation.x = 1.14+sin(t*13+i*PI)*0.35 if active else -(i*2-1)*step*0.438
	hero.load.visible = f.weight()>0
	hero.load.position.y = 0.869+float(f.weight())/f.c.basket_g*0.236
	hero.can.visible = tool==2 or watering>0
	spray.visible = watering>0
	spray.position = hero.can.global_position+hero.root.global_basis*Vector3(0,-0.635,-0.45)
	sync_fair(f,t)
	update_camera(player,overhead)

func fair_scenery():
	shears = group(hero.arms[1],Vector3(0,-0.52,0))
	clippers(shears)
	for id in NEIGHBORS:
		var p = NEIGHBORS[id]
		var base = group(self,ground(p.x,p.y))
		var npc = person(base,Vector3.ZERO,id=="lanh")
		var side = signf(p.x)
		npc.root.rotation.y = -side*PI/2
		var crops = group(base)
		var crates = group(base)
		var tag = label3(base,Vector3(0,2.48,0),"",0.0053)
		neighbors[id] = {"base":base,"npc":npc,"crops":crops,"crates":crates,"tag":tag}
		if id=="binh":
			clippers(group(npc.arms[1],Vector3(0,-0.52,0)))
		if id=="phuc":
			box(npc.arms[0],Vector3(0,-0.52,-0.08),Vector3(0.36,0.46,0.34),RED)
			box(npc.arms[0],Vector3(0,-0.76,0),Vector3(1.16,0.085,0.2),"adbcb2")
		block(p.x,p.y,0.58,0.55,1.8,base)
		for j in (1 if id=="binh" else 2):
			var offset = Vector3(side*(0.95+j*1.24),0,0)
			block(p.x+offset.x,p.y,1.06,4.38,1,base)
			for k in 10:
				var v = offset+Vector3(0,0.34+(k-5)*0.049,(k-5)*0.444)
				ball(base,v,Vector3(1.19,0.839,0.917),"35803a")
				for m in 6:
					var a = v+Vector3(randf_between(-0.43,0.43),0.45,randf_between(-0.16,0.16))
					put(crops,"leaf",a,Vector3(0.24 if id=="phuc" else 0.137,0.406,0.15),{"phuc":"da7d34","binh":"bcdb3e","lanh":"c5ffaf"}[id],Vector3(0,m,0.64))
		for k in (4 if id=="phuc" else 2):
			var v = Vector3(0,0.22+0.4*floori(k/2.0),1.06+k%2*0.87)
			pole(crates,v,0.68,0.5,"c88339","pail")
			pole(crates,v+Vector3.UP*0.237,0.89,0.063,STRAW)
			ball(crates,v+Vector3.UP*0.255,Vector3(0.77,0.29,0.78),"7fa522")
	drizzle = group(self)
	puddles = group(self)
	for i in 430:
		put(drizzle,"leaf",Vector3(randf_between(-8,8),randf_between(0,12),randf_between(-9,5)),Vector3(0.016,0.31,0.016),"c2e1ec",Vector3(0,0,0.18))
	for j in 80:
		var z = randf_between(-57,6)
		if z>-46 and z<-33: continue
		ball(puddles,ground(randf_between(-1.4,1.4),z,0.06),Vector3(0.68,0.016,0.286),"779ca0",Vector3(-0.11 if z<-10 and z>-33 else 0.0,0,0))

func clippers(node):
	for side in [-1,1]:
		beam(node,Vector3(0,-0.21,0),Vector3(side*0.1,-0.58,0),0.053,"d6e4eb")
		beam(node,Vector3(0,-0.22,0),Vector3(-side*0.086,0.07,0),0.074,RED)

func sync_fair(f,t):
	var raining = f.weather()=="Mưa"
	drizzle.visible = raining
	puddles.visible = raining
	if raining:
		drizzle.position = hero.root.position-Vector3.UP*fmod(t*5.4,3)
		sun.light_energy *= 0.41
		light_env.fog_density += 0.011
		light_env.ambient_light_color = Color("bccfe9")
	elif f.weather()=="Nắng gắt":
		sun.light_energy *= 1.24
		light_env.fog_light_color = Color("ffcd96")
	shears.visible = f.d.fair.active and f.d.fair.method==2 and not hero.can.visible
	if f.picking>=0:
		if f.d.fair.method==0:
			hero.arms[0].rotation.x = 0.56
			hero.arms[1].rotation.x = 1.32+0.43*sin(t*6)
		elif f.d.fair.method==2:
			hero.arms[1].rotation.z = sin(t*18)*0.32
	else:
		hero.arms[1].rotation.z = 0.14
	for id in neighbors:
		var n = neighbors[id]
		n.base.visible = f.d.fair.active
		if not n.base.visible: continue
		var h = f.d.fair.homes[id]
		var live = h.last>=0 and t-h.last<85
		n.tag.text = f.rules.homes[id].name
		n.tag.visible = n.base.global_position.distance_to(hero.root.position)<17
		n.crates.visible = not h.stock.is_empty()
		n.crops.visible = live or (h.beds[0].due>=0 and h.beds[0].due-t<60)
		if id=="phuc":
			n.crates.position.y = absf(sin(t*2.5))*0.24 if live else 0.0
			n.npc.body.rotation.y = 0.84*sin(t*2.5) if live else 0.0
		n.npc.root.rotation.y = signf(NEIGHBORS[id].x)*(-PI/2 if live else PI/2)
		n.npc.body.rotation.x = -0.16+sin(t*3)*0.14 if live else 0.0
		n.npc.can.visible = id=="binh" and not live
		for j in 2:
			n.npc.arms[j].rotation.x = 1.01+sin(t*(9 if id=="binh" else 4)+j*PI)*0.54 if live else 0.094
