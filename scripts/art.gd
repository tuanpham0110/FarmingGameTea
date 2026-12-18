extends Node3D

# Mesh stamps are grouped per moving part, so a whole hedge costs a few draws.
var meshes := {}
var stamps := {}
var rng := RandomNumberGenerator.new()
const WOOD = "88472c"
const DARK = "512f28"
const STRAW = "f1bb63"
const CREAM = "fff0b5"
const RED = "c34d32"
const JADE = "22635a"

func group(parent:Node3D, at:=Vector3.ZERO) -> Node3D:
	var node = Node3D.new()
	parent.add_child(node)
	node.position = at
	return node

func mesh_for(kind:String) -> Mesh:
	if meshes.has(kind):
		return meshes[kind]
	var mesh
	match kind:
		"box":
			mesh = BoxMesh.new()
		"orb","leaf":
			mesh = SphereMesh.new()
			mesh.radial_segments = 8 if kind=="orb" else 5
			mesh.rings = 4 if kind=="orb" else 2
		_:
			mesh = CylinderMesh.new()
			mesh.radial_segments = 12
			mesh.height = 1
			mesh.top_radius = {"cone":0.0,"pot":0.36,"pail":0.63}.get(kind,0.5)
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mesh.material = mat
	meshes[kind] = mesh
	return mesh

func put(parent, kind:String, pos:Vector3, size:Vector3, color, rot := Vector3.ZERO):
	if not stamps.has(parent):
		stamps[parent] = {}
	if not stamps[parent].has(kind):
		stamps[parent][kind] = []
	stamps[parent][kind].append([Transform3D(Basis.from_euler(rot).scaled_local(size),pos),Color(color)])

func box(parent,pos,size,color,rot:=Vector3.ZERO):
	put(parent,"box",pos,size,color,rot)

func ball(parent,pos,size,color,rot:=Vector3.ZERO):
	put(parent,"orb",pos,size,color,rot)

func pole(parent,pos,w,h,color,kind:="rod"):
	put(parent,kind,pos,Vector3(w,h,w),color)

func beam(parent,a:Vector3,b:Vector3,width:float,color,kind:="box"):
	var v = b-a
	var basis = Basis(Quaternion(Vector3.UP,v.normalized()))
	put(parent,kind,(a+b)/2,Vector3(width,v.length(),width),color,basis.get_euler())

func bake():
	for node in stamps:
		for kind in stamps[node]:
			var list = stamps[node][kind]
			var batch = MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_colors = true
			batch.mesh = mesh_for(kind)
			batch.instance_count = list.size()
			for i in list.size():
				batch.set_instance_transform(i,list[i][0])
				batch.set_instance_color(i,list[i][1])
			var draw = MultiMeshInstance3D.new()
			draw.multimesh = batch
			node.add_child(draw)
	stamps.clear()

func randf_between(a:float,b:float) -> float:
	return rng.randf_range(a,b)

func choice(options:Array):
	return options[rng.randi_range(0,options.size()-1)]

func label3(parent, pos:Vector3, words:String, scale_px:=0.0045) -> Label3D:
	var tag = Label3D.new()
	tag.text = words
	tag.pixel_size = scale_px
	tag.font_size = 48
	tag.outline_size = 10
	tag.outline_modulate = Color("24382d")
	tag.modulate = Color("fff5ca")
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(tag)
	tag.position = pos
	return tag

func person(parent,at:Vector3,merchant:=false,tint:="") -> Dictionary:
	var root = group(parent,at)
	var body = group(root)
	var cloth = tint if tint else ("994458" if merchant else "247979")
	var skin = "efac76"
	var legs = []
	var arms = []
	for s in [-1,1]:
		var leg = group(root,Vector3(s*0.132,0.61,0))
		legs.append(leg)
		pole(leg,Vector3(0,-0.247,0),0.22,0.48,"28354a","pail")
		ball(leg,Vector3(0,-0.518,-0.05),Vector3(0.21,0.18,0.34),DARK)
		var arm = group(body,Vector3(s*0.295,1.04,0))
		arms.append(arm)
		pole(arm,Vector3(0,-0.17,0),0.188,0.37,cloth,"pot")
		pole(arm,Vector3(0,-0.35,0),0.168,0.08,CREAM)
		ball(arm,Vector3(0,-0.468,-0.025),Vector3(0.165,0.25,0.18),skin)
		arm.rotation.z = s*0.14
	put(body,"pot",Vector3(0,0.82,0),Vector3(0.64,0.62,0.48),cloth)
	pole(body,Vector3(0,1.124,0),0.47,0.13,"e05a32","pail")
	box(body,Vector3(0.14,1.008,0.234),Vector3(0.14,0.31,0.042),RED,Vector3(-0.26,0,-0.23))
	ball(body,Vector3(0,1.391,0),Vector3(0.64,0.61,0.61),skin)
	ball(body,Vector3(0,1.48,0.067),Vector3(0.695,0.65,0.615),"35252a")
	for s in [-1,1]:
		ball(body,Vector3(0.123*s,1.373,-0.287),Vector3(0.05,0.081,0.034),"342326")
		ball(body,Vector3(0.184*s,1.309,-0.237),Vector3(0.08,0.044,0.044),"ee8661")
		beam(body,Vector3(0,1.128,-0.187),Vector3(0.36*s,1.56,-0.038),0.032,RED)
	# Woven nón lá with concentric bamboo ribs.
	var hat = group(body,Vector3(0,1.555,0))
	hat.rotation.x = 0.095
	pole(hat,Vector3(0,0.216,0),1.28,0.45,"ffda86","cone")
	for k in 6:
		pole(hat,Vector3(0,k*0.069,0),1.30-k*0.197,0.017,"cc833b" if k else WOOD)
	pole(hat,Vector3(0,0.43,0),0.091,0.08,RED,"cone")
	var load_node = group(body,Vector3(0,0.93,0.397))
	var can = group(arms[1],Vector3(0.08,-0.64,-0.09))
	if not merchant:
		for s in [-1,1]:
			beam(body,Vector3(s*0.2,1.123,0.01),Vector3(s*0.19,0.74,0.39),0.054,DARK)
		pole(body,Vector3(0,0.79,0.39),0.43,0.56,"bc7236","pail")
		for i in 8:
			pole(body,Vector3(0,0.524+0.076*i,0.39),0.45+i*0.016,0.027,STRAW if i%3 else WOOD)
		for i in 12:
			var v = Vector3(sin(i*PI/6),0,cos(i*PI/6))
			beam(body,v*0.218+Vector3(0,0.52,0.39),v*0.28+Vector3(0,1.06,0.39),0.015,"834325")
		for i in 18:
			put(load_node,"leaf",Vector3(randf_between(-0.174,0.174),randf_between(0,0.09),randf_between(-0.13,0.13)),Vector3(0.116,0.32,0.089),choice(["659629","afe141","84bb2d"]),Vector3(0,0,randf_between(-1,1)))
		pole(can,Vector3.ZERO,0.3,0.32,"669eae","pot")
		beam(can,Vector3(0,-0.09,-0.09),Vector3(0,0.16,-0.47),0.085,"96c7c4","rod")
		can.visible = false
	return {"root":root,"body":body,"legs":legs,"arms":arms,"load":load_node,"can":can}

func roof(parent,at:Vector3,width:float,depth:float,tiles:=true):
	var h = depth*0.26
	var a = atan(0.52)
	var tile = "ae4030" if tiles else "ca8735"
	for s in [-1,1]:
		var mid = at+Vector3(0,h/2,s*depth*0.25)
		box(parent,mid,Vector3(width,0.17,depth*0.566),tile,Vector3(s*a,0,0))
		for i in range(int(width/0.235)+1):
			box(parent,mid+Vector3(i*0.235-width/2,0.09,0),Vector3(0.064,0.073,depth*0.59),"dc6540" if tiles else "f0af46",Vector3(s*a,0,0))
		box(parent,at+Vector3(0,-0.057,s*depth/2),Vector3(width+0.16,0.17,0.16),WOOD)
	box(parent,at+Vector3(0,h+0.091,0),Vector3(width+0.38,0.2,0.25),DARK)
	for s in [-1,1]:
		beam(parent,at+Vector3(s*width*0.47,h+0.09,0),at+Vector3(s*(width/2+0.34),h+0.305,0),0.175,DARK)

func lantern(parent,p:Vector3):
	beam(parent,p+Vector3.UP*0.45,p-Vector3.UP*0.42,0.031,STRAW)
	ball(parent,p,Vector3(0.43,0.55,0.43),"f44826")
	for s in [-1,1]:
		pole(parent,p+Vector3.UP*0.241*s,0.228,0.068,"ffb53c")

func house(parent,p:Vector3,angle:float):
	var h = group(parent,p)
	h.rotation.y = angle
	box(h,Vector3(0,1.45,0),Vector3(6,2.9,4.2),"f2be77")
	box(h,Vector3(0,0.2,0.4),Vector3(6.5,0.4,5.35),"977257")
	for i in [-1,0,1]:
		box(h,Vector3(i*1.86,1.52,2.13),Vector3(1.45,1.45 if i else 2.4,0.128),DARK)
		for j in 6:
			box(h,Vector3(i*1.86-0.56+j*0.224,1.52,2.22),Vector3(0.134,1.32 if i else 2.15,0.065),JADE if i else WOOD)
	for x in [-2.92,-0.94,0.94,2.92]:
		box(h,Vector3(x,1.61,2.76),Vector3(0.17,2.7,0.17),WOOD)
	for s in [-1,1]:
		lantern(h,Vector3(s*2.46,2.39,3.05))
	roof(h,Vector3(0,2.85,0.27),7.32,6.08)

func stall(parent,p:Vector3,primary:bool):
	var h = group(parent,p)
	for x in [-2,2]:
		for z in [-1,1]:
			box(h,Vector3(x,1.45,z),Vector3(0.148,2.9,0.148),WOOD)
		lantern(h,Vector3(x*0.8,2.19,1.24))
	roof(h,Vector3(0,2.68,0),4.9,3.2,false)
	for i in range(-5,6):
		box(h,Vector3(0.438*i,2.52,1.48),Vector3(0.439,0.3,0.076),CREAM if i%2 else RED)
	box(h,Vector3(0,0.45,0.9),Vector3(4,0.9,0.84),WOOD)
	box(h,Vector3(0,0.92,0.9),Vector3(4.24,0.1,0.94),"d18d49")
	for i in [-1,1]:
		pole(h,Vector3(i*1.38,1.073,0.9),0.646,0.24,STRAW,"pail")
		for j in 14:
			ball(h,Vector3(i*1.38+randf_between(-0.24,0.24),randf_between(1.18,1.295),0.9+randf_between(-0.2,0.2)),Vector3.ONE*0.17,choice(["fa8227","ffc53a"]) if i>0 else "95bc34")
	if primary:
		person(h,Vector3(0,0.062,0),true).root.rotation.y = PI
		pole(h,Vector3(-0.7,1.16,1),0.45,0.375,JADE,"pot")
		pole(h,Vector3(-0.7,1.391,1),0.575,0.089,"bed1c8","pail")
		put(h,"rod",Vector3(-0.7,1.18,1.195),Vector3(0.304,0.055,0.304),CREAM,Vector3(PI/2,0,0))
		label3(h,Vector3(0,2.239,1.6),"Cân chè  ·  Bà Hạnh",0.005)
