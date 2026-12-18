extends "res://tests/network_test.gd"
const Saves = preload("res://scripts/saves.gd")
var save = Saves.new("user://auto_shift.sav")
func scenario(broken:=false):
	setup()
	fund()
	base()
	var id = op.objects("store")[0].id
	op.upgrade(id)
	layout(3)
	op.objects("tank")[0].liters = 120.0
	f.record("Vốn kịch bản",200000-f.d.cash)
	if broken: op.dismantle(op.at("pipe",Vector2i(-7,-5)).id)
	for name in ["Lan","Tâm"]:
		check(op.Crew.contract(op,name,"Cả ngày",[0,1,2],1,id,{"manual":false})=="ok","book "+name)
	f.d.player.x = 0
	f.d.player.z = -60
func audit():
	var picked = 0
	var moved = 0
	var pending = 0
	for sh in op.s.shifts:
		picked += sh.picked
		moved += sh.moved
	for l in op.s.loads.values(): pending += op.grams(l.lot)
	print("Day ",f.d.day," t=",f.d.time," picked=",picked," moved=",moved," store=",op.inventory()," loads=",pending," water=",op.s.liters," handoffs=",op.s.shifts[1].handoffs," cash=",f.d.cash," held=",op.held())
	check(f.d.rows[0].picked>=3 and op.s.shifts[1].handoffs>0 and op.s.waterings[0]>0,"repeat harvest handoff")
	check(f.d.cash==158000 and op.held()==0 and picked==op.inventory()+pending and picked==moved and not pending,"audit")
func run():
	scenario()
	f.advance(1080)
	audit()
	scenario(true)
	f.advance(300)
	check(f.d.rows[0].due<0 and f.d.rows[2].picked>1,"broken isolation")
	check(op.Water.alerts(op).any(func(a):return a.p==Vector2i(-7,-5) and a.row==0),"gap location")
	put("pipe",-7,-5)
	f.advance(126)
	check(f.d.rows[0].due==0,"ripe during lunch")
	f.advance(54)
	check(f.d.rows[0].picked>1,"repair")
	f.advance(600)
	print("Repair: ",op.inventory()," g, water ",op.s.liters,", cash ",f.d.cash)
	check(op.inventory()==24000 and op.s.loads.is_empty() and op.s.shifts[0].picked==op.inventory() and f.d.cash==157200 and not op.held(),"repair audit")
	scenario()
	f.advance(2.5)
	check(op.s.cycles and save.save(f),"save water")
	f.advance(17.5)
	var snapshot = f.d.duplicate(true)
	check(save.restore(f),"load water")
	f.advance(17.5)
	check(f.d==snapshot,"water continuation")
	while f.d.time<180 and not op.s.loads.values().any(func(l):return l.carrier!=""):
		f.advance(0.25)
	check(f.d.time<180 and save.save(f),"save carrying")
	f.advance(30)
	snapshot = f.d.duplicate(true)
	check(save.restore(f),"reload load")
	f.advance(30)
	check(f.d==snapshot,"carry continuation")
	f.advance(839.75-f.d.time)
	check(save.save(f),"before pay")
	f.advance(1)
	snapshot = f.d.duplicate(true)
	check(save.restore(f),"load pay")
	f.advance(1)
	check(f.d.cash==158000 and f.d==snapshot,"same pay")
	check(op.Crew.train(op,"Lan","quick") and op.Crew.train(op,"Tâm","strong") and save.save(f) and save.restore(f) and op.s.staff.Lan.quick and op.s.staff.Tâm.strong,"skills")
	scenario()
	for i in 6: f.d.rows[i].picked = 2
	f.advance(126)
	var start = f.d.duplicate(true)
	f.advance(954)
	f.next_day()
	snapshot = f.d.duplicate(true)
	f.d = start
	op.rebuild()
	for a in op.s.staff.values():
		if a.job: a.job.rev = op.revision
	f.paused = true
	check(not f.advance(954) and f.d.time==126,"pause")
	check(f.next_day() and f.d.estate==snapshot.estate and f.d.cash==snapshot.cash and f.d.rows==snapshot.rows and f.d.ledger==snapshot.ledger,"early close same harvest, pay and network")
	finish()
