extends SceneTree
var f = preload("res://scripts/farm.gd").new()
var s = preload("res://scripts/saves.gd").new("user://weather_test.sav")
var bad = 0
func check(ok):
	if not ok:
		bad += 1
		push_error("Weather")
func _init():
	f.d.fair.manual = true
	f.join()
	f.pick(0,2)
	f.water(0)
	f.advance(60)
	f.set_weather("Nắng gắt")
	check(f.d.rows[0].health==70 and is_equal_approx(f.d.rows[0].due,60+60/0.85))
	f.advance(20)
	check(f.water(0)=="ok" and f.water(0)!="ok" and f.d.rows[0].health==80)
	check(is_equal_approx(f.d.rows[0].due,123))
	f.pick(1,2)
	f.set_weather("Mưa")
	check(f.d.water==1 and f.d.rows[1].due==200 and f.d.rows[0].due==123)
	check(s.save(f))
	for k in 7:
		f.advance(1080)
		f.next_day()
	var final = f.d.duplicate(true)
	check(f.season(f.d.day)==1 and s.restore(f) and f.weather()=="Mưa")
	for k in 7:
		for second in 1080:
			f.advance(1)
		f.next_day()
	check(final==f.d)
	f.advance(1020)
	f.d.fair.forecast[1] = "Nắng gắt"
	f.sell(f.amount("fresh"),0)
	f.pick(2,2)
	if f.d.rows[2].due<0: f.water(2)
	var due = f.d.rows[2].due
	f.advance(60)
	f.next_day()
	check(f.weather()=="Nắng gắt" and f.d.rows[2].due>=due)
	check(f.season(15)==2 and f.season(22)==3 and f.season(29)==0)
	f.reset()
	for i in 6:
		f.pick(i,2)
		if i%3==2: f.sell(6000,0)
	f.join()
	f.buy("sprinkler")
	f.advance(20)
	f.set_weather("Mưa")
	check(f.d.rows[0].due==120 and f.d.rows[3].due==140 and f.d.water==3)
	f.advance(100)
	check(f.plant(0,"Ngọc Sương") and f.d.rows[0].variety=="Mây Sớm")
	f.pick(0,2)
	check(f.d.rows[0].due==270 and f.d.rows[0].variety=="Ngọc Sương" and f.d.bag[0].variety=="Mây Sớm")
	print("Weather failures: ",bad)
	quit(bad)
