extends SceneTree
const Farm = preload("res://scripts/farm.gd")
var errors = 0
func check(ok):
	if not ok:
		errors += 1
		push_error("Crop check")
func _init():
	for v in ["Mây Sớm","Ngọc Sương","Đồi Đỏ"]:
		for index in 3:
			var f = Farm.new()
			check(not f.join())
			for i in 6:
				f.pick(i,2)
				if i%3==2:
					f.sell(6000,0)
			check(f.join() and not f.join() and f.d.cash==160000)
			if v!="Mây Sớm":
				check(f.plant(0,v))
			f.water(0)
			var spec = f.rules.varieties[v]
			f.advance(spec.seconds-0.01)
			check(f.pick(0,4)!="ok")
			f.advance(0.011)
			check(not f.plant(0,"Đồi Đỏ"))
			f.method(index)
			var info = f.harvest_info(0)
			check(f.pick(0,info.seconds-0.01)=="")
			f.cancel()
			f.d.bag.append({"qty":6001-info.qty,"kind":"fresh"})
			check(f.pick(0,4)!="ok" and f.d.rows[0].due==0)
			f.d.bag.clear()
			check(f.pick(0,info.seconds)=="ok" and f.weight()==int(spec.grams*[0.8,1.0,1.2][index]))
			print(v," / ",info.method," ",info.seconds,"s ",f.weight(),"g")
	print("Crop errors: ",errors)
	quit(errors)
