extends SceneTree
const Q = preload("res://scripts/quality.gd")
const Farm = preload("res://scripts/farm.gd")
var bad = 0
func check(ok):
	if not ok:
		bad += 1
		push_error("Quality")
func _init():
	var f = Farm.new()
	f.d.fair.manual = true
	f.join()
	for i in 3:
		f.method(i)
		var l = f.harvest_info(0)
		l.tender = 90
		var q = Q.assess(l,0)
		print(l.method," ",l.seconds," s ",l.qty," g ",q.score," ",q.grade," ",f.value(l,l.qty)," VND")
		check(absf(q.score-[91.17647,85.29412,75.88235][i])<0.0001)
		check(f.value(l,l.qty)==[24000,24000,28800][i])
		l.tender = 80
		if i==2:
			check(Q.assess(l,0).grade=="B")
	for cut in [55,75,90]:
		check(Q.grade(cut)!=Q.grade(cut-0.001) and not Q.display(cut-0.001).begins_with(str(cut)))
	check(Q.fresh(90)==100 and Q.fresh(150)==90 and Q.fresh(580)==20)
	f.method(0)
	f.pick(0,4)
	var leaf = f.d.bag[0]
	var drop_time = Q.drop_at(leaf,0)
	check(drop_time>90 and Q.assess(leaf,drop_time-0.01).grade=="S" and Q.assess(leaf,drop_time+0.01).grade=="A")
	f.advance(400)
	check(f.harvest_info(1).tender==40)
	leaf.health = 50
	leaf.tender = 40
	leaf.skill = 35
	leaf.qty = 3900
	var high = leaf.duplicate(true)
	high.merge({"qty":250,"id":"best","health":100,"tender":100,"skill":100,"at":400},true)
	f.d.bag.append(high)
	check(Q.assess(leaf,400).grade=="C" and f.value(leaf,1)+f.value(leaf,3899)<=f.value(leaf,3900))
	f.d.cash = 160000
	f.buy("dryer")
	var plan = [leaf.id,high.id]
	var batch = f.batch_preview(plan)
	check(batch.quality.grade!="S" and batch.sources[1].qty==100)
	check(Q.assess(high,400).grade=="S" and batch.quality.values.health==51.25)
	check(batch.quality.values.process==80 and batch.quality.values.freshness==((3900*Q.fresh(400)+100*100)/4000.0))
	check(f.start(plan)=="ok" and f.weight()==150 and f.start(plan)!="ok")
	f.advance(500)
	check(f.collect()=="ok" and f.d.bag.back().quality==batch.quality and f.d.bag.back().sources==batch.sources)
	check(f.sell_lots({"best":151})!="ok" and f.sell_lots({"best":100})=="ok" and f.amount("fresh")==50)
	f.reset()
	f.pick(0,2)
	f.d.fair.manual = true
	f.join()
	f.advance(650)
	check(f.unit(f.d.bag[0])==10000 and f.sell(2000,0)=="ok" and f.d.cash==60000)
	f.reset()
	f.d.fair.manual = true
	f.pick(0,2)
	f.pick(1,2)
	f.join()
	check(f.batch_preview(f.first("fresh",4000).keys()).revenue==80000)
	f.sell(2000,0)
	f.method(0)
	f.pick(2,4)
	f.pick(3,4)
	var mixed = f.batch_preview(f.first("fresh",4000).keys())
	check(mixed.quality.grams==2000 and mixed.revenue==100000)
	print("Quality failures: ",bad)
	quit(bad)
