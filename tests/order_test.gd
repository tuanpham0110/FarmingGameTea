extends SceneTree
var f = preload("res://scripts/farm.gd").new()
var s = preload("res://scripts/saves.gd").new("user://order.sav")
var bad = 0
func check(ok):
	if not ok:
		bad += 1
		push_error("Order check")

func start():
	f.reset()
	for i in 6:
		f.pick(i,2)
		if i%3==2:
			f.sell(6000,0)
	check(f.join())
	f.method(0)
	check(f.plant(0,"Ngọc Sương"))
	f.water(0)
func _init():
	start()
	check(f.accept_order())
	f.advance(151)
	f.pick(0,3.5)
	f.pick(1,3.5)
	check(f.eligible()==1200 and not f.deliver())
	check(f.Homes.buy(f,"lanh",800,16000,f.d.fair.homes.lanh.revision)=="ok")
	check(f.deliver() and f.weight()==0 and not f.deliver() and f.d.cash==187200)
	check(s.save(f) and s.restore(f) and not f.deliver() and not f.accept_order())
	start()
	check(f.buy_seed("Ngọc Sương") and f.plant(1,"Ngọc Sương"))
	f.water(1)
	f.advance(151)
	f.pick(0,3.5)
	f.pick(1,3.5)
	f.accept_order()
	f.d.bag[1].skill = 0
	check(not f.deliver() and f.weight()==2400)
	f.d.bag[1].skill = 100
	check(f.deliver() and f.weight()==400 and f.d.cash==194000)
	start()
	f.accept_order()
	f.water(2)
	f.advance(180)
	f.pick(0,4)
	f.method(1)
	f.pick(2,2)
	check(f.weight()==3200 and f.eligible()==1200 and not f.deliver())
	f.advance(210)
	check(f.d.fair.quest.deadline==0 and not f.deliver() and not f.accept_order() and f.weight()==3200)
	f.advance(60)
	check(f.session()=="Phiên chiều" and f.accept_order() and f.d.fair.quest.deadline==1470)
	f.advance(630)
	check(f.next_day() and f.d.fair.quest.deadline==1470)
	start()
	f.advance(380)
	check(f.accept_order() and f.d.fair.quest.deadline==1470)
	print("Order failures: ",bad)
	quit(bad)
