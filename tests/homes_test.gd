extends SceneTree
var f = preload("res://scripts/farm.gd").new()
var bad = 0
func check(ok):
	if not ok:
		bad += 1
		push_error("Households")
func _init():
	f.d.fair.manual = true
	f.join()
	f.advance(30)
	var h = f.d.fair.homes
	for id in h:
		check(f.Homes.amount(h[id])>=2000)
		var why = f.Homes.reason(f,id,2000,12000)
		print(id," ",why)
		check((why=="ok")== (id=="phuc"))
	for i in 3:
		f.pick(i,2)
	check(f.Homes.buy(f,"lanh",800,16000,h.lanh.revision)!="ok" and f.weight()==6000)
	f.sell(6000,0)
	var capital = f.d.cash
	var rev = h.phuc.revision
	var before = h.phuc.cash
	check(f.Homes.buy(f,"phuc",2000,12000,rev)=="ok")
	check(h.phuc.cash==before+24000 and f.d.cash==capital-24000 and f.weight()==2000)
	check(f.sell(2000,0)=="ok" and f.d.cash<=capital)
	check(f.Homes.buy(f,"phuc",2000,12000,rev)!="ok")
	f.advance(420)
	check(f.Homes.reason(f,"binh",2000,12000)=="ok")
	f.advance(380)
	check(f.Homes.amount(h.lanh)==800 and f.Homes.amount(h.phuc)==0)
	check(f.Homes.buy(f,"phuc",2000,12000,h.phuc.revision)!="ok")
	var snap = h.duplicate(true)
	f.Homes.tick(f,f.d.time)
	check(snap==h and h.lanh.beds[0].picks==2)
	check(f.Q.assess(h.lanh.stock[0],f.d.time).grade in ["A","S"])
	check(f.Homes.floor_price(f,"binh")==13000)
	print("Homes failures: ",bad)
	quit(bad)
