extends SceneTree
const Farm = preload("res://scripts/farm.gd")
var f = Farm.new()
var op = f.ops
var bad = 0
var count = 0
func check(ok,label):
	count += 1
	if not ok:
		bad += 1
		push_error(label)
func setup():
	f.reset()
	for i in 6:
		f.pick(i,2)
		if i%3==2: f.sell(6000,0)
	f.join()
func put(kind,x,y,rot=0,row=-1):
	var err = op.build(kind,[Vector2i(x,y)],rot,row)
	check(err=="ok",kind+" "+str(Vector2i(x,y))+" "+err)
func base():
	put("store",-5,5,2)
	var path = [Vector2i(-5,4),Vector2i(-5,3),Vector2i(-5,2),Vector2i(-5,3)]
	check(op.build("road",path)=="ok" and op.objects("road").size()==3,"road")
func _init():
	run()
func run():
	setup()
	var cash = f.d.cash
	var p = Vector2i(-5,5)
	check(op.preview("store",[p],1).error=="" and f.d.cash==cash,"cancel")
	for point in [Vector2i(-8,2),Vector2i(-8,0),Vector2i(0,-10),Vector2i(9,5),Vector2i(-4,0),Vector2i(-5,-14),Vector2i(-3,3)]:
		check(op.build("store",[point])!="ok" and f.d.cash==cash,str(point))
	base()
	var store = op.objects("store")[0]
	check(f.d.cash==94000 and op.door(store)==Vector2i(-5,4),"balance")
	check(op.build("tank",[Vector2i(-5,4)])!="ok","obstruct door")
	check(op.build("store",[Vector2i(-6,6)],2,-1,store.id)=="ok","move")
	put("wire",-5,3)
	put("pipe",-5,3)
	check(op.upgrade(store.id) and f.d.cash==1000,"upgrade")
	check(op.build("pipe",[Vector2i(-5,3),Vector2i(-5,2)])!="ok" and op.objects("pipe").size()==1,"insufficient")
	f.water(0)
	f.advance(120)
	f.pick(0,2)
	check(op.transfer(store.id,f.d.bag[0].id,2000,true)=="ok" and op.stock(store)==2000,"deposit")
	check(op.dismantle(store.id)!="ok","block")
	check(op.transfer(store.id,store.stock[0].id,1000,false)=="ok" and f.weight()==1000,"split")
	op.transfer(store.id,store.stock[0].id,1000,false)
	check(op.dismantle(store.id)=="ok" and f.d.cash==91000,"refund")
	finish()
func finish():
	print("Estate: ",count," checks, ",bad," failures")
	quit(1 if bad else 0)
