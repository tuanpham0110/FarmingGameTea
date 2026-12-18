extends "res://tests/estate_test.gd"
func line(x,y,x2,y2,kind="pipe"):
	var p = Vector2i(x,y)
	var seq = [p]
	while p!=Vector2i(x2,y2):
		p += (Vector2i(x2,y2)-p).sign()
		seq.append(p)
	var err = op.build(kind,seq)
	check(err=="ok",kind+" "+str(seq)+" "+err)
func layout(n):
	put("tank",-10,0,3)
	put("pipe",-9,0)
	line(-11,0,-11,-1)
	put("pump",-11,-2,2)
	put("panel",-12,-1)
	put("wire",-12,-2)
	line(-11,-3,-11,-9)
	line(-10,-9,8 if n>6 else (0 if n>3 else -7),-9)
	for x in ([-7,0,8] if n>6 else ([-7,0] if n>3 else [-7])):
		line(x,-8,x,0)
		put("valve",x,-8)
	for i in n:
		put("jet",[-7,0,8][floori(i/3.0)],op.row_center(i).y,0,i)
func fund():
	f.record("Vốn thử",1000000)
func run():
	setup()
	fund()
	f.buy("land")
	layout(8)
	var tank = op.objects("tank")[0]
	var panel = op.objects("panel")[0]
	var valve = op.objects("valve")[0]
	op.toggle(panel.id)
	f.advance(60)
	check(tank.liters==120,"full")
	op.toggle(tank.id)
	op.toggle(panel.id)
	f.advance(0.25)
	check(op.s.cycles.size()==6,"first six")
	f.advance(4.75)
	check(op.s.waterings.size()==6 and op.s.cycles.size()==2,"two left")
	f.advance(5)
	check(op.s.waterings.size()==8 and tank.liters==40 and op.s.liters==80,"eight")
	f.advance(120)
	f.pick(0,2)
	f.pick(3,2)
	f.advance(2)
	op.toggle(valve.id)
	check(op.s.cycles.size()==1 and tank.liters==26,"one branch refund")
	check(op.Water.alerts(op).any(func(a):return a.get("row")==0 and a.p==valve.p),"valve reason")
	f.advance(3)
	check(f.d.rows[0].due<0 and f.d.rows[3].due>0,"isolated")
	op.toggle(valve.id)
	f.advance(1)
	var wire = op.at("wire",Vector2i(-12,-2))
	op.dismantle(wire.id)
	check(op.s.cycles.is_empty() and tank.liters==24,"power")
	put("wire",-12,-2)
	f.advance(1)
	check(op.s.cycles.has(0),"restarted")
	f.set_weather("Mưa")
	check(tank.liters==22 and op.s.cycles.is_empty() and f.d.rows[0].due>0,"rain")
	finish()
