extends SceneTree

const Farm = preload("res://scripts/farm.gd")
const Saves = preload("res://scripts/saves.gd")
var f = Farm.new()
var s = Saves.new("user://test_farm.sav")
var failures := 0
var checks := 0

func check(condition:bool, label:String):
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func harvest(i:int):
	check(f.pick(i,2.0) == "ok","pick %s" % i)
	f.advance(2.0,"Hái")
	check(f.pick(i,2.0) != "ok","duplicate")

func _init():
	f.pick(0,1.999)
	f.cancel()
	check(f.weight()==0 and f.d.rows[0].due==0,"cancel")
	for i in 3:
		harvest(i)
	check(f.weight()==6000 and f.pick(3,2) != "ok" and f.d.rows[3].due==0,"full")
	check(f.sell(6001,0)!="ok" and f.sell(1000,1)!="ok" and f.weight()==6000,"oversell")
	check(f.sell(6000,0)=="ok" and f.d.cash==100000,"sale 1")
	for i in range(3,6):
		harvest(i)
	check(f.sell(6000,0)=="ok" and f.d.cash==160000,"sale 2")
	check(f.sell(0,0)!="ok" and f.sell(6000,0)!="ok" and f.d.cash==160000,"empty")
	check(f.cycles()==1 and not f.next_day(),"day gate")
	check(s.save(f),"save harvest")
	check(f.buy("sprinkler")=="ok" and f.d.cash==40000,"irrigate")
	check(f.buy("dryer")!="ok" and f.buy("land")!="ok","overdraft")
	for i in 6:
		check((f.d.rows[i].due>0)==(i<3),"coverage")
	f.advance(120)
	harvest(0)
	check(f.d.rows[0].due>0 and f.d.water==3,"repeat auto")
	check(s.restore(f) and f.d.cash==160000 and f.d.owned.is_empty(),"restore harvest")
	check(f.buy("dryer")=="ok" and f.d.cash==60000 and f.buy("dryer")!="ok","dryer")
	for i in 6:
		if i==3:
			check(f.water(i)!="ok","empty can")
			f.refill()
		check(f.water(i)=="ok" and f.water(i)!="ok","water")
	f.advance(119.99)
	f.paused = true
	f.advance(30)
	f.paused = false
	check(f.pick(0,2)!="ok" and is_equal_approx(f.d.time,131.99),"pause")
	f.advance(0.01)
	harvest(0)
	harvest(1)
	check(f.start()=="ok" and f.start()!="ok" and f.weight()==0 and f.d.cash==48000,"start")
	f.advance(20)
	check(s.save(f),"save busy")
	f.advance(30)
	check(s.restore(f) and f.remaining()==25 and f.d.rows[1].due==-1 and f.weight()==0 and f.d.cash==48000 and f.d.owned.has("dryer"),"load busy")
	f.advance(24.99)
	check(f.collect()!="ok","early")
	f.advance(0.01)
	check(s.save(f),"save tray")
	check(f.collect()=="ok" and f.weight()==800 and f.collect()!="ok","duplicate tray")
	check(f.sell(0,1)=="ok" and f.sell(0,7)=="ok" and f.d.cash==128000,"packs")
	check(4*(80000-12000-40000)>100000 and f.quote(4000,0)==40000,"margin")
	check(s.restore(f) and f.remaining()==0 and f.weight()==0,"load tray")
	for i in range(2,5):
		harvest(i)
	check(f.collect()!="ok" and not f.d.machine.is_empty(),"full tray")
	check(f.sell(1000,0)=="ok" and f.collect()=="ok" and f.weight()==5800,"partial")
	check(f.sell(5000,8)=="ok" and f.d.cash==188000,"mixed")
	harvest(5)
	check(f.cycles()==2,"two full cycles")
	check(f.buy("land")=="ok" and f.d.rows.size()==9 and f.d.cash==8000,"land")
	check(s.save(f) and s.restore(f) and f.buy("land")!="ok","unique land")
	f.refill()
	for i in range(6,9):
		check(f.water(i)=="ok","new land")
	f.advance(120)
	f.sell(2000,0)
	for i in range(6,9):
		harvest(i)
	check(f.weight()==6000,"new crop")
	check(f.start()=="ok" and f.next_day() and f.remaining()==0 and f.collect()=="ok","overnight")
	check(s.save(f),"backup rotation")
	FileAccess.open(s.path,FileAccess.WRITE).store_string("corrupt")
	check(s.restore(f) and s.recovered and f.d.cash==8000,"recover")
	f.advance(1080)
	check(f.next_day(),"normal day")
	print("Farm: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
